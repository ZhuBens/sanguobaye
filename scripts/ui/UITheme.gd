extends Node
class_name UITheme

## 粗犷废土机甲涂鸦风 · Wasteland Mecha Graffiti 统一视觉规范

const COL_BG_DARK      := Color(0.055, 0.068, 0.086, 1.0)
const COL_PANEL_BG     := Color(0.086, 0.106, 0.133, 1.0)
const COL_ACCENT_ORANGE:= Color(1.00, 0.58, 0.18, 1.0)
const COL_ACCENT_GREEN := Color(0.30, 0.94, 0.57, 1.0)
const COL_ACCENT_CYAN  := Color(0.27, 0.84, 1.00, 1.0)
const COL_DANGER_RED   := Color(1.00, 0.33, 0.29, 1.0)
const COL_TEXT_PRIMARY := Color(0.96, 0.94, 0.90, 1.0)
const COL_TEXT_MUTED   := Color(0.66, 0.71, 0.78, 1.0)

const FONT_SIZE_TITLE := 28
const FONT_SIZE_H1    := 20
const FONT_SIZE_BODY  := 16
const FONT_SIZE_SMALL := 13

const BODY_FONT := preload("res://assets/fonts/CampaignSans.ttf")
const TITLE_FONT := preload("res://assets/fonts/CampaignSerif.ttf")

# Core Wasteland Mecha Palette (100% opaque armor plates + high-contrast graffiti accents)
const INK := Color("#0a0d12")
const CARD := Color("#12171f")
const PANEL := Color("#151b24")
const CONTROL := Color("#1f2835")
const BORDER := Color("#3b485b")
const GOLD_RIM := Color("#ff942e") # Hazard Amber / Mecha Orange
const PAPER := Color("#f5f1e8")
const MUTED := Color("#9ca8b8")
const BRASS := Color("#ffaa44")    # Wasteland Spray Orange-Gold
const JADE := Color("#45d8ff")     # Cyber Reactor Cyan
const RUST := Color("#ff564a")     # Hazard Crimson
const EMBER := Color("#ff7b24")

static func person_attributes(person: Dictionary) -> String:
	return "武力 %d    统率 %d    智谋 %d    内政 %d" % [
		person.force, person.command, person.strategy, person.governance
	]

static func reveal(item: CanvasItem, opacity := 0.25, duration := 0.20) -> void:
	var previous: Tween = item.get_meta(&"reveal_motion", null) if item.has_meta(&"reveal_motion") else null
	if previous != null:
		previous.kill()
	if SettingsManager.reduced_motion:
		item.modulate.a = 1.0
		return
	item.modulate.a = opacity
	var motion := item.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	item.set_meta(&"reveal_motion", motion)
	motion.tween_property(item, "modulate:a", 1.0, duration)

static func polish_buttons(root: Node) -> void:
	if root == null:
		return
	for node in root.find_children("*", "BaseButton", true, false):
		var btn := node as BaseButton
		if btn == null or btn.has_meta(&"ui_polished"):
			continue
		btn.set_meta(&"ui_polished", true)
		var is_primary := btn.theme_type_variation == &"PrimaryButton"
		btn.mouse_entered.connect(func():
			if not btn.disabled:
				GameAudio.play_ui(&"ui_hover", -9.0)
		)
		btn.pressed.connect(func():
			GameAudio.play_ui(&"ui_confirm" if is_primary else &"ui_click", -4.0 if is_primary else -6.0)
		)

static func card_surface(accent := BORDER, fill := CARD, pad := 14, radius := 3) -> StyleBoxFlat:
	var box := surface(fill, accent, pad, radius)
	box.border_width_top = 3
	box.border_width_left = 2
	box.border_width_right = 2
	box.border_width_bottom = 2
	box.shadow_color = Color("#040608e0")
	box.shadow_size = 0
	box.shadow_offset = Vector2(3, 3)
	return box

static func banner_surface(pad := 14) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#0c1017")
	box.border_color = GOLD_RIM
	box.border_width_bottom = 3
	box.border_width_top = 2
	box.border_width_left = 4
	box.border_width_right = 2
	box.set_corner_radius_all(2)
	box.shadow_color = Color("#030508d8")
	box.shadow_size = 0
	box.shadow_offset = Vector2(3, 3)
	box.content_margin_left = pad + 4
	box.content_margin_right = pad + 4
	box.content_margin_top = pad
	box.content_margin_bottom = pad
	return box

static func badge_surface(accent: Color, pad_x := 10, pad_y := 4) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#0d121a").lerp(accent, 0.14)
	box.border_color = accent
	box.set_border_width_all(1)
	box.border_width_left = 4
	box.set_corner_radius_all(2)
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box

static func make_section_heading(parent: Control, text_value: String, accent := BRASS, font_size := 17) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var bar := ColorRect.new()
	bar.color = accent
	bar.custom_minimum_size = Vector2(4, font_size + 2)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var lbl := Label.new()
	lbl.text = text_value
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", accent)
	row.add_child(lbl)
	return row

static func make_stat_pills(parent: Control, person: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var specs := [
		["武力", int(person.get("force", 0)), RUST],
		["统率", int(person.get("command", 0)), BRASS],
		["智谋", int(person.get("strategy", 0)), JADE],
		["内政", int(person.get("governance", 0)), COL_ACCENT_GREEN],
	]
	for spec in specs:
		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.add_theme_stylebox_override("panel", badge_surface(spec[2], 10, 5))
		row.add_child(pill)
		var inner := HBoxContainer.new()
		inner.add_theme_constant_override("separation", 6)
		pill.add_child(inner)
		var cap := Label.new()
		cap.text = spec[0]
		cap.add_theme_font_size_override("font_size", 13)
		cap.add_theme_color_override("font_color", MUTED)
		cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner.add_child(cap)
		var val := Label.new()
		val.text = str(spec[1])
		val.add_theme_font_size_override("font_size", 18)
		val.add_theme_color_override("font_color", spec[2])
		inner.add_child(val)
	return row

static func set_value(label: Label, value: String, animate: bool) -> void:
	if label.text == value:
		return
	label.text = value
	if animate:
		reveal(label, 0.45, 0.32)

static func set_meter(bar: ProgressBar, value: float, limit: float, animate: bool) -> void:
	animate = animate and not SettingsManager.reduced_motion
	bar.max_value = maxf(limit, 1.0)
	var target := clampf(value, 0.0, bar.max_value)
	if animate and bar.has_meta(&"meter_target") and is_equal_approx(float(bar.get_meta(&"meter_target")), target):
		return
	bar.set_meta(&"meter_target", target)
	if bar.has_meta(&"meter_motion"):
		var previous: Tween = bar.get_meta(&"meter_motion")
		previous.kill()
	if not animate:
		bar.value = target
		return
	var motion := bar.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	bar.set_meta(&"meter_motion", motion)
	motion.tween_property(bar, "value", target, 0.34)

static func attach_backdrop(window: Window) -> void:
	if window == null or window.has_meta(&"modal_backdrop"):
		return
	var host := window.get_parent()
	if host == null:
		return
	var scrim := ColorRect.new()
	scrim.name = "ModalBackdrop"
	scrim.color = Color(0.02, 0.028, 0.04, 0.82)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(scrim)
	host.move_child(scrim, maxi(0, window.get_index()))
	window.set_meta(&"modal_backdrop", scrim)
	var cleanup := func():
		if is_instance_valid(scrim):
			scrim.queue_free()
	window.tree_exited.connect(cleanup)
	window.visibility_changed.connect(func():
		if is_instance_valid(scrim):
			scrim.visible = window.visible
	)

static func center_window(window: Window, target_size: Vector2i) -> void:
	var viewport := window.get_parent().get_viewport()
	if viewport == null:
		return
	var vis := Vector2i(viewport.get_visible_rect().size)
	var margin := Vector2i(48, 84 if not window.borderless else 44)
	var clamped := target_size.min((vis - margin).max(Vector2i.ONE))
	var title_shift := Vector2i(0, 18) if not window.borderless else Vector2i.ZERO
	var pos := ((vis - clamped) / 2 + title_shift).clamp(Vector2i(16, 40 if not window.borderless else 16), (vis - clamped).max(Vector2i.ZERO))
	window.gui_snap_controls_to_pixels = true
	window.popup(Rect2i(pos, clamped))

static func show_window(window: Window, preferred: Vector2i) -> void:
	attach_backdrop(window)
	var minimum := Vector2i(window.get_contents_minimum_size().ceil())
	center_window(window, preferred.max(minimum))

static func scroll_body(parent: Container) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	parent.add_child(scroll)
	return scroll

static func surface(fill: Color, edge: Color, padding := 0, radius := 3) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding
	box.content_margin_bottom = padding
	return box

static func command_surface(padding := 18) -> StyleBoxFlat:
	var box := surface(Color("#0f141c"), GOLD_RIM, padding, 3)
	box.border_width_top = 3
	box.border_width_bottom = 3
	box.shadow_color = Color("#030407f0")
	box.shadow_size = 0
	box.shadow_offset = Vector2(5, 5)
	return box

static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = BODY_FONT
	theme.default_font_size = 15
	var emphasis: Font = BODY_FONT
	theme.set_color("font_color", "Label", PAPER)
	theme.set_type_variation("DisplayLabel", "Label")
	theme.set_font("font", "DisplayLabel", TITLE_FONT)
	theme.set_color("font_shadow_color", "DisplayLabel", Color(0.0, 0.0, 0.0, 0.85))
	theme.set_constant("shadow_offset_x", "DisplayLabel", 2)
	theme.set_constant("shadow_offset_y", "DisplayLabel", 2)
	theme.set_type_variation("MutedLabel", "Label")
	theme.set_color("font_color", "MutedLabel", MUTED)

	var panel_box := surface(PANEL, BORDER, 16, 3)
	panel_box.shadow_color = Color("#030508c8")
	panel_box.shadow_size = 0
	panel_box.shadow_offset = Vector2(3, 3)
	theme.set_stylebox("panel", "PanelContainer", panel_box)

	var tip_box := surface(Color("#0a0e14"), GOLD_RIM, 11, 2)
	tip_box.shadow_color = Color("#000000d8")
	tip_box.shadow_size = 0
	tip_box.shadow_offset = Vector2(3, 3)
	theme.set_stylebox("panel", "TooltipPanel", tip_box)
	theme.set_color("font_color", "TooltipLabel", PAPER)
	theme.set_font_size("font_size", "TooltipLabel", 14)

	_style_buttons(theme, emphasis)
	_style_table(theme, emphasis)
	_style_fields(theme, emphasis)

	theme.set_stylebox("background", "ProgressBar", surface(INK, BORDER, 0, 2))
	theme.set_stylebox("fill", "ProgressBar", surface(JADE, JADE.lightened(0.25), 0, 2))
	for kind in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", kind, surface(INK, INK, 3, 2))
		theme.set_stylebox("grabber", kind, surface(Color("#3a485a"), Color("#52647c"), 3, 2))
		theme.set_stylebox("grabber_highlight", kind, surface(GOLD_RIM, GOLD_RIM, 3, 2))
		theme.set_stylebox("grabber_pressed", kind, surface(JADE, JADE, 3, 2))
	var divider := StyleBoxFlat.new()
	divider.bg_color = GOLD_RIM.darkened(0.32)
	divider.content_margin_top = 2
	theme.set_stylebox("separator", "HSeparator", divider)

	var window := surface(Color("#10151d"), GOLD_RIM, 0, 3)
	window.expand_margin_top = 38
	window.border_width_top = 3
	window.shadow_color = Color("#020306f0")
	window.shadow_size = 0
	window.shadow_offset = Vector2(6, 6)
	theme.set_stylebox("embedded_border", "Window", window)
	theme.set_stylebox("embedded_unfocused_border", "Window", window)
	theme.set_font("title_font", "Window", TITLE_FONT)
	theme.set_font_size("title_font_size", "Window", 18)
	theme.set_color("title_color", "Window", BRASS)
	theme.set_constant("title_height", "Window", 38)
	theme.set_icon("close", "Window", _close_texture(MUTED))
	theme.set_icon("close_pressed", "Window", _close_texture(GOLD_RIM))
	theme.set_stylebox("panel", "AcceptDialog", surface(Color("#10151d"), GOLD_RIM, 18, 3))
	return theme

static func _style_buttons(theme: Theme, emphasis: Font) -> void:
	theme.set_font("font", "Button", emphasis)
	theme.set_font_size("font_size", "Button", 15)
	theme.set_color("font_color", "Button", PAPER)
	theme.set_color("font_hover_color", "Button", Color("#ffffff"))
	theme.set_color("font_focus_color", "Button", PAPER)
	theme.set_color("font_pressed_color", "Button", JADE)
	theme.set_color("font_disabled_color", "Button", Color("#5e6a78"))

	var normal := _button_surface(CONTROL, BORDER, 7, 3)
	var hover := _button_surface(Color("#293647"), JADE, 7, 3)
	hover.shadow_color = Color("#040608d0")
	hover.shadow_size = 0
	hover.shadow_offset = Vector2(2, 2)
	var pressed := _button_surface(Color("#16202b"), GOLD_RIM, 7, 1)
	var disabled := _button_surface(Color("#151a22"), Color("#27303d"), 7, 1)
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)

	var focus := _button_surface(Color.TRANSPARENT, GOLD_RIM, 7, 2)
	focus.set_border_width_all(2)
	theme.set_stylebox("focus", "Button", focus)

	theme.set_type_variation("CompactButton", "Button")
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var compact := theme.get_stylebox(state, "Button").duplicate() as StyleBox
		compact.content_margin_top = 3
		compact.content_margin_bottom = 3
		compact.content_margin_left = 9
		compact.content_margin_right = 9
		theme.set_stylebox(state, "CompactButton", compact)

	theme.set_type_variation("PrimaryButton", "Button")
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		theme.set_color(state, "PrimaryButton", Color("#0b0d10"))
	var p_norm := _button_surface(Color("#ff942e"), Color("#ffd28a"), 8, 3)
	p_norm.shadow_color = Color("#050608d0")
	p_norm.shadow_size = 0
	p_norm.shadow_offset = Vector2(3, 3)
	var p_hov := _button_surface(Color("#ffad4d"), Color("#ffe6b3"), 8, 3)
	p_hov.shadow_color = Color("#050608e0")
	p_hov.shadow_size = 0
	p_hov.shadow_offset = Vector2(3, 3)
	var p_prs := _button_surface(Color("#d9741a"), Color("#ffaa44"), 8, 1)
	theme.set_stylebox("normal", "PrimaryButton", p_norm)
	theme.set_stylebox("hover", "PrimaryButton", p_hov)
	theme.set_stylebox("pressed", "PrimaryButton", p_prs)

	theme.set_type_variation("QuietButton", "Button")
	theme.set_stylebox("normal", "QuietButton", _button_surface(Color("#151c26"), BORDER, 7, 2))

	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		theme.set_stylebox(state, "CheckButton", _button_surface(Color("#131922"), BORDER, 8, 2))
	theme.set_stylebox("hover", "CheckButton", _button_surface(Color("#1d2736"), JADE, 8, 2))
	theme.set_color("font_color", "CheckButton", PAPER)
	theme.set_color("font_hover_color", "CheckButton", Color("#ffffff"))
	theme.set_color("font_pressed_color", "CheckButton", BRASS)

static func _button_surface(fill: Color, edge: Color, depth: int, bottom_bevel := 3) -> StyleBoxFlat:
	var box := surface(fill, edge, depth, 2)
	box.border_width_top = 2
	box.border_width_bottom = bottom_bevel
	box.content_margin_left = 13
	box.content_margin_right = 13
	return box

static func _style_table(theme: Theme, emphasis: Font) -> void:
	theme.set_color("font_color", "Tree", PAPER)
	theme.set_color("font_selected_color", "Tree", Color("#ffffff"))
	theme.set_color("title_button_color", "Tree", BRASS)
	theme.set_color("guide_color", "Tree", Color("#222c3a"))
	theme.set_constant("draw_guides", "Tree", 1)
	theme.set_constant("inner_item_margin_left", "Tree", 8)
	theme.set_constant("inner_item_margin_right", "Tree", 8)
	theme.set_constant("h_separation", "Tree", 1)
	theme.set_constant("v_separation", "Tree", 6)
	theme.set_font_size("font_size", "Tree", 15)
	theme.set_font_size("title_button_font_size", "Tree", 13)
	theme.set_font("title_button_font", "Tree", emphasis)
	theme.set_stylebox("panel", "Tree", surface(INK, BORDER, 6, 3))
	var header := surface(Color("#17202c"), GOLD_RIM, 7, 0)
	header.border_width_left = 0
	header.border_width_right = 0
	header.border_width_top = 0
	header.border_width_bottom = 2
	for state in ["title_button_normal", "title_button_hover", "title_button_pressed"]:
		theme.set_stylebox(state, "Tree", header)
	var selection := surface(Color("#25364a"), JADE, 0, 2)
	selection.border_width_top = 0
	selection.border_width_bottom = 0
	selection.border_width_left = 4
	theme.set_stylebox("selected", "Tree", selection)
	theme.set_stylebox("selected_focus", "Tree", selection)
	theme.set_stylebox("cursor", "Tree", StyleBoxEmpty.new())
	theme.set_stylebox("cursor_unfocused", "Tree", StyleBoxEmpty.new())

static func _style_fields(theme: Theme, emphasis: Font) -> void:
	theme.set_font("font", "OptionButton", emphasis)
	theme.set_font_size("font_size", "OptionButton", 15)
	theme.set_constant("arrow_margin", "OptionButton", 10)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		theme.set_stylebox(state, "OptionButton", theme.get_stylebox(state, "Button"))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_disabled_color"]:
		theme.set_color(state, "OptionButton", theme.get_color(state, "Button"))
	theme.set_color("font_color", "LineEdit", PAPER)
	theme.set_stylebox("normal", "LineEdit", surface(INK, BORDER, 7, 2))
	theme.set_stylebox("focus", "LineEdit", surface(Color("#101720"), JADE, 7, 2))
	theme.set_stylebox("panel", "PopupMenu", surface(Color("#121822"), GOLD_RIM, 5, 2))
	theme.set_stylebox("hover", "PopupMenu", _button_surface(Color("#26374b"), JADE, 4, 1))
	theme.set_color("font_color", "PopupMenu", PAPER)
	theme.set_color("font_hover_color", "PopupMenu", Color("#ffffff"))
	theme.set_constant("v_separation", "PopupMenu", 9)

	theme.set_font("font", "TabContainer", emphasis)
	theme.set_font_size("font_size", "TabContainer", 15)
	theme.set_color("font_selected_color", "TabContainer", BRASS)
	theme.set_color("font_unselected_color", "TabContainer", MUTED)
	theme.set_color("font_hovered_color", "TabContainer", PAPER)
	var tab_sel := _button_surface(Color("#1a2330"), GOLD_RIM, 8, 0)
	tab_sel.border_width_top = 3
	theme.set_stylebox("tab_selected", "TabContainer", tab_sel)
	theme.set_stylebox("tab_unselected", "TabContainer", _button_surface(Color("#0e131b"), BORDER, 8, 0))
	theme.set_stylebox("tab_hovered", "TabContainer", _button_surface(Color("#212d3d"), JADE, 8, 0))
	theme.set_stylebox("panel", "TabContainer", surface(Color("#121821"), BORDER, 14, 3))

	var rail := surface(Color("#090c11"), BORDER, 0, 2)
	rail.content_margin_top = 3
	rail.content_margin_bottom = 3
	theme.set_stylebox("slider", "HSlider", rail)
	var track := rail.duplicate() as StyleBoxFlat
	track.bg_color = GOLD_RIM
	track.border_color = GOLD_RIM
	theme.set_stylebox("grabber_area", "HSlider", track)
	theme.set_stylebox("grabber_area_highlight", "HSlider", track)
	theme.set_icon("grabber", "HSlider", _slider_knob(PAPER))
	theme.set_icon("grabber_highlight", "HSlider", _slider_knob(GOLD_RIM))
	theme.set_icon("grabber_disabled", "HSlider", _slider_knob(MUTED))

static func _slider_knob(color: Color) -> ImageTexture:
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(16):
			var distance := Vector2(x - 7.5, y - 7.5).length()
			image.set_pixel(x, y, Color(color, clampf(6.6 - distance, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)

static func _close_texture(color: Color) -> ImageTexture:
	var glyph := Image.create_empty(18, 18, false, Image.FORMAT_RGBA8)
	for y in range(3, 15):
		for x in range(3, 15):
			var distance := minf(absf(x - y), absf(x + y - 17.0)) / sqrt(2.0)
			var opacity := clampf(1.35 - distance, 0.0, 1.0)
			glyph.set_pixel(x, y, Color(color, opacity))
	return ImageTexture.create_from_image(glyph)
