extends Node2D
class_name BattlePiece

const TROOPS := preload("res://assets/characters/battle_troops.png")
const HEROES := preload("res://assets/characters/battle_heroes.png")
const COMMANDERS := preload("res://assets/characters/battle_field_commanders.png")
const TROOP_CELLS := [2, 0, 1, 3, 4, 5]
const TROOP_NAMES := ["骑兵", "步兵", "弓兵", "水军", "精锐骑兵", "玄兵"]
const HERO_CELLS := {"吕布": 0, "关羽": 1, "张飞": 3, "刘备": 4, "曹操": 5, "黄忠": 7, "诸葛亮": 8}
const COMMANDER_CELLS := {"马腾": 0, "韩遂": 1, "张鲁": 2, "张卫": 3, "赵云": 4, "董卓": 5}
const COMMANDER_ART_TYPE := {"吕布": 4, "关羽": 1, "张飞": 0, "刘备": 0, "曹操": 0,
	"黄忠": 2, "诸葛亮": 1, "马腾": 0, "韩遂": 0, "张鲁": 2, "张卫": 0, "赵云": 1, "董卓": 0}
const HEIGHT := 98.0

var unit: Dictionary = {}
var friendly := true
var selected := false
var targetable := false
var initial_arms := 1
var displayed_arms := 0.0
var ghost_arms := 0.0
var miniature: AtlasTexture
var escort: AtlasTexture
var facing := 1.0
var sprite_lift := 0.0
var sprite_lean := 0.0
var sprite_pose := Vector2.ONE
var recoil := Vector2.ZERO
var selection_pulse := 0.0
var selection_motion: Tween
var ghost_motion: Tween
var idle_time := 0.0
var idle_phase := 0.0
var _redraw_accum := 0.0
var hit_flash := 0.0
var afterimages: Array[Dictionary] = []
var callout_text := ""
var callout_alpha := 0.0
var callout_color := UITheme.BRASS
var callout_tween: Tween
var low_hp_shouted := false

static func troop_name(arms_type: int) -> String:
	return TROOP_NAMES[clampi(arms_type, 0, TROOP_NAMES.size() - 1)]

static func art_for(data: Dictionary) -> AtlasTexture:
	var commander: String = data.name
	if commander == "关羽" and bool(data.get("has_red_hare", false)):
		return _cell(HEROES, 2, 3)
	if HERO_CELLS.has(commander):
		return _cell(HEROES, HERO_CELLS[commander], 3)
	if COMMANDER_CELLS.has(commander):
		return _cell(COMMANDERS, COMMANDER_CELLS[commander], 2)
	return _troop_art(int(data.arms_type))

static func _troop_art(arms_type: int) -> AtlasTexture:
	return _cell(TROOPS, TROOP_CELLS[clampi(arms_type, 0, TROOP_CELLS.size() - 1)], 2)

static func _cell(sheet: Texture2D, index: int, rows: int) -> AtlasTexture:
	var art := AtlasTexture.new()
	art.atlas = sheet
	var cell_size := sheet.get_size() / Vector2(3, rows)
	@warning_ignore("integer_division")
	var cell := Vector2(index % 3, index / 3)
	art.region = Rect2((cell * cell_size).floor(), cell_size.floor())
	art.filter_clip = true
	return art

func configure(data: Dictionary, allied: bool) -> void:
	unit = data
	friendly = allied
	facing = 1.0 if allied else -1.0
	initial_arms = maxi(1, maxi(int(unit.arms), int(unit.get("opening_arms", 0))))
	displayed_arms = float(unit.arms)
	ghost_arms = displayed_arms
	idle_phase = float(hash(str(data.get("name", "")) + str(allied)) % 628) / 100.0
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	miniature = art_for(unit)
	set_process(true)
	var type := int(unit.arms_type)
	var has_hare := bool(unit.get("has_red_hare", false))
	if not has_hare and type != int(COMMANDER_ART_TYPE.get(unit.name, type)):
		escort = miniature
		miniature = _troop_art(type)

func update_piece(data: Dictionary, is_selected: bool, can_target: bool) -> void:
	if is_selected and not selected:
		GameAudio.play_sfx(&"unit_select", -7.0)
		if selection_motion != null:
			selection_motion.kill()
		selection_motion = create_tween()
		selection_motion.tween_method(func(value: float):
			selection_pulse = value
			queue_redraw()
		, 1.0, 0.0, 0.42)
	unit = data
	var new_arms := float(data.arms)
	if new_arms < displayed_arms and not SettingsManager.reduced_motion:
		_animate_ghost(new_arms)
	else:
		ghost_arms = new_arms
	displayed_arms = new_arms
	selected = is_selected
	targetable = can_target
	visible = int(data.arms) > 0
	queue_redraw()

func _animate_ghost(target_arms: float) -> void:
	if ghost_motion != null:
		ghost_motion.kill()
	ghost_motion = create_tween()
	ghost_motion.tween_interval(0.24)
	ghost_motion.tween_method(func(v: float):
		ghost_arms = v
		queue_redraw()
	, ghost_arms, target_arms, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func hit_test(point: Vector2) -> bool:
	if miniature == null:
		return false
	var width := HEIGHT * miniature.get_width() / miniature.get_height()
	return visible and Rect2(position - Vector2(width / 2, HEIGHT), Vector2(width, HEIGHT + 26)).has_point(point)

func _process(delta: float) -> void:
	if not visible:
		return
	if SettingsManager.reduced_motion:
		if not afterimages.is_empty():
			afterimages.clear()
			queue_redraw()
		return
	idle_time += delta
	var had_afterimages := not afterimages.is_empty()
	for i in range(afterimages.size() - 1, -1, -1):
		afterimages[i].alpha -= delta * 4.5
		if afterimages[i].alpha <= 0.0:
			afterimages.remove_at(i)
	_redraw_accum += delta
	if had_afterimages or _redraw_accum >= 0.033:
		_redraw_accum = 0.0
		queue_redraw()

func _add_afterimage(offset: Vector2, lean: float) -> void:
	if SettingsManager.reduced_motion:
		return
	afterimages.append({"offset": offset, "lean": lean, "alpha": 0.48})
	if afterimages.size() > 4:
		afterimages.pop_front()

func walk(steps: PackedVector2Array, surfaces: PackedByteArray, ground: Node2D) -> void:
	if steps.is_empty():
		return
	var has_hare := bool(unit.get("has_red_hare", false))
	var mounted := int(unit.arms_type) in [0, 4] or has_hare
	var trail: CombatVfx.TimedTrail = (
		CombatVfx.red_hare_trail(ground) if has_hare else (CombatVfx.mount_trail(ground) if mounted else null)
	)
	_face(steps[0])
	var start_pose := create_tween()
	start_pose.tween_method(_pose, 0.0, -0.85, 0.06)
	await start_pose.finished
	for index in range(steps.size()):
		var start := position
		var point := steps[index]
		var direction := (point - start).normalized()
		var next_surface := int(surfaces[index + 1])
		var duration := (0.125 if has_hare else (0.135 if mounted else 0.165)) + (0.035 if next_surface == CombatVfx.Surface.WATER else 0.0)
		_face(point)
		if trail != null:
			trail.sample(position - direction * 10.0 + Vector2(0, 5))
		var motion := create_tween()
		motion.tween_method(func(t: float):
			var distance := 0.5 - cos(t * PI) * 0.5 if steps.size() == 1 else t
			position = start.lerp(point, distance)
			var gait := sin(t * TAU - 0.42)
			sprite_lift = absf(gait) * (13.0 if has_hare else (10.0 if mounted else 5.5))
			sprite_lean = facing * (0.12 + gait * 0.048)
			sprite_pose = Vector2(1.0 - gait * 0.052, 1.0 + gait * 0.062)
			if trail != null:
				trail.sample(position - direction * 10.0 + Vector2(0, 5))
			queue_redraw()
		, 0.0, 1.0, duration)
		var solo := steps.size() == 1
		motion.parallel().tween_callback(CombatVfx.ground_step.bind(
			ground, start.lerp(point, 0.19 if solo else 0.29), direction, mounted, int(surfaces[index]), false
		)).set_delay(duration * 0.29)
		motion.parallel().tween_callback(CombatVfx.ground_step.bind(
			ground, start.lerp(point, 0.93 if solo else 0.83), direction, mounted, next_surface, true
		)).set_delay(duration * 0.83)
		await motion.finished
	if trail != null:
		trail.finish()
	var arrival := create_tween()
	arrival.tween_method(func(progress: float):
		sprite_lift = lerpf(3.5, 0.0, progress)
		_pose(-sin(progress * PI) * 0.52)
	, 0.0, 1.0, 0.088)
	await arrival.finished
	sprite_lift = 0.0
	_pose(0.0)

func _face(point: Vector2) -> void:
	if absf(point.x - position.x) > 1.0:
		facing = signf(point.x - position.x)

func aim(point: Vector2, draw_bow := false) -> void:
	_face(point)
	if draw_bow:
		GameAudio.play_world(&"bow_draw", global_position, -6.0)
	var motion := create_tween()
	motion.tween_method(_pose, 0.0, -0.90, 0.12 if draw_bow else 0.10).set_trans(Tween.TRANS_QUAD)
	motion.tween_method(_pose, -0.90, 0.18, 0.055)
	motion.tween_method(_pose, 0.18, 0.0, 0.03)
	await motion.finished
	_pose(0.0)

func strike(point: Vector2, on_impact: Callable, bash := false) -> void:
	_face(point)
	var origin := position
	var direction := (point - origin).normalized()
	var mounted := int(unit.arms_type) in [0, 4] or bool(unit.get("has_red_hare", false))
	var motion := create_tween().set_trans(Tween.TRANS_QUAD)
	motion.tween_property(self, "position", origin - direction * (14.0 if mounted else 10.0), 0.105)
	motion.parallel().tween_method(_pose, 0.0, -1.05, 0.105)
	motion.tween_callback(func():
		var cue: StringName = (&"hoof" if mounted else &"step_stone") if bash else &"blade_swing"
		GameAudio.play_world(cue, global_position, -5.5 if bash else -3.0)
		_add_afterimage(-direction * 22.0, -facing * 0.16)
	)
	motion.tween_property(self, "position", origin + direction * (40.0 if mounted else 32.0), 0.075).set_ease(Tween.EASE_IN)
	motion.parallel().tween_method(_pose, -1.05, 1.08, 0.075)
	motion.tween_callback(func():
		_add_afterimage(-direction * 14.0, facing * 0.15)
		on_impact.call()
	)
	motion.tween_interval(0.04)
	motion.tween_property(self, "position", origin, 0.20).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_method(_pose, 1.08, 0.0, 0.20)
	await motion.finished

func say_callout(text: String, accent := UITheme.BRASS, duration := 1.75) -> void:
	if text.is_empty() or not visible:
		return
	callout_text = text
	callout_color = accent
	if callout_tween != null:
		callout_tween.kill()
	callout_alpha = 1.0
	queue_redraw()
	callout_tween = create_tween()
	if not SettingsManager.reduced_motion:
		callout_tween.tween_method(func(v: float):
			callout_alpha = v
			queue_redraw()
		, 0.0, 1.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	callout_tween.tween_interval(duration)
	callout_tween.tween_method(func(v: float):
		callout_alpha = v
		queue_redraw()
	, 1.0, 0.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	callout_tween.tween_callback(func():
		callout_text = ""
		callout_alpha = 0.0
		queue_redraw()
	)

func _pose(weight: float) -> void:
	sprite_lean = facing * weight * 0.18
	sprite_pose = Vector2(1.0 + weight * 0.10, 1.0 - weight * 0.085)
	queue_redraw()

func react(remaining: int, direction: Vector2) -> Tween:
	var defeated := remaining <= 0
	var motion := create_tween()
	hit_flash = 1.0
	modulate = Color(1.95, 1.45, 1.15)
	var end := Color(1, 1, 1, 0) if defeated else Color.WHITE
	var knock := direction.normalized() * (22.0 if defeated else 12.0)
	_animate_ghost(float(remaining))
	motion.tween_method(func(t: float):
		hit_flash = 1.0 - t
		var jitter := Vector2(sin(t * 48.0), cos(t * 36.0)) * (1.0 - t) * 3.0
		recoil = knock * t + jitter + Vector2(0.0, t * 10.0 if defeated else 0.0)
		sprite_lean = t * signf(direction.x) * (0.44 if defeated else 0.22)
		sprite_pose = Vector2(1.0 + t * 0.10, 1.0 - t * (0.28 if defeated else 0.10))
		queue_redraw()
	, 0.0, 1.0, 0.075)
	motion.parallel().tween_property(self, "modulate", end, 0.26)
	motion.parallel().tween_property(self, "displayed_arms", float(remaining), 0.20)
	if not defeated:
		motion.parallel().tween_method(func(t: float):
			recoil = knock * t
			sprite_lean = t * signf(direction.x) * 0.22
			sprite_pose = Vector2(1.0 + t * 0.10, 1.0 - t * 0.10)
			queue_redraw()
		, 1.0, 0.0, 0.18).set_delay(0.075)
	motion.chain().tween_callback(func():
		if defeated:
			hide()
		hit_flash = 0.0
		recoil = Vector2.ZERO
		sprite_lean = 0.0
		sprite_pose = Vector2.ONE
		modulate = Color.WHITE
		queue_redraw()
	)
	return motion

func _draw() -> void:
	if miniature == null:
		return
	var team := UITheme.JADE if friendly else UITheme.RUST
	var ring := UITheme.BRASS if selected else team
	var held := bool(unit.get("held", false))
	var chaos := bool(unit.get("chaos", false))
	var silenced := bool(unit.get("silenced", false))
	var has_hare := bool(unit.get("has_red_hare", false))
	var mounted := int(unit.arms_type) in [0, 4] or has_hare
	var can_act := bool(unit.get("can_act", true))

	# Living idle breathing motion
	var breathe := 0.0
	var idle_bob := 0.0
	if not SettingsManager.reduced_motion:
		var speed := 3.1 if mounted else 2.3
		breathe = sin(idle_time * speed + idle_phase)
		idle_bob = (0.5 + 0.5 * breathe) * (2.6 if mounted else 1.6)
	var total_lift := sprite_lift + idle_bob
	var shadow_scale := clampf(1.0 - total_lift * 0.015, 0.65, 1.0)

	# Ground ellipse shadow & tactical base ring
	var ground := PackedVector2Array()
	for step in range(33):
		var angle := TAU * step / 32.0
		ground.append(Vector2(cos(angle) * 33.0 * shadow_scale, sin(angle) * 13.5 * shadow_scale))
	draw_colored_polygon(ground, Color(0.015, 0.028, 0.030, 0.84 * shadow_scale))

	var outer_ring := PackedVector2Array()
	for step in range(33):
		var angle := TAU * step / 32.0
		outer_ring.append(Vector2(cos(angle) * 34.0, sin(angle) * 14.0))
	draw_polyline(outer_ring, ring, 2.8 if selected else 1.7, true)

	# Red Hare crimson ember aura ring
	if has_hare:
		var aura_alpha := 0.45 + 0.25 * sin(idle_time * 4.5 + idle_phase)
		var aura := PackedVector2Array()
		for step in range(33):
			var angle := TAU * step / 32.0
			aura.append(Vector2(cos(angle) * 38.0, sin(angle) * 16.0))
		draw_polyline(aura, Color(UITheme.EMBER, aura_alpha), 2.2, true)

	# Rotating bronze tactical ticks when selected
	if selected:
		var rot := idle_time * 1.4 if not SettingsManager.reduced_motion else 0.0
		for k in range(4):
			var a := rot + k * PI * 0.5
			var p0 := Vector2(cos(a) * 36.0, sin(a) * 15.0)
			var p1 := Vector2(cos(a) * 43.0, sin(a) * 18.0)
			draw_line(p0, p1, UITheme.BRASS, 2.4, true)
		if selection_pulse > 0.0:
			var scale_factor := 1.0 + (1.0 - selection_pulse) * 0.62
			var wave := PackedVector2Array()
			for pt in outer_ring:
				wave.append(pt * scale_factor)
			draw_polyline(wave, Color(ring, selection_pulse * 0.78), 2.2, true)

	if held:
		var left := PackedVector2Array([Vector2(-38, -9), Vector2(-38, 7), Vector2(-24, 15)])
		var right := PackedVector2Array([Vector2(38, -9), Vector2(38, 7), Vector2(24, 15)])
		draw_polyline(left, UITheme.JADE, 2.8, true)
		draw_polyline(right, UITheme.JADE, 2.8, true)

	if chaos:
		var chaos_col := Color("#ff6b4a")
		var cleft := PackedVector2Array([Vector2(-40, -14), Vector2(-34, 0), Vector2(-40, 12)])
		var cright := PackedVector2Array([Vector2(40, -14), Vector2(34, 0), Vector2(40, 12)])
		draw_polyline(cleft, chaos_col, 2.8, true)
		draw_polyline(cright, chaos_col, 2.8, true)

	if silenced:
		var sil_col := Color("#c084fc")
		var sring := PackedVector2Array()
		for step in range(33):
			var angle := TAU * step / 32.0
			sring.append(Vector2(cos(angle) * 36.0, sin(angle) * 15.0))
		draw_polyline(sring, sil_col, 2.2, true)

	if targetable:
		var pulse_off := (0.5 + 0.5 * sin(idle_time * 6.5)) * 4.0 if not SettingsManager.reduced_motion else 0.0
		var bracket_col := Color("#6effb0") if friendly else Color("#ffd18a")
		var bracket := PackedVector2Array([
			Vector2(-36 - pulse_off, -8), Vector2(-46 - pulse_off, 0), Vector2(-36 - pulse_off, 8)
		])
		draw_polyline(bracket, bracket_col, 3.2, true)
		draw_set_transform(Vector2.ZERO, PI)
		draw_polyline(bracket, bracket_col, 3.2, true)
		draw_set_transform(Vector2.ZERO)

	var width := HEIGHT * miniature.get_width() / miniature.get_height()
	var sprite_rect := Rect2(Vector2(-width * 0.5, -HEIGHT + 1.0), Vector2(width, HEIGHT))
	var breath_scale := Vector2(1.0 - breathe * 0.014, 1.0 + breathe * 0.018)

	# Draw lunge afterimages behind unit
	for ghost in afterimages:
		draw_set_transform(ghost.offset - Vector2(0, total_lift), ghost.lean, Vector2(facing, 1.0) * sprite_pose)
		draw_texture_rect(miniature, sprite_rect, false, Color(ring, ghost.alpha * 0.55))

	# Subtle team rim silhouette behind unit for crisp battlefield readability
	draw_set_transform(recoil - Vector2(0, total_lift), sprite_lean, Vector2(facing, 1.0) * sprite_pose * breath_scale * 1.055)
	draw_texture_rect(miniature, sprite_rect, false, Color(team, 0.24 if selected else 0.14))

	# Draw main unit sprite
	draw_set_transform(recoil - Vector2(0, total_lift), sprite_lean, Vector2(facing, 1.0) * sprite_pose * breath_scale)
	var tint := Color.WHITE if can_act else Color("#959c98")
	if hit_flash > 0.0:
		tint = tint.lerp(Color(1.6, 1.4, 1.2), hit_flash)
	if escort != null:
		draw_texture_rect(escort, Rect2(-61, -62, 65, 65), false, tint)
	draw_texture_rect(miniature, sprite_rect, false, tint)
	draw_set_transform(Vector2.ZERO)

	# Low-HP battle damage warning (rising dark smoke wisps & crimson pulse under 35%)
	var live_ratio := clampf(displayed_arms / initial_arms, 0.0, 1.0)
	if live_ratio > 0.0 and live_ratio <= 0.35 and not SettingsManager.reduced_motion:
		var warn_a := 0.35 + 0.30 * sin(idle_time * 6.0 + idle_phase)
		draw_polyline(outer_ring, Color(UITheme.EMBER, warn_a), 2.4, true)
		for w in range(3):
			var wp := fmod(idle_time * 0.9 + w * 0.33 + idle_phase, 1.0)
			var wpos := Vector2(sin(wp * TAU + w) * 14.0, -24.0 - wp * 48.0)
			draw_circle(wpos, 3.5 + wp * 5.5, Color(0.12, 0.10, 0.10, (1.0 - wp) * 0.42))

	# Ornate unit nameplate & Ghost HP bar
	var caption := "%s  %d" % [unit.name, roundi(displayed_arms)]
	if chaos:
		caption += " · 乱"
	elif held:
		caption += " · 定"
	elif silenced:
		caption += " · 禁"
	var font := UITheme.BODY_FONT
	var text_width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var line_width := maxf(text_width + 16.0, 68.0)
	var plate := Rect2(-line_width * 0.5, 10, line_width, 23)
	draw_rect(plate.grow(1.0), Color("#080d0d"))
	draw_rect(plate, Color("#111b1ae8"))
	draw_rect(plate, ring.darkened(0.25) if selected else UITheme.BORDER, false, 1.0)
	draw_string(font, Vector2(-text_width * 0.5, 25), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.PAPER)

	# Dual-layer HP bar (Ghost damage trail + live ratio)
	var bar_rect := Rect2(-line_width * 0.5, 31, line_width, 4)
	draw_rect(bar_rect, Color("#24302c"))
	var ghost_ratio := clampf(ghost_arms / initial_arms, 0.0, 1.0)
	if ghost_ratio > live_ratio:
		draw_rect(Rect2(bar_rect.position, Vector2(line_width * ghost_ratio, 4)), Color("#ffe3a8"))
	var hp_col := team if (not friendly or live_ratio > 0.35) else UITheme.EMBER
	draw_rect(Rect2(bar_rect.position, Vector2(line_width * live_ratio, 4)), hp_col)

	# Hero battlefield speech callout bubble
	if callout_alpha > 0.01 and not callout_text.is_empty():
		var b_font := UITheme.BODY_FONT
		var b_size := b_font.get_string_size(callout_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var b_w := maxf(b_size.x + 20.0, 74.0)
		var b_h := 26.0
		var lift_y := -HEIGHT - 34.0 - (1.0 - callout_alpha) * 10.0
		var bubble := Rect2(-b_w * 0.5, lift_y, b_w, b_h)
		var bg := Color(0.055, 0.085, 0.105, 0.93 * callout_alpha)
		var border := Color(callout_color, 0.95 * callout_alpha)
		draw_rect(bubble.grow(1.5), Color(0.02, 0.03, 0.04, 0.72 * callout_alpha))
		draw_rect(bubble, bg)
		draw_rect(bubble, border, false, 1.6)
		var tip := PackedVector2Array([
			Vector2(-5.0, lift_y + b_h), Vector2(5.0, lift_y + b_h), Vector2(0.0, lift_y + b_h + 7.0)
		])
		draw_colored_polygon(tip, bg)
		draw_polyline(PackedVector2Array([tip[0], tip[2], tip[1]]), border, 1.4, true)
		draw_string(b_font, Vector2(-b_size.x * 0.5, lift_y + 17.5), callout_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(UITheme.PAPER, callout_alpha))
