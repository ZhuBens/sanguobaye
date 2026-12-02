extends SceneTree

func _initialize() -> void:
	call_deferred("verify")

func _touch(index: int, point: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * point
	event.pressed = pressed
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _drag(index: int, point: Vector2, delta: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = root.get_final_transform() * point
	event.relative = root.get_final_transform().basis_xform(delta)
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func verify() -> void:
	var game := root.get_node("GameManager")
	var saves := root.get_node("SaveManager")
	var router := root.get_node("InputManager")
	var blocked := ProjectSettings.globalize_path("user://baye-blocked-%d" % OS.get_process_id())
	var fixture := FileAccess.open(blocked, FileAccess.WRITE)
	assert(fixture != null)
	fixture.close()
	saves.campaign_path = blocked.path_join("current.json")
	assert(change_scene_to_file("res://scenes/menu/MainMenu.tscn") == OK)
	await process_frame
	await process_frame
	var menu := current_scene
	menu.period_buttons[0].pressed.emit()
	menu.get_node("%Launch").pressed.emit()
	assert(is_instance_valid(menu) and game.checkpoint_failed and not saves.campaign_exists())
	assert(menu.get_node("%SetupError").text.contains("写入失败"))
	assert(DirAccess.remove_absolute(blocked) == OK)
	router.set_touch_mode(true)
	menu.get_node("%Launch").pressed.emit()
	await process_frame
	await process_frame
	var world := current_scene
	assert(world.scene_file_path.ends_with("WorldMap.tscn") and saves.campaign_exists())

	var taps := []
	router.action_select_single.connect(func(point): taps.append(point))
	var zooms := []
	router.action_camera_zoom.connect(func(delta, _pivot): zooms.append(delta))
	var pans := []
	router.action_camera_pan.connect(func(delta): pans.append(delta))
	var start: Vector2 = world.city_buttons[9].get_global_rect().get_center()
	var initial_city: int = game.selected_city
	_touch(7, start, true)
	_drag(7, start + Vector2(44, 0), Vector2(44, 0))
	_touch(7, start, false)
	assert(pans.size() == 1 and taps.is_empty() and game.selected_city == initial_city)
	_touch(7, start, true)
	var second := start + Vector2(70, 40)
	_touch(2, second, true)
	_drag(2, second + Vector2(25, 0), Vector2(25, 0))
	_touch(7, start, false)
	_touch(2, second + Vector2(25, 0), false)
	assert(zooms.size() == 1 and taps.is_empty() and game.selected_city == initial_city)
	var city: Vector2 = world.city_buttons[9].get_global_rect().get_center()
	_touch(4, city, true)
	_touch(4, city, false, true)
	assert(taps.is_empty())
	_touch(4, city, true)
	_touch(4, city, false)
	assert(taps.size() == 1 and game.selected_city == 9)

	assert(game.start_new_game(1, 6, false))
	var bridge: Node = game.bridge
	var roster: Array = bridge.get_city_commanders(8)
	assert(roster.size() >= 2 and bridge.start_battle_roster(8, 14, roster.slice(0, 2)))
	assert(change_scene_to_file("res://scenes/battle/BattleScene.tscn") == OK)
	await process_frame
	await process_frame
	var battle := current_scene
	assert(battle.scene_file_path.ends_with("BattleScene.tscn") and battle.ready_units.size() == 2)
	var pause_button: Button = battle.battle_hud.get_node("%PauseBattle")
	var phase: Label = battle.battle_hud.get_node("%Phase")
	var turn_text := phase.text
	var pause_point := pause_button.get_global_rect().get_center()
	_touch(0, pause_point, true)
	_touch(0, pause_point, false)
	assert(paused and pause_button.text == "继续" and phase.text == "战斗已暂停")
	assert(battle.battle_hud.get_node("%PauseShade").visible and not battle.battle_hud.get_node("%PhaseNotice").visible)
	_touch(0, pause_point, true)
	_touch(0, pause_point, false)
	assert(not paused and pause_button.text == "暂停" and phase.text == turn_text)
	assert(not battle.battle_hud.get_node("%PauseShade").visible)
	var next_button: Button = battle.battle_hud.get_node("%NextReady")
	assert(next_button.visible)
	next_button.pressed.emit()
	assert(battle.selected_unit == 1)
	var bout: int = bridge.get_battle_info().bout_count
	battle.battle_hud.get_node("%EndBout").pressed.emit()
	var prompt: ConfirmationDialog = battle.battle_hud.end_bout_prompt
	assert(prompt.visible and not battle.busy and bridge.get_battle_info().bout_count == bout)
	prompt.get_cancel_button().pressed.emit()
	await process_frame
	assert(not prompt.visible and not battle.busy)
	battle.battle_hud.get_node("%EndBout").pressed.emit()
	prompt.get_ok_button().pressed.emit()
	while battle.busy:
		await process_frame
	assert(bridge.get_battle_info().bout_count == bout + 1)
	var board: Node = battle.battle_map
	var settings := root.get_node("SettingsManager")
	settings.touch_confirmation = true
	battle.select_unit(0)
	var original: Vector2i = bridge.get_battle_unit(0).grid_pos
	var goal: Vector2i = board.routes.keys()[0]
	for grid: Vector2i in board.routes:
		var point: Vector2 = board.get_global_transform_with_canvas() * board.iso_to_screen(grid.x, grid.y)
		if board.command_tile(point) == grid and board.find_unit(point) < 0:
			goal = grid
			break
	var target: Vector2 = board.get_global_transform_with_canvas() * board.iso_to_screen(goal.x, goal.y)
	battle._on_command_at(target)
	assert(board.touch_preview == goal and bridge.get_battle_unit(0).grid_pos == original)
	battle._on_command_at(target)
	while battle.busy:
		await process_frame
	assert(bridge.get_battle_unit(0).grid_pos == goal and board.touch_preview.x < 0)

	var settings_path := blocked.path_join("qa-settings.cfg")
	settings.set_setting("reduced_motion", true, false)
	settings.set_setting("touch_confirmation", false, false)
	settings.set_setting("target_fps", 45, false)
	assert(settings.save_settings(settings_path))
	settings.reduced_motion = false
	settings.touch_confirmation = true
	settings.target_fps = 60
	settings.load_settings(settings_path)
	assert(settings.reduced_motion and not settings.touch_confirmation and Engine.max_fps == 45)
	DirAccess.remove_absolute(settings_path)
	for entry in ["current.json", "current.json.bak"]:
		DirAccess.remove_absolute(blocked.path_join(entry))
	DirAccess.remove_absolute(blocked)
	print("PASS: checkpoint recovery, map gestures, touch pause/resume, next ready unit and end-bout confirmation")
	quit()
