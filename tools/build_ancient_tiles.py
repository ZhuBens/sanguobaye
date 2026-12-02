"""Generate a high-detail painterly ancient Three Kingdoms 4x2 terrain tile atlas (1024x512).
Zero external dependencies — uses Python 3 stdlib + zlib to write an RGBA PNG.
Tiles (256x256 each):
  Row 0: 0=Grassland(草地), 1=Plains(平原), 2=Mountain(山地), 3=Forest(林地)
  Row 1: 4=Village(村落),   5=StonePass(通道), 6=Camp(营寨),   7=River(河道)
"""
import math
import struct
import zlib
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "assets" / "terrain" / "battle_tiles_ancient.png"
TILE = 256
COLS, ROWS = 4, 2
W, H = TILE * COLS, TILE * ROWS


def hash2(ix, iy, seed=0):
    n = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / 16777215.0


def vnoise(x, y, seed=0):
    ix, iy = int(math.floor(x)), int(math.floor(y))
    fx, fy = x - ix, y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    a = hash2(ix, iy, seed)
    b = hash2(ix + 1, iy, seed)
    c = hash2(ix, iy + 1, seed)
    d = hash2(ix + 1, iy + 1, seed)
    return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy


def fbm(x, y, octaves=4, seed=0):
    val, amp, freq, norm = 0.0, 0.5, 1.0, 0.0
    for o in range(octaves):
        val += amp * vnoise(x * freq, y * freq, seed + o * 17)
        norm += amp
        amp *= 0.5
        freq *= 2.03
    return val / norm


def clamp01(v):
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def lerp(a, b, t):
    return a + (b - a) * t


def mix_rgb(c1, c2, t):
    t = clamp01(t)
    return (c1[0] + (c2[0] - c1[0]) * t, c1[1] + (c2[1] - c1[1]) * t, c1[2] + (c2[2] - c1[2]) * t)


def make_canvas():
    return [[(0.0, 0.0, 0.0) for _ in range(TILE)] for _ in range(TILE)]


def paint_grass(buf):
    for y in range(TILE):
        for x in range(TILE):
            u, v = x / TILE, y / TILE
            n1 = fbm(u * 6.0, v * 6.0, 4, 11)
            n2 = fbm(u * 22.0, v * 22.0, 3, 29)
            base = mix_rgb((0.20, 0.27, 0.19), (0.35, 0.42, 0.26), n1)
            blade = mix_rgb(base, (0.45, 0.48, 0.30), max(0.0, n2 - 0.48) * 1.4)
            # Subtle warm dry-earth patches
            patch = fbm(u * 4.0 + 3.1, v * 4.0 + 1.7, 3, 47)
            col = mix_rgb(blade, (0.36, 0.31, 0.22), max(0.0, patch - 0.62) * 1.6)
            buf[y][x] = col


def paint_plains(buf):
    for y in range(TILE):
        for x in range(TILE):
            u, v = x / TILE, y / TILE
            n1 = fbm(u * 5.5, v * 5.5, 4, 53)
            n2 = fbm(u * 18.0, v * 18.0, 3, 71)
            # Warm Han loess earth & worn cart ruts
            col = mix_rgb((0.36, 0.30, 0.21), (0.56, 0.46, 0.33), n1)
            rut = math.sin((u + v * 0.65) * 28.0 + n1 * 4.0) * 0.5 + 0.5
            col = mix_rgb(col, (0.29, 0.24, 0.17), (1.0 - rut) * 0.18)
            # Scattered pebbles & dry straw
            pebble = max(0.0, n2 - 0.68) * 2.2
            col = mix_rgb(col, (0.66, 0.58, 0.44), pebble * 0.45)
            buf[y][x] = col


def paint_mountain(buf):
    # Layered ink-wash jagged rocky crags
    peaks = [(0.34, 0.44, 0.34), (0.68, 0.48, 0.36), (0.50, 0.64, 0.38)]
    for y in range(TILE):
        for x in range(TILE):
            u, v = x / TILE, y / TILE
            n1 = fbm(u * 7.0, v * 7.0, 4, 89)
            n2 = fbm(u * 19.0, v * 19.0, 3, 103)
            col = mix_rgb((0.18, 0.20, 0.19), (0.32, 0.31, 0.27), n1)
            best_h = 0.0
            lit = 0.5
            for px, py, pr in peaks:
                dx = u - px
                dy = (v - py) * 1.15
                ridge = abs(dx) * 1.2 + abs(dy) * 0.95 + (n2 - 0.5) * 0.14
                h = max(0.0, 1.0 - ridge / pr)
                if h > best_h:
                    best_h = h
                    lit = clamp01(0.55 - dx * 2.1 + (n2 - 0.5) * 0.35)
            if best_h > 0.05:
                rock_dark = (0.14, 0.16, 0.17)
                rock_mid = (0.33, 0.32, 0.28)
                rock_hi = (0.58, 0.53, 0.44)
                rock = mix_rgb(rock_dark, rock_mid, lit)
                if lit > 0.62 and best_h > 0.35:
                    rock = mix_rgb(rock, rock_hi, (lit - 0.62) * 2.2 * best_h)
                col = mix_rgb(col, rock, clamp01(best_h * 2.4))
            buf[y][x] = col


def paint_forest(buf):
    paint_grass(buf)
    # Dark mossy floor
    for y in range(TILE):
        for x in range(TILE):
            buf[y][x] = mix_rgb(buf[y][x], (0.10, 0.15, 0.12), 0.42)
    trees = [
        (0.24, 0.26, 0.19), (0.64, 0.24, 0.20), (0.44, 0.44, 0.22),
        (0.20, 0.64, 0.19), (0.74, 0.58, 0.21), (0.50, 0.76, 0.20),
    ]
    for cx, cy, r in trees:
        x0, x1 = max(0, int((cx - r - 0.08) * TILE)), min(TILE, int((cx + r + 0.08) * TILE))
        y0, y1 = max(0, int((cy - r - 0.08) * TILE)), min(TILE, int((cy + r + 0.08) * TILE))
        for y in range(y0, y1):
            for x in range(x0, x1):
                u, v = x / TILE, y / TILE
                # Ground shadow
                sd = math.hypot((u - cx - 0.035), (v - cy - 0.045) * 1.1)
                if sd < r * 0.95:
                    buf[y][x] = mix_rgb(buf[y][x], (0.05, 0.08, 0.07), (1.0 - sd / (r * 0.95)) * 0.55)
                # Layered pine foliage canopy
                ang = math.atan2(v - cy, u - cx)
                fringe = 0.85 + 0.15 * math.sin(ang * 7.0 + cx * 19.0) + 0.08 * math.cos(ang * 13.0)
                d = math.hypot(u - cx, v - cy) / (r * fringe)
                if d < 1.0:
                    leaf_n = fbm(u * 28.0, v * 28.0, 2, int(cx * 100))
                    shade = clamp01(0.65 - (u - cx) * 2.2 - (v - cy) * 1.8 + (leaf_n - 0.5) * 0.4)
                    foliage = mix_rgb((0.09, 0.19, 0.14), (0.28, 0.44, 0.26), shade)
                    if shade > 0.72:
                        foliage = mix_rgb(foliage, (0.48, 0.56, 0.32), (shade - 0.72) * 2.0)
                    edge_a = clamp01((1.0 - d) * 6.0)
                    buf[y][x] = mix_rgb(buf[y][x], foliage, edge_a)


def draw_rect_blend(buf, x0, y0, x1, y1, col, alpha=1.0):
    for y in range(max(0, int(y0)), min(TILE, int(y1))):
        for x in range(max(0, int(x0)), min(TILE, int(x1))):
            buf[y][x] = mix_rgb(buf[y][x], col, alpha)


def paint_village(buf):
    paint_plains(buf)
    # Stone courtyard path
    for y in range(TILE):
        for x in range(TILE):
            u, v = x / TILE, y / TILE
            if abs(u - 0.5) < 0.11 or abs(v - 0.52) < 0.09:
                n = fbm(u * 26.0, v * 26.0, 2, 131)
                buf[y][x] = mix_rgb(buf[y][x], (0.46, 0.44, 0.38), 0.55 + 0.2 * n)
    # Three Han grey-tile roofed houses with warm lantern glow
    houses = [(36, 38, 108, 92), (148, 42, 222, 98), (52, 154, 132, 212)]
    for hx0, hy0, hx1, hy1 in houses:
        # Drop shadow
        draw_rect_blend(buf, hx0 + 6, hy0 + 8, hx1 + 8, hy1 + 10, (0.07, 0.08, 0.08), 0.58)
        # Wall base
        draw_rect_blend(buf, hx0 + 4, hy0 + 18, hx1 - 4, hy1, (0.52, 0.46, 0.36), 0.95)
        # Dark tiled roof with horizontal ridge & eaves
        mid_y = (hy0 + hy1) // 2 - 4
        for y in range(hy0, hy1 - 8):
            t = abs(y - mid_y) / max(1, (hy1 - hy0) * 0.5)
            roof_col = mix_rgb((0.28, 0.33, 0.35), (0.16, 0.20, 0.22), t)
            for x in range(hx0, hx1):
                rib = 0.08 if (x % 7 == 0) else 0.0
                c = (roof_col[0] + rib, roof_col[1] + rib, roof_col[2] + rib)
                buf[y][x] = c
        # Ridge beam
        draw_rect_blend(buf, hx0 - 2, mid_y - 2, hx1 + 2, mid_y + 2, (0.64, 0.56, 0.42), 0.95)
        # Warm window/lantern glow
        lx, ly = (hx0 + hx1) // 2, hy1 - 4
        for y in range(max(0, ly - 14), min(TILE, ly + 14)):
            for x in range(max(0, lx - 14), min(TILE, lx + 14)):
                d = math.hypot(x - lx, y - ly) / 14.0
                if d < 1.0:
                    buf[y][x] = mix_rgb(buf[y][x], (0.98, 0.68, 0.26), (1.0 - d) * 0.55)


def paint_stone_pass(buf):
    # Carved ancient stone fortress flagstones
    for y in range(TILE):
        for x in range(TILE):
            u, v = x / TILE, y / TILE
            n = fbm(u * 14.0, v * 14.0, 3, 151)
            row = y // 32
            sx = (x + (16 if row % 2 else 0)) % 48
            sy = y % 32
            seam = (sx < 2 or sy < 2)
            stone_var = hash2((x + (16 if row % 2 else 0)) // 48, row, 163)
            col = mix_rgb((0.27, 0.30, 0.29), (0.44, 0.45, 0.41), stone_var * 0.55 + n * 0.45)
            if seam:
                col = mix_rgb(col, (0.11, 0.14, 0.14), 0.72)
            elif sx == 2 or sy == 2:
                col = mix_rgb(col, (0.58, 0.57, 0.50), 0.26)
            buf[y][x] = col


def paint_camp(buf):
    paint_plains(buf)
    # Wooden palisade perimeter & two Han military tents + crimson banner
    for bx in range(28, 228, 12):
        draw_rect_blend(buf, bx, 26, bx + 6, 40, (0.34, 0.24, 0.15), 0.95)
        draw_rect_blend(buf, bx, 214, bx + 6, 228, (0.34, 0.24, 0.15), 0.95)
    tents = [(96, 108, 44), (170, 150, 36)]
    for cx, cy, r in tents:
        for y in range(max(0, cy - r - 6), min(TILE, cy + r + 10)):
            for x in range(max(0, cx - r - 6), min(TILE, cx + r + 10)):
                sd = math.hypot(x - cx - 6, y - cy - 7)
                if sd < r:
                    buf[y][x] = mix_rgb(buf[y][x], (0.08, 0.09, 0.08), (1.0 - sd / r) * 0.55)
                d = math.hypot(x - cx, y - cy)
                if d < r:
                    ang = math.atan2(y - cy, x - cx)
                    rib = 0.5 + 0.5 * math.cos(ang * 10.0)
                    lit = clamp01(0.62 - (x - cx) / (r * 1.4) - (y - cy) / (r * 1.6))
                    canvas = mix_rgb((0.46, 0.40, 0.30), (0.76, 0.69, 0.55), lit * 0.8 + rib * 0.2)
                    if d < r * 0.18:
                        canvas = (0.78, 0.58, 0.24)
                    buf[y][x] = canvas
    # Crimson camp banner
    draw_rect_blend(buf, 168, 56, 172, 106, (0.32, 0.22, 0.14), 1.0)
    draw_rect_blend(buf, 172, 58, 204, 78, (0.72, 0.17, 0.13), 0.95)
    draw_rect_blend(buf, 172, 60, 204, 63, (0.88, 0.68, 0.30), 0.90)


def paint_river(buf):
    for y in range(TILE):
        for x in range(TILE):
            u, v = x / TILE, y / TILE
            n1 = fbm(u * 6.0, v * 6.0, 4, 191)
            n2 = fbm(u * 16.0 + n1 * 1.4, v * 10.0 - n1 * 1.1, 3, 211)
            # Diagonal ancient jade-teal river channel with rocky banks
            center = 0.5 + 0.08 * math.sin(v * math.tau + n1 * 2.2)
            dist = abs((u - v * 0.35 + 0.17) - center)
            if dist > 0.34:
                # Riverbank stones & damp earth
                col = mix_rgb((0.22, 0.25, 0.21), (0.37, 0.35, 0.28), n1)
            else:
                depth = clamp01(1.0 - dist / 0.34)
                water = mix_rgb((0.16, 0.34, 0.36), (0.08, 0.21, 0.26), depth)
                ripple = max(0.0, math.sin((u * 14.0 + v * 22.0 + n2 * 5.0)) - 0.62) * 2.6
                water = mix_rgb(water, (0.56, 0.78, 0.76), ripple * 0.45)
                # Subtle shore foam
                if dist > 0.27:
                    foam = clamp01(1.0 - abs(dist - 0.305) / 0.035)
                    water = mix_rgb(water, (0.70, 0.80, 0.76), foam * 0.42)
                col = water
            buf[y][x] = col


def write_png(path, width, height, pixels):
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        row = pixels[y]
        for r, g, b in row:
            raw.append(int(clamp01(r) * 255.0))
            raw.append(int(clamp01(g) * 255.0))
            raw.append(int(clamp01(b) * 255.0))
            raw.append(255)

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 6)) + chunk(b"IEND", b"")
    path.write_bytes(png)


def main():
    painters = [
        paint_grass, paint_plains, paint_mountain, paint_forest,
        paint_village, paint_stone_pass, paint_camp, paint_river,
    ]
    atlas = [[(0.0, 0.0, 0.0) for _ in range(W)] for _ in range(H)]
    for idx, fn in enumerate(painters):
        tile = make_canvas()
        fn(tile)
        ox = (idx % COLS) * TILE
        oy = (idx // COLS) * TILE
        for y in range(TILE):
            atlas[oy + y][ox:ox + TILE] = tile[y]
    OUT.parent.mkdir(parents=True, exist_ok=True)
    write_png(OUT, W, H, atlas)
    print(f"Generated ancient painterly terrain atlas: {OUT} ({W}x{H})")


if __name__ == "__main__":
    main()
