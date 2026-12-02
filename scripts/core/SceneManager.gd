extends Node

const SCENES := {
	"boot": "res://scenes/boot/Boot.tscn",
	"loading": "res://scenes/boot/LoadingScene.tscn",
	"test": "res://scenes/boot/TestScene.tscn",
	"menu": "res://scenes/menu/MainMenu.tscn",
	"world": "res://scenes/strategic_map/WorldMap.tscn",
	"battle": "res://scenes/battle/BattleScene.tscn"
}

var next_scene_key: String = "menu"
var overlay: CanvasLayer
var veil: ColorRect
var banner_box: PanelContainer
var banner_title: Label
var banner_sub: Label
var fade: Tween

func fit_initial_window() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return
	var window := get_tree().root
	var arguments := OS.get_cmdline_args()
	if window.mode != Window.MODE_WINDOWED or "--resolution" in arguments or "--wid" in arguments:
		return
	var screen := DisplayServer.screen_get_usable_rect(window.current_screen)
	var chrome := window.get_size_with_decorations() - window.size
	var available := Vector2(screen.size - chrome - Vector2i(32, 32))
	if available.x <= 0 or available.y <= 0:
		return
	var frame := Vector2(window.size)
	var scale_factor := minf(1.0, minf(available.x / frame.x, available.y / frame.y))
	if scale_factor < 1.0:
		window.size = Vector2i(frame * scale_factor)
		window.move_to_center()

func goto_with_loading(target_key: String) -> void:
	next_scene_key = target_key
	goto_scene("loading")

func _ensure_overlay() -> void:
	if overlay != null:
		return
	overlay = CanvasLayer.new()
	overlay.layer = 90
	add_child(overlay)
	veil = ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color("#0b1212")
	overlay.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	banner_box = PanelContainer.new()
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.custom_minimum_size = Vector2(540, 0)
	banner_box.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, Color("#0c1414f2"), 20, 9))
	banner_box.hide()
	center.add_child(banner_box)

	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 6)
	banner_box.add_child(stack)

	banner_sub = Label.new()
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.add_theme_font_size_override("font_size", 14)
	banner_sub.add_theme_color_override("font_color", UITheme.JADE)
	stack.add_child(banner_sub)

	banner_title = Label.new()
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_title.add_theme_font_override("font", UITheme.TITLE_FONT)
	banner_title.add_theme_font_size_override("font_size", 34)
	banner_title.add_theme_color_override("font_color", UITheme.BRASS)
	stack.add_child(banner_title)

func goto_scene(key: String) -> void:
	if not SCENES.has(key) or get_tree().change_scene_to_file(SCENES[key]) != OK:
		return
	if key not in ["menu", "world", "battle"] or DisplayServer.get_name() == "headless":
		return
	if SettingsManager.reduced_motion:
		if fade != null:
			fade.kill()
		if veil != null:
			veil.hide()
		if banner_box != null:
			banner_box.hide()
		return
	_ensure_overlay()
	if fade != null:
		fade.kill()
	veil.show()
	veil.modulate.a = 0.92
	if key == "battle":
		GameAudio.play_sfx(&"war_horn", -5.0)
		var info: Dictionary = GameManager.bridge.get_battle_info() if GameManager.bridge != null else {}
		var atk_name := str(GameManager.bridge.get_city_info(int(info.get("attacker_city", 0))).get("name", "")) if not info.is_empty() else ""
		var def_name := str(GameManager.bridge.get_city_info(int(info.get("defender_city", 0))).get("name", "")) if not info.is_empty() else ""
		banner_sub.text = "守城血战" if bool(info.get("player_defends", false)) else ("战场演练" if GameManager.training_battle else "擂鼓进军 · 战端既启")
		banner_title.text = ("%s  ⚔  %s" % [atk_name, def_name]) if not atk_name.is_empty() and not def_name.is_empty() else "两军列阵"
		banner_box.show()
		banner_box.modulate.a = 1.0
		fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fade.tween_interval(0.32)
		fade.tween_property(veil, "modulate:a", 0.0, 0.40).set_trans(Tween.TRANS_SINE)
		fade.parallel().tween_property(banner_box, "modulate:a", 0.0, 0.36).set_delay(0.12)
		fade.tween_callback(func():
			veil.hide()
			banner_box.hide()
		)
	else:
		banner_box.hide()
		fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fade.tween_property(veil, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)
		fade.tween_callback(veil.hide)
