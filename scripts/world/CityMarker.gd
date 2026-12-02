extends Button
class_name CityMarker

const MARKER_SIZE := Vector2(76, 76)
const ANCHOR := Vector2(38, 50)
const FOOTPRINTS := [Vector2(44, 36), Vector2(59, 48), Vector2(75, 56)]

var profile: Vector2i
var artwork: AtlasTexture
var faction_color := UITheme.MUTED
var selected := false
var destination := false
var recently_captured := false
var threatened := false
var pulse := 0.0
var pulse_motion: Tween
var badge := ""
var badge_color := UITheme.JADE
var arrival := 0.0
var arrival_motion: Tween
var anim_time := 0.0
var hover_lift := 0.0

func configure(city_name: String, point: Vector2) -> void:
	text = city_name
	profile = CityAtlas.profile_for(city_name)
	artwork = CityAtlas.art_for(profile)
	position = point - ANCHOR
	size = MARKER_SIZE
	tooltip_text = "%s  ·  %s" % [city_name, CityAtlas.description(profile)]
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	mouse_entered.connect(func():
		GameAudio.play_ui(&"ui_hover", -10.0)
		queue_redraw()
	)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	pressed.connect(func(): GameAudio.play_ui(&"ui_click", -7.0))
	set_process(true)

func _process(delta: float) -> void:
	var target_lift := 3.5 if (is_hovered() or has_focus() or selected) else 0.0
	var need_redraw := false
	if absf(hover_lift - target_lift) > 0.05:
		hover_lift = lerpf(hover_lift, target_lift, clampf(delta * 14.0, 0.0, 1.0))
		need_redraw = true
	if not SettingsManager.reduced_motion and (selected or destination or threatened):
		anim_time += delta
		need_redraw = true
	if need_redraw:
		queue_redraw()

func set_map_state(owner_color: Color, is_selected: bool, is_destination: bool,
		is_recent := false, is_threatened := false) -> void:
	if not SettingsManager.reduced_motion and ((is_selected and not selected) or (is_destination and not destination)):
		if pulse_motion != null:
			pulse_motion.kill()
		pulse_motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pulse_motion.tween_method(func(progress: float):
			pulse = progress
			queue_redraw()
		, 1.0, 0.0, 0.42)
	faction_color = owner_color
	selected = is_selected
	destination = is_destination
	recently_captured = is_recent
	threatened = is_threatened
	z_index = 2 if selected or destination else (1 if threatened else 0)
	queue_redraw()

func set_objective_marker(text_value: String, color: Color) -> void:
	badge = text_value
	badge_color = color
	queue_redraw()

func flash_change() -> void:
	if SettingsManager.reduced_motion:
		return
	if arrival_motion != null:
		arrival_motion.kill()
	arrival_motion = create_tween()
	arrival_motion.tween_method(func(weight: float):
		arrival = weight
		queue_redraw()
	, 1.0, 0.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _draw() -> void:
	if artwork == null:
		return
	var highlighted := selected or destination
	var pointed := is_hovered() or has_focus()
	var accent := UITheme.BRASS if highlighted else faction_color
	var footprint: Vector2 = FOOTPRINTS[profile.y]
	var ratio := minf(footprint.x / artwork.get_width(), footprint.y / artwork.get_height())
	var art_size := artwork.get_size() * ratio
	_draw_base(accent, art_size.x, highlighted or pointed)
	var art_position := ANCHOR - Vector2(art_size.x * 0.5, art_size.y - 1.0 + hover_lift)
	var art_tint := Color(1.12, 1.08, 1.02) if pointed else Color.WHITE
	draw_texture_rect(artwork, Rect2(art_position, art_size), false, art_tint)
	_draw_name(accent, highlighted, pointed)
	if arrival > 0:
		draw_arc(ANCHOR, 22.0 + (1.0 - arrival) * 24.0, 0, TAU, 28, Color(UITheme.JADE, arrival), 2.8, true)
	if not badge.is_empty():
		var seal := Rect2(ANCHOR + Vector2(-33, -37 - hover_lift * 0.5), Vector2(19, 20))
		draw_rect(seal.grow(1.5), UITheme.INK)
		draw_rect(seal, badge_color)
		draw_rect(seal, UITheme.BRASS.lightened(0.2), false, 1.0)
		draw_string(get_theme_font("font"), seal.position + Vector2(3, 15), badge,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.INK)
	if recently_captured or threatened:
		var flag := ANCHOR + Vector2(26, -19 - hover_lift * 0.5)
		if threatened and not SettingsManager.reduced_motion:
			var warn_r := 6.0 + fmod(anim_time * 1.4, 1.0) * 14.0
			var warn_a := 1.0 - fmod(anim_time * 1.4, 1.0)
			draw_arc(flag, warn_r, 0, TAU, 20, Color(UITheme.RUST, warn_a * 0.85), 2.0, true)
		draw_circle(flag, 5.5, UITheme.INK)
		draw_circle(flag, 3.8, UITheme.RUST if threatened else UITheme.BRASS)

func _draw_base(accent: Color, width: float, emphasized: bool) -> void:
	var outline := PackedVector2Array()
	var radius := maxf(23.0, width * 0.49)
	for step in range(29):
		var angle := TAU * step / 28.0
		outline.append(ANCHOR + Vector2(cos(angle) * radius, sin(angle) * 8.0))
	draw_colored_polygon(outline, Color(0.02, 0.045, 0.05, 0.90))
	draw_polyline(outline, accent, 2.8 if emphasized else 2.2, true)
	# Rotating compass tick marks around selected/destination city
	if (selected or destination) and not SettingsManager.reduced_motion:
		var rot := anim_time * 1.2
		for k in range(4):
			var a := rot + k * PI * 0.5
			var p0 := ANCHOR + Vector2(cos(a) * (radius + 2.5), sin(a) * 9.5)
			var p1 := ANCHOR + Vector2(cos(a) * (radius + 8.5), sin(a) * 12.0)
			draw_line(p0, p1, UITheme.BRASS, 2.0, true)
	if emphasized and pulse > 0.0:
		var wave := PackedVector2Array()
		for pt in outline:
			wave.append(ANCHOR + (pt - ANCHOR) * (1.0 + 0.50 * (1.0 - pulse)))
		draw_polyline(wave, Color(accent, pulse * 0.8), 2.2, true)

func _draw_name(accent: Color, highlighted: bool, pointed: bool) -> void:
	var font := get_theme_font("font")
	var font_size := 14 if profile.y == CityAtlas.Tier.CORE else 13
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var width := maxf(48.0, text_width + 20.0)
	var left := ANCHOR.x - width / 2.0
	var plate := Rect2(Vector2(left, 55), Vector2(width, 20))
	var fill := UITheme.BRASS if highlighted else Color("#101c1be8").lerp(faction_color, 0.18)
	draw_rect(plate.grow(1.5), Color("#080d0d"))
	draw_rect(plate, fill)
	draw_rect(plate, UITheme.BRASS if pointed else accent.darkened(0.08), false, 1.2)
	for rank_mark in range(profile.y + 1):
		var bar_height := 3.5 + 2.0 * rank_mark
		draw_rect(Rect2(left + 4.5 + rank_mark * 2.6, 70.0 - bar_height, 1.6, bar_height),
			UITheme.INK if highlighted else UITheme.BRASS)
	var baseline := Vector2(left + 15.0 + (width - 19.0 - text_width) * 0.5, 69.5)
	var text_color := UITheme.INK if highlighted else UITheme.PAPER
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)
