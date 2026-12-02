extends Node

const MUSIC := {
	&"frontier": preload("res://assets/audio/music/frontier_watch.ogg"),
	&"battle": preload("res://assets/audio/music/siege_drums.ogg"),
}
const EFFECTS := {
	&"bow_draw": preload("res://assets/audio/sfx/bow_draw.ogg"),
	&"arrow_release": preload("res://assets/audio/sfx/arrow_release.ogg"),
	&"arrow_hit": preload("res://assets/audio/sfx/arrow_hit.ogg"),
	&"arrow_ground": preload("res://assets/audio/sfx/arrow_ground.ogg"),
	&"blade_swing": preload("res://assets/audio/sfx/blade_swing.ogg"),
	&"blade_clash": preload("res://assets/audio/sfx/blade_clash.ogg"),
	&"blade_hit": preload("res://assets/audio/sfx/blade_hit.ogg"),
	&"fire_launch": preload("res://assets/audio/sfx/fire_launch.ogg"),
	&"fire_hit": preload("res://assets/audio/sfx/fire_hit.ogg"),
	&"fire_ground": preload("res://assets/audio/sfx/fire_ground.ogg"),
	&"forest": preload("res://assets/audio/sfx/forest.ogg"),
	&"step_stone": preload("res://assets/audio/sfx/step_stone.ogg"),
	&"march_order": preload("res://assets/audio/sfx/march_order.ogg"),
	&"splash": preload("res://assets/audio/sfx/splash.ogg"),
	&"gate_hit": preload("res://assets/audio/sfx/gate_hit.ogg"),
	&"gate_break": preload("res://assets/audio/sfx/gate_break.ogg"),
	&"hold": preload("res://assets/audio/sfx/hold.ogg"),
	&"command": preload("res://assets/audio/sfx/command.ogg"),
	&"turn": preload("res://assets/audio/sfx/turn.ogg"),
	&"victory": preload("res://assets/audio/sfx/victory.ogg"),
	&"defeat": preload("res://assets/audio/sfx/defeat.ogg"),
}
const VARIANTS := {
	&"hoof": [preload("res://assets/audio/sfx/hoof.ogg"), preload("res://assets/audio/sfx/hoof_2.ogg")],
	&"step": [preload("res://assets/audio/sfx/step_1.ogg"), preload("res://assets/audio/sfx/step_2.ogg")],
	&"fire_cry": [preload("res://assets/audio/sfx/fire_cry_1.ogg"), preload("res://assets/audio/sfx/fire_cry_2.ogg")],
}
const MUSIC_BUS := &"Music"
const EFFECT_BUS := &"Effects"
const UI_BUS := &"UI"
const AMBIENCE_BUS := &"Ambience"
const EFFECT_LIMIT := 14
const FADE_SECONDS := 0.65
const IMPACT_PRIORITY := {
	&"blade_hit": 2, &"blade_clash": 2, &"fire_hit": 2, &"gate_hit": 2, &"gate_break": 3,
	&"victory": 3, &"defeat": 3, &"battle_drum": 2, &"war_horn": 2, &"war_cry": 2,
}
const SUB_PUNCH_CUES := {
	&"blade_hit": -7.5, &"blade_clash": -6.0, &"fire_hit": -3.5,
	&"gate_hit": -3.0, &"gate_break": 0.5,
}
const SYNTH_RATE := 22050

var current_track: StringName = &""
var current_ambience: StringName = &""
var _music_players: Array[AudioStreamPlayer] = []
var _ambience_player: AudioStreamPlayer
var _effect_players: Array[Node] = []
var _world_players: Array[Node] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _synth_cues: Dictionary = {}
var _ambience_loops: Dictionary = {}
var _last_variants: Dictionary = {}
var _last_hover_msec := 0
var _music_slot := 0
var _effect_slot := 0
var _ui_slot := 0
var _music_fade: Tween
var _ambience_fade: Tween
var _impact_duck: Tween
var _duck_gain := 1.0
var _battle_intensity := 0.0
var _world_mood: StringName = &"normal"
var _enabled := false
var _closing := false

func _ready() -> void:
	var has_window := DisplayServer.get_name() != "headless"
	_enabled = has_window or "--write-movie" in OS.get_cmdline_args()
	if not _enabled:
		return
	for bus in [MUSIC_BUS, EFFECT_BUS, UI_BUS, AMBIENCE_BUS]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_setup_bus_effects()
	_build_synth_cues()
	_build_ambience_loops()
	for track: AudioStreamOggVorbis in MUSIC.values():
		track.loop = true
	for index in range(2):
		_music_players.append(_player(MUSIC_BUS))
	_ambience_player = _player(AMBIENCE_BUS)
	for index in range(EFFECT_LIMIT):
		_effect_players.append(_player(EFFECT_BUS))
		var world_voice := AudioStreamPlayer2D.new()
		world_voice.bus = EFFECT_BUS
		world_voice.max_distance = 1750
		world_voice.attenuation = 0.24
		world_voice.panning_strength = 0.72
		add_child(world_voice)
		_world_players.append(world_voice)
	for index in range(6):
		_ui_players.append(_player(UI_BUS))
	SettingsManager.settings_changed.connect(_update_levels)
	_update_levels()
	if has_window:
		get_tree().auto_accept_quit = false
		get_tree().root.close_requested.connect(_close_game)

func _setup_bus_effects() -> void:
	var fx_idx := AudioServer.get_bus_index(EFFECT_BUS)
	if fx_idx >= 0 and AudioServer.get_bus_effect_count(fx_idx) == 0:
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.38
		reverb.damping = 0.58
		reverb.spread = 0.72
		reverb.wet = 0.16
		reverb.dry = 0.94
		AudioServer.add_bus_effect(fx_idx, reverb)
		var comp := AudioEffectCompressor.new()
		comp.threshold = -10.0
		comp.ratio = 3.2
		comp.attack_us = 3500.0
		comp.release_ms = 140.0
		comp.gain = 1.8
		AudioServer.add_bus_effect(fx_idx, comp)
	var mus_idx := AudioServer.get_bus_index(MUSIC_BUS)
	if mus_idx >= 0 and AudioServer.get_bus_effect_count(mus_idx) == 0:
		var eq := AudioEffectEQ6.new()
		eq.set_band_gain_db(0, 1.5)
		eq.set_band_gain_db(2, -1.5)
		eq.set_band_gain_db(3, -1.0)
		AudioServer.add_bus_effect(mus_idx, eq)

func _build_synth_cues() -> void:
	# UI tactile cues
	_synth_cues[&"ui_hover"] = _make_tone(0.055, [680.0, 1360.0], [0.55, 0.22], 0.003, 0.020, 0.08, 0.24)
	_synth_cues[&"ui_click"] = _make_tone(0.11, [420.0, 890.0, 1620.0], [0.65, 0.38, 0.16], 0.002, 0.036, 0.14, 0.44)
	_synth_cues[&"ui_confirm"] = _make_chord(0.28, [293.66, 440.0, 587.33], [0.55, 0.42, 0.30], 0.004, 0.105, 0.52)
	_synth_cues[&"ui_cancel"] = _make_tone(0.14, [330.0, 246.94], [0.55, 0.40], 0.003, 0.052, 0.08, 0.36)
	_synth_cues[&"unit_select"] = _make_tone(0.16, [520.0, 1080.0, 2140.0], [0.50, 0.35, 0.22], 0.002, 0.048, 0.20, 0.42)
	# Interior / Economy differentiated cues
	_synth_cues[&"coin_clink"] = _make_chord(0.32, [1975.5, 2637.0, 3136.0], [0.48, 0.38, 0.26], 0.002, 0.095, 0.42)
	_synth_cues[&"farm_rustle"] = _make_tone(0.24, [240.0, 390.0], [0.42, 0.26], 0.015, 0.090, 0.45, 0.38)
	_synth_cues[&"recruit_march"] = _make_drum(0.38, 124.0, 62.0, 0.003, 0.14, 0.32, 0.62)
	# Battlefield cinematic cues
	_synth_cues[&"impact_sub"] = _make_drum(0.36, 118.0, 44.0, 0.002, 0.13, 0.18, 0.85)
	_synth_cues[&"battle_drum"] = _make_drum(0.55, 138.0, 54.0, 0.003, 0.21, 0.26, 0.82)
	_synth_cues[&"war_horn"] = _make_horn(0.75, 146.83, 0.62)
	_synth_cues[&"war_cry"] = _make_war_cry(0.72, 0.56)
	_synth_cues[&"victory_fanfare"] = _make_chord(0.85, [293.66, 369.99, 440.0, 587.33], [0.50, 0.44, 0.42, 0.36], 0.012, 0.32, 0.58)

func _build_ambience_loops() -> void:
	# Seamless 3.0s procedural ambience loops (no external .import files required)
	_ambience_loops[&"world"] = _make_ambience(3.0, 0.04, 0.0, 0.20)
	_ambience_loops[&"battle"] = _make_ambience(3.0, 0.07, 0.08, 0.26)
	_ambience_loops[&"waterfront"] = _make_ambience(3.0, 0.16, 0.0, 0.24)
	_ambience_loops[&"rain"] = _make_ambience(3.0, 0.28, 0.0, 0.30)

func _make_ambience(dur: float, lp_cut: float, crackle: float, peak: float) -> AudioStreamWAV:
	var count := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = int((lp_cut + crackle + 0.1) * 9973.0)
	var prev := 0.0
	var max_v := 0.001
	for i in range(count):
		var t := float(i) / SYNTH_RATE
		var white := rng.randf_range(-1.0, 1.0)
		prev = prev + lp_cut * (white - prev)
		var swell := 0.72 + 0.28 * sin(TAU * t / dur)
		var s := prev * swell
		if crackle > 0.0 and rng.randf() < 0.0018:
			s += rng.randf_range(-1.0, 1.0) * crackle
		buf[i] = s
		max_v = maxf(max_v, absf(s))
	# Crossfade loop seam cleanly (last 10% blended into first 10%)
	var seam := count / 10
	for i in range(seam):
		var w := float(i) / float(seam)
		buf[i] = lerpf(buf[count - seam + i], buf[i], w)
	var scale := peak / max_v
	for i in range(count):
		buf[i] *= scale
	var wav := _make_wav(buf)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count - 1
	return wav

func _make_war_cry(dur: float, peak: float) -> AudioStreamWAV:
	var count := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42081
	var max_v := 0.001
	for i in range(count):
		var t := float(i) / SYNTH_RATE
		var u := t / dur
		var env := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.55, 1.0, u))
		var crowd := 0.0
		for f in [165.0, 218.0, 290.0, 385.0, 520.0]:
			crowd += sin(TAU * (f * (1.04 - 0.12 * u)) * t + sin(t * 24.0) * 0.4) * 0.22
		var shout := (crowd + rng.randf_range(-0.35, 0.35)) * env
		buf[i] = shout
		max_v = maxf(max_v, absf(shout))
	var scale := peak / max_v
	for i in range(count):
		buf[i] *= scale
	return _make_wav(buf)

func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		pcm.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SYNTH_RATE
	wav.stereo = false
	wav.data = pcm
	return wav

func _make_tone(dur: float, freqs: Array, weights: Array, attack: float, decay: float, noise_amt: float, peak: float) -> AudioStreamWAV:
	var count := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(freqs[0] * 100.0)
	var max_v := 0.001
	for i in range(count):
		var t := float(i) / SYNTH_RATE
		var env := (1.0 - exp(-t / attack)) * exp(-t / decay)
		var s := 0.0
		for k in range(freqs.size()):
			s += sin(TAU * float(freqs[k]) * t) * float(weights[k]) * exp(-t * float(k) * 8.0)
		s += rng.randf_range(-1.0, 1.0) * noise_amt * exp(-t / maxf(0.008, decay * 0.35))
		s *= env
		buf[i] = s
		max_v = maxf(max_v, absf(s))
	var scale := peak / max_v
	for i in range(count):
		buf[i] *= scale
	return _make_wav(buf)

func _make_chord(dur: float, freqs: Array, weights: Array, attack: float, decay: float, peak: float) -> AudioStreamWAV:
	var count := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var max_v := 0.001
	for i in range(count):
		var t := float(i) / SYNTH_RATE
		var s := 0.0
		for k in range(freqs.size()):
			var delay := float(k) * 0.024
			if t < delay:
				continue
			var lt := t - delay
			var env := (1.0 - exp(-lt / attack)) * exp(-lt / decay)
			s += (sin(TAU * float(freqs[k]) * lt) + 0.32 * sin(TAU * float(freqs[k]) * 2.0 * lt)) * float(weights[k]) * env
		buf[i] = s
		max_v = maxf(max_v, absf(s))
	var scale := peak / max_v
	for i in range(count):
		buf[i] *= scale
	return _make_wav(buf)

func _make_drum(dur: float, f_start: float, f_end: float, attack: float, decay: float, skin_noise: float, peak: float) -> AudioStreamWAV:
	var count := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f_start * 37.0)
	var phase := 0.0
	var max_v := 0.001
	for i in range(count):
		var t := float(i) / SYNTH_RATE
		var freq := f_end + (f_start - f_end) * exp(-t / 0.042)
		phase += TAU * freq / SYNTH_RATE
		var env := (1.0 - exp(-t / attack)) * exp(-t / decay)
		var body := sin(phase) + 0.35 * sin(phase * 1.58) * exp(-t / 0.06)
		var slap := rng.randf_range(-1.0, 1.0) * skin_noise * exp(-t / 0.016)
		var s := tanh((body * env + slap) * 1.35)
		buf[i] = s
		max_v = maxf(max_v, absf(s))
	var scale := peak / max_v
	for i in range(count):
		buf[i] *= scale
	return _make_wav(buf)

func _make_horn(dur: float, base_freq: float, peak: float) -> AudioStreamWAV:
	var count := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var max_v := 0.001
	for i in range(count):
		var t := float(i) / SYNTH_RATE
		var u := t / dur
		var env := smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.68, 1.0, u))
		var bend := 1.0 - 0.06 * exp(-t / 0.09) + 0.006 * sin(TAU * 4.8 * t)
		phase += TAU * base_freq * bend / SYNTH_RATE
		var s := (sin(phase) * 0.65 + sin(phase * 2.0) * 0.42 + sin(phase * 3.0) * 0.24 + sin(phase * 4.0) * 0.10) * env
		buf[i] = s
		max_v = maxf(max_v, absf(s))
	var scale := peak / max_v
	for i in range(count):
		buf[i] *= scale
	return _make_wav(buf)

func _player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player

func _update_levels(_key := "", _value: Variant = null) -> void:
	var master: float = SettingsManager.master_volume
	_set_bus_level(MUSIC_BUS, master * SettingsManager.bgm_volume * 0.53 * _duck_gain * (1.0 + _battle_intensity * 0.14))
	_set_bus_level(EFFECT_BUS, master * SettingsManager.sfx_volume * 0.80)
	_set_bus_level(UI_BUS, master * SettingsManager.sfx_volume * 0.62)
	_set_bus_level(AMBIENCE_BUS, master * SettingsManager.bgm_volume * 0.34)

func _set_bus_level(bus: StringName, gain: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, gain <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, gain)))

func set_battle_intensity(level: float) -> void:
	_battle_intensity = clampf(level, 0.0, 1.0)
	if not _enabled:
		return
	for player in _music_players:
		if player.playing and current_track == &"battle":
			player.pitch_scale = 1.0 + _battle_intensity * 0.045
	_update_levels()

func set_world_mood(mood: StringName) -> void:
	if not _enabled or _closing or mood == _world_mood:
		return
	_world_mood = mood
	if current_track != &"frontier":
		return
	var target_pitch := 1.0
	if mood == &"invasion":
		target_pitch = 1.045
	elif mood == &"coalition":
		target_pitch = 0.965
	for player in _music_players:
		if player.playing:
			var tw := create_tween()
			tw.tween_property(player, "pitch_scale", target_pitch, 0.65)
	play_ambience(&"battle" if mood == &"invasion" else &"world")

func play_ambience(kind: StringName) -> void:
	if not _enabled or _closing or kind == current_ambience:
		return
	current_ambience = kind
	if _ambience_fade != null:
		_ambience_fade.kill()
	if not _ambience_loops.has(kind):
		if _ambience_player != null:
			_ambience_player.stop()
		return
	_ambience_player.stream = _ambience_loops[kind]
	_ambience_player.volume_db = -42.0
	_ambience_player.play()
	_ambience_fade = create_tween()
	_ambience_fade.tween_property(_ambience_player, "volume_db", -6.0, 0.85)

func play_bgm(track: StringName) -> void:
	if not _enabled or _closing or not MUSIC.has(track):
		return
	var current_player := _music_players[_music_slot]
	if track == current_track and current_player.playing and current_player.stream == MUSIC[track]:
		return
	if _music_fade != null:
		_music_fade.kill()
		_music_fade = null
	var prev_player := current_player
	_music_slot = (_music_slot + 1) % _music_players.size()
	var next_player := _music_players[_music_slot]
	if current_track == &"battle" or track == &"battle":
		for effect in _effect_players + _world_players:
			effect.stop()
		if _impact_duck != null:
			_impact_duck.kill()
		_set_duck(1.0)
		_battle_intensity = 0.0
	current_track = track
	next_player.stop()
	next_player.stream = MUSIC[track]
	next_player.pitch_scale = 1.0
	if track == &"frontier" and _world_mood == &"invasion":
		next_player.pitch_scale = 1.045
	elif track == &"frontier" and _world_mood == &"coalition":
		next_player.pitch_scale = 0.965
	next_player.volume_db = -40.0
	next_player.play()
	_music_fade = create_tween().set_parallel(true)
	_music_fade.tween_method(_set_gain.bind(next_player), 0.02, 1.0, FADE_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if prev_player != next_player and prev_player.playing:
		_music_fade.tween_method(_set_gain.bind(prev_player), 1.0, 0.01, FADE_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_music_fade.chain().tween_callback(func():
			prev_player.stop()
			prev_player.stream = null
			prev_player.volume_db = -80.0
		)

func _set_gain(gain: float, player: AudioStreamPlayer) -> void:
	player.volume_db = linear_to_db(maxf(0.001, gain))

func play_ui(cue: StringName, volume_db := 0.0) -> void:
	if not _enabled or _closing or not _synth_cues.has(cue):
		return
	if cue == &"ui_hover":
		var now := Time.get_ticks_msec()
		if now - _last_hover_msec < 55:
			return
		_last_hover_msec = now
	var voice := _ui_players[_ui_slot]
	_ui_slot = (_ui_slot + 1) % _ui_players.size()
	voice.stop()
	voice.stream = _synth_cues[cue]
	voice.volume_db = volume_db
	voice.pitch_scale = 1.0 + randf_range(-0.04, 0.04)
	voice.play()

func play_sfx(cue: StringName, volume_db := 0.0) -> void:
	if _synth_cues.has(cue) and String(cue).begins_with("ui_"):
		play_ui(cue, volume_db)
		return
	_play_effect(cue, volume_db, null)

func play_world(cue: StringName, location: Vector2, volume_db := 0.0) -> void:
	_play_effect(cue, volume_db, location)

func _play_effect(cue: StringName, volume_db: float, location: Variant) -> void:
	if not _enabled or _closing:
		return
	var clip: AudioStream
	if VARIANTS.has(cue):
		var clips: Array = VARIANTS[cue]
		var index := (int(_last_variants.get(cue, -1)) + 1) % clips.size()
		_last_variants[cue] = index
		clip = clips[index]
	elif EFFECTS.has(cue):
		clip = EFFECTS.get(cue)
	else:
		clip = _synth_cues.get(cue)
	if clip == null:
		return
	_dispatch_voice(clip, int(IMPACT_PRIORITY.get(cue, 0)), volume_db, location)
	if SUB_PUNCH_CUES.has(cue) and _synth_cues.has(&"impact_sub"):
		_dispatch_voice(_synth_cues[&"impact_sub"], 2, float(SUB_PUNCH_CUES[cue]) + volume_db * 0.5, location)
	var priority := int(IMPACT_PRIORITY.get(cue, 0))
	if priority >= 2 and current_track == &"battle":
		_duck_music(0.50 if priority == 3 else 0.68)

func _dispatch_voice(clip: AudioStream, priority: int, volume_db: float, location: Variant) -> void:
	var players := _effect_players if location == null else _world_players
	var slot := -1
	var weakest := priority + 1
	for offset in range(players.size()):
		var index := (_effect_slot + offset) % players.size()
		var candidate := players[index]
		if not candidate.playing:
			slot = index
			break
		var active_priority := int(candidate.get_meta(&"priority", 0))
		if active_priority < weakest:
			weakest = active_priority
			slot = index
	if slot < 0:
		return
	_effect_slot = (slot + 1) % players.size()
	var voice := players[slot]
	voice.stop()
	voice.set_meta(&"priority", priority)
	if location != null:
		(voice as AudioStreamPlayer2D).global_position = location
	voice.stream = clip
	voice.volume_db = volume_db
	var deviation := 0.036 if priority > 0 else 0.074
	voice.pitch_scale = 1.0 + randf_range(-deviation, deviation)
	voice.play()

func _duck_music(gain: float) -> void:
	if _impact_duck != null:
		_impact_duck.kill()
	var dip := minf(gain, _duck_gain)
	_impact_duck = create_tween()
	_impact_duck.tween_method(_set_duck, _duck_gain, dip, 0.045)
	_impact_duck.tween_interval(0.08)
	_impact_duck.tween_method(_set_duck, dip, 1.0, 0.29).set_trans(Tween.TRANS_QUAD)

func _set_duck(gain: float) -> void:
	_duck_gain = gain
	_update_levels()

func _close_game() -> void:
	if _closing:
		return
	_closing = true
	if _music_fade != null:
		_music_fade.kill()
	if _ambience_fade != null:
		_ambience_fade.kill()
	for player in _music_players:
		player.stop()
	if _ambience_player != null:
		_ambience_player.stop()
	if _impact_duck != null:
		_impact_duck.kill()
	for player in _effect_players + _world_players + _ui_players:
		player.stop()
	await get_tree().create_timer(0.20).timeout
	get_tree().quit()
