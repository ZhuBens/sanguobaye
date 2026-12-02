extends Window
class_name DetailWindow

const PREFERRED_SIZE := Vector2i(1160, 700)
const SCREEN_INSET := Vector2i(48, 36)
const SECTION_SIZE := 24
const TEXT_SIZE := 15
const LIST_WIDTH := 236

var content := VBoxContainer.new()
var close_button := Button.new()

func build_page(caption: String) -> void:
	title = caption
	transient = true
	exclusive = true
	unresizable = true
	borderless = true
	gui_snap_controls_to_pixels = true
	close_requested.connect(queue_free)
	window_input.connect(_handle_window_input)
	get_parent().get_viewport().size_changed.connect(_refit)

	var surface := PanelContainer.new()
	surface.add_theme_stylebox_override("panel", UITheme.command_surface(20))
	add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UITheme.reveal(surface, 0.50, 0.22)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	surface.add_child(layout)

	# Symmetrical Wasteland Mecha Header Banner
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", UITheme.banner_surface(10))
	layout.add_child(banner)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	banner.add_child(header)

	# Left balancing tag matching ReturnToGame width so the title is dead-center
	var left_balance := Control.new()
	left_balance.custom_minimum_size = Vector2(132, 1)
	left_balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(left_balance)

	var heading := Label.new()
	heading.theme_type_variation = &"DisplayLabel"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 27)
	heading.add_theme_color_override("font_color", UITheme.BRASS)
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.text = caption
	header.add_child(heading)

	close_button.name = "ReturnToGame"
	close_button.text = "返回游戏"
	close_button.theme_type_variation = &"PrimaryButton"
	close_button.custom_minimum_size = Vector2(132, 54)
	close_button.add_theme_font_size_override("font_size", 16)
	close_button.pressed.connect(queue_free)
	header.add_child(close_button)

	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(content)
	UITheme.polish_buttons(self)

static func section_list() -> ItemList:
	var list := ItemList.new()
	list.custom_minimum_size.x = LIST_WIDTH
	list.add_theme_font_size_override("font_size", 15)
	list.add_theme_constant_override("v_separation", 10)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.BORDER, 10, 3))
	var selection := UITheme.surface(Color("#1f2b3a"), UITheme.GOLD_RIM, 8, 2)
	selection.border_width_left = 4
	selection.border_width_top = 1
	selection.border_width_bottom = 1
	list.add_theme_stylebox_override("selected", selection)
	list.add_theme_stylebox_override("selected_focus", selection)
	var hovered := UITheme.surface(Color("#18212e"), UITheme.JADE.darkened(0.25), 8, 2)
	hovered.border_width_left = 2
	hovered.border_width_top = 1
	hovered.border_width_bottom = 1
	list.add_theme_stylebox_override("hovered", hovered)
	list.add_theme_color_override("font_color", UITheme.MUTED)
	list.add_theme_color_override("font_hovered_color", UITheme.PAPER)
	list.add_theme_color_override("font_selected_color", UITheme.BRASS)
	return list

func show_page() -> void:
	UITheme.attach_backdrop(self)
	UITheme.center_window(self, _page_size())

func _page_size() -> Vector2i:
	var available := Vector2i(get_parent().get_viewport().get_visible_rect().size)
	return PREFERRED_SIZE.min((available - SCREEN_INSET).max(Vector2i.ONE))

func _refit() -> void:
	if visible:
		UITheme.center_window(self, _page_size())

func _handle_window_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		set_input_as_handled()
		queue_free()
