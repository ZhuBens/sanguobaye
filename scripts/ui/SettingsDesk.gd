extends Window
class_name SettingsDesk

var note := Label.new()
var finish := Button.new()
var save_failed := false

static func open(host: Control) -> void:
	var desk := SettingsDesk.new()
	desk.theme = host.theme
	host.add_child(desk)
	UITheme.show_window(desk, Vector2i(660, 480))

func _ready() -> void:
	title = "游戏设置"
	transient = true
	exclusive = true
	unresizable = true
	close_requested.connect(_finish)
	window_input.connect(func(event: InputEvent):
		if event.is_action_pressed(&"ui_cancel"):
			set_input_as_handled()
			_finish()
	)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.command_surface(18))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UITheme.reveal(panel, 0.55, 0.22)
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 14)
	panel.add_child(shell)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(tabs)

	var audio := _page(tabs, "声音")
	var vol_card := _group_card(audio, "音量混音", UITheme.BRASS)
	_volume(vol_card, "总音量", "master_volume", SettingsManager.master_volume)
	_volume(vol_card, "背景音乐", "bgm_volume", SettingsManager.bgm_volume)
	_volume(vol_card, "战斗音效", "sfx_volume", SettingsManager.sfx_volume)
	var sample := Button.new()
	sample.text = "试听兵器交锋音效"
	sample.custom_minimum_size.y = 42
	sample.pressed.connect(func(): GameAudio.play_sfx(&"blade_clash", -1.5))
	vol_card.add_child(sample)

	var display := _page(tabs, "画面")
	var gfx_card := _group_card(display, "视觉与帧率", UITheme.JADE)
	_toggle(gfx_card, "减少界面动效和镜头震动", "reduced_motion", SettingsManager.reduced_motion)
	_label(gfx_card, "帧率上限")
	var fps := OptionButton.new()
	fps.custom_minimum_size.y = 42
	var rates := [30, 45, 60, 90, 120]
	if SettingsManager.target_fps not in rates:
		rates.append(SettingsManager.target_fps)
		rates.sort()
	for rate: int in rates:
		fps.add_item("%d FPS" % rate, rate)
	fps.select(fps.get_item_index(SettingsManager.target_fps))
	fps.item_selected.connect(func(index: int): SettingsManager.set_setting("target_fps", fps.get_item_id(index), false))
	gfx_card.add_child(fps)

	var controls := _page(tabs, "触控")
	var touch_card := _group_card(controls, "操作偏好", UITheme.BRASS)
	_toggle(touch_card, "触控指令二次确认", "touch_confirmation", SettingsManager.touch_confirmation)
	if OS.has_feature("android"):
		_toggle(touch_card, "战斗指令震动反馈", "mobile_haptics", SettingsManager.mobile_haptics)
	elif not OS.has_feature("mobile"):
		_toggle(touch_card, "在电脑上模拟触控操作", "force_touch_mode", SettingsManager.force_touch_mode)
	_label(touch_card, "单指拖动地图，双指缩放。战斗中开启二次确认后，第一次点选预览，第二次在同一位置执行。")

	note.add_theme_color_override("font_color", UITheme.RUST)
	note.add_theme_font_size_override("font_size", 14)
	shell.add_child(note)
	finish.text = "保存并完成"
	finish.custom_minimum_size.y = 44
	finish.theme_type_variation = &"PrimaryButton"
	finish.pressed.connect(_finish)
	shell.add_child(finish)
	UITheme.polish_buttons(self)

func _page(tabs: TabContainer, caption: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = caption
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	return body

func _group_card(parent: Control, heading: String, accent: Color) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_surface(accent, UITheme.INK, 14, 7))
	parent.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	card.add_child(stack)
	UITheme.make_section_heading(stack, heading, accent, 15)
	return stack

func _label(host: Control, text: String) -> void:
	var caption := Label.new()
	caption.text = text
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", UITheme.MUTED)
	host.add_child(caption)

func _toggle(host: Control, title_text: String, key: String, state: bool) -> void:
	var check := CheckButton.new()
	check.text = title_text
	check.button_pressed = state
	check.custom_minimum_size.y = 42
	check.toggled.connect(func(enabled: bool): SettingsManager.set_setting(key, enabled, false))
	host.add_child(check)

func _volume(host: Control, title_text: String, key: String, gain: float) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 40
	row.add_theme_constant_override("separation", 12)
	host.add_child(row)
	var caption := Label.new()
	caption.text = title_text
	caption.custom_minimum_size.x = 84
	caption.add_theme_font_size_override("font_size", 15)
	row.add_child(caption)
	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.step = 1
	slider.value = roundf(gain * 100.0)
	row.add_child(slider)
	var badge := PanelContainer.new()
	badge.custom_minimum_size.x = 60
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", UITheme.badge_surface(UITheme.BRASS, 6, 3))
	row.add_child(badge)
	var percentage := Label.new()
	percentage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	percentage.add_theme_font_size_override("font_size", 14)
	percentage.add_theme_color_override("font_color", UITheme.BRASS)
	percentage.text = "%d%%" % roundi(slider.value)
	badge.add_child(percentage)
	slider.value_changed.connect(func(value: float):
		percentage.text = "%d%%" % roundi(value)
		SettingsManager.set_setting(key, value / 100.0, false)
	)

func _finish() -> void:
	if save_failed or SettingsManager.save_settings():
		queue_free()
	else:
		save_failed = true
		finish.text = "仅本次使用"
		note.text = "设置已生效。写入失败，下次启动将恢复上次保存的设置。"
