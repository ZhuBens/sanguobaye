"""Regenerate the original battle foley assets with NumPy and SoundFile."""

from pathlib import Path

import numpy as np
import soundfile as sf

RATE = 44100
OUT = Path(__file__).resolve().parents[1] / "assets" / "audio" / "sfx"
RNG = np.random.default_rng(91476)


def clock(duration):
    return np.arange(round(duration * RATE)) / RATE


def envelope(t, attack, decay):
    return (1 - np.exp(-t / attack)) * np.exp(-t / decay)


def noise(t, low, high):
    bins = np.fft.rfftfreq(len(t), 1 / RATE)
    wave = np.fft.rfft(RNG.standard_normal(len(t)))
    band = (bins / (bins + low)) ** 2 / (1 + (bins / high) ** 5)
    result = np.fft.irfft(wave * band, n=len(t))
    return result / max(0.001, np.std(result))


def modes(t, frequencies, decay, bend=0):
    output = np.zeros_like(t)
    for index, freq in enumerate(frequencies):
        phase = freq * t + bend * decay * (1 - np.exp(-t / decay))
        output += np.sin(2 * np.pi * phase) * envelope(t, .0015, decay / (1 + index * .62)) / (1 + index * .8)
    return output


def place(target, clip, second, gain=1):
    start = round(second * RATE)
    size = min(len(clip), len(target) - start)
    if size > 0:
        target[start:start + size] += clip[:size] * gain


def room(wave, level=.15):
    output = wave.copy()
    for delay, amount in [(.027, .48), (.053, -.31), (.087, .20), (.129, -.10)]:
        place(output, wave, delay, level * amount)
    return output


def save(name, mix, peak):
    tail = min(round(.02 * RATE), len(mix))
    mix[-tail:] *= np.linspace(1, 0, tail)
    mix -= mix.mean() * np.hanning(len(mix))
    gain = np.max(np.abs(mix))
    sf.write(OUT / f"{name}.ogg", mix * (peak / gain), RATE, subtype="VORBIS")


def boot(variant, stone=False):
    t = clock(.28)
    heel = modes(t, [75 + variant * 8, 143, 226], .037, 20)
    grit = noise(t, 330 if stone else 140, 4600 if stone else 2600) * envelope(t, .0015, .04)
    sole = noise(t, 150, 1600) * envelope(t, .009, .057)
    clip = heel * .49 + grit * .25
    place(clip, sole, .035, .21)
    if stone:
        place(clip, modes(t, [480, 778, 1231], .045), .010, .17)
    return room(clip, .11 if stone else .06)


def hoof(variant):
    t = clock(.33)
    clip = modes(t, [59 + variant * 9, 109, 197], .038, 20) * .63
    clip += noise(t, 190, 4100) * envelope(t, .002, .045) * .21
    place(clip, modes(t, [132, 265, 432], .025) * .32, .032 + variant * .006)
    place(clip, modes(t, [414, 810, 1067], .055), .063, .09)
    return room(clip, .09)


def water():
    t = clock(.40)
    clip = noise(t, 175, 5400) * envelope(t, .006, .082) * .4
    clip += modes(t, [104, 182, 290], .041, 40) * .28
    for at, center in [(.036, 450), (.078, 770), (.129, 385), (.173, 650)]:
        place(clip, modes(t, [center, center * 1.36], .024, -75), at, .12)
    return room(clip, .12)


def sword_swing():
    t = clock(.27)
    gust = noise(t, 600, 7200) * np.sin(np.pi * np.clip(t / .205, 0, 1)) ** 2.8
    cloth = noise(t, 125, 1400) * envelope(t, .021, .05)
    return room(gust * .34 + cloth * .23, .10)


def blade(metal):
    t = clock(.59)
    body = modes(t, [63, 104, 167], .069, 26) * .55
    strike = noise(t, 280, 5600) * envelope(t, .0006, .031) * .37
    ring = modes(t, [710, 1081, 1594, 2287, 3410], .14 if metal else .052)
    clip = body + strike + ring * (.43 if metal else .15)
    place(clip, noise(t, 650, 7200) * envelope(t, .002, .030), .022, .12)
    return room(clip, .23 if metal else .12)


def gate(breach):
    t = clock(1.10 if breach else .68)
    body = modes(t, [44, 77, 132, 207], .128 if breach else .075, 23)
    fracture = noise(t, 190, 7200) * envelope(t, .0009, .065)
    clip = body * .68 + fracture * .34
    if breach:
        for index, at in enumerate([.072, .146, .229, .398, .536]):
            burst = modes(t, [120 + index * 11, 246, 505], .036, 21) * .3
            burst += noise(t, 380, 6300) * envelope(t, .001, .05) * .33
            place(clip, burst, at, .78 / (1 + .32 * index))
        clip += noise(t, 42, 440) * envelope(t, .038, .26) * .20
    else:
        clip += modes(t, [264, 405, 671], .10) * .18
    return room(clip, .29)


def archery(stage):
    t = clock(.44)
    if stage == "draw":
        tension = noise(t, 260, 1900) * envelope(t, .024, .092)
        place(tension, modes(t, [436, 722, 1113], .030, 38), .091, .37)
        return tension
    if stage == "release":
        snap = modes(t, [182, 438, 801, 1370], .044, 64)
        rush = noise(t, 670, 7200) * envelope(t, .012, .068)
        return room(snap * .51 + rush * .25, .12)
    body = modes(t, [76, 125, 246] if stage == "hit" else [140, 275, 408], .036, 34)
    dirt = noise(t, 390, 4400) * envelope(t, .0007, .054)
    return room(body * .59 + dirt * .36, .17)


def fire(impact):
    t = clock(.80 if impact else .52)
    body = modes(t, [42, 62, 108], .115 if impact else .071, 69) * (.58 if impact else .20)
    roar = noise(t, 80, 3400) * envelope(t, .005 if impact else .042, .13)
    embers = noise(t, 850, 7700) * envelope(t, .025, .15)
    embers *= .38 + .62 * np.maximum(0, np.sin(t * 423 + np.sin(t * 115))) ** 5
    return room(body + roar * .32 + embers * .16, .23)


def dispatch():
    t = clock(.57)
    clip = np.zeros_like(t)
    for at in [0, .107, .249]:
        signal = modes(t, [69, 117, 182, 241], .070, 22)
        signal += .2 * noise(t, 145, 2700) * envelope(t, .002, .043)
        place(clip, signal, at, 1.0 if at == 0 else .69)
    place(clip, modes(t, [327, 612, 1049], .11) * .19, .244)
    return room(clip, .24)


def main():
    save("step_1", boot(0), .68)
    save("step_2", boot(1), .65)
    save("step_stone", boot(1, stone=True), .62)
    save("hoof", hoof(0), .71)
    save("hoof_2", hoof(1), .70)
    t = clock(.42)
    leaf = noise(t, 450, 6100) * envelope(t, .006, .089)
    save("forest", leaf, .50)
    save("splash", water(), .72)
    save("blade_swing", sword_swing(), .64)
    save("blade_clash", blade(True), .84)
    save("blade_hit", blade(False), .84)
    save("gate_hit", gate(False), .87)
    save("gate_break", gate(True), .89)
    save("bow_draw", archery("draw"), .50)
    save("arrow_release", archery("release"), .73)
    save("arrow_hit", archery("hit"), .74)
    save("arrow_ground", archery("ground"), .55)
    save("fire_launch", fire(False), .68)
    save("fire_hit", fire(True), .83)
    save("march_order", dispatch(), .70)


if __name__ == "__main__":
    main()
