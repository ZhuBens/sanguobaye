extends SceneTree

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1400, 820)
	root.gui_embed_subwindows = true
	var game := root.get_node("GameManager")
	assert(game.start_new_game(1, 1, false))
	assert(change_scene_to_file("res://scenes/strategic_map/WorldMap.tscn") == OK)
	await process_frame
	await process_frame
	var hud := current_scene.get_node("WorldHUD")
	var header_button := Rect2()
	for action in ["Help", "Equipment", "FactionRuler"]:
		hud.get_node("%" + action).pressed.emit()
		await process_frame
		await process_frame
		var page := hud.get_node("Interface").get_child(-1) as Window
		assert(page.visible and page.borderless and page.exclusive)
		var close: Button = page.find_child("ReturnToGame", true, false)
		var bounds := close.get_global_rect()
		assert(close.custom_minimum_size.y >= 54)
		assert(not close.get_parent() is ScrollContainer)
		if DisplayServer.get_name() != "headless":
			assert(Rect2(Vector2.ZERO, Vector2(page.size)).encloses(bounds),
				"%s: %s exceeds %s" % [action, bounds, page.size])
			if header_button.has_area():
				assert(bounds == header_button)
			header_button = bounds

		var scroll := page.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await process_frame
		assert(close.get_global_rect() == bounds)
		if action == "Help":
			var esc := InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			esc.pressed = true
			page.window_input.emit(esc)
		else:
			close.pressed.emit()
		await process_frame
		assert(not is_instance_valid(page))
	print("PASS: handbook, weapons and ruler share an in-bounds fixed close button and scroll independently")
	quit()
