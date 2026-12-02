extends SceneTree

const MENU := "res://scenes/menu/MainMenu.tscn"

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	var saves := root.get_node("SaveManager")
	var bridge: Node = game.bridge
	saves.campaign_path = "user://campaign/menu-test-%d.json" % OS.get_process_id()

	assert(change_scene_to_file(MENU) == OK)
	await _wait_for_scene("MainMenu.tscn")
	var menu := current_scene
	assert(not menu.get_node("%ResumeCard").visible)
	assert(menu.period_buttons.size() == 4)
	for index in range(4):
		menu.period_buttons[index].pressed.emit()
		assert(menu.get_node("%Period").get_selected_id() == index + 1)
		assert(menu.get_node("%Faction").get_item_count() > 0)
		menu.get_node("%Back").pressed.emit()

	assert(game.start_new_game(1, 6, false))
	assert(bridge.start_battle(8, 14, 5))
	assert(bridge.battle_move(0, 1, 0))
	game.ruler_level = 2
	assert(game.save_campaign(true))
	assert(game.save_campaign(true))
	var active := FileAccess.get_file_as_bytes(saves.campaign_path)
	var backup := FileAccess.get_file_as_bytes(saves.campaign_path + ".bak")
	assert(not active.is_empty() and not backup.is_empty())
	menu._show_home()
	assert(menu.get_node("%ResumeCard").visible)
	assert(menu.get_node("%Continue").text.contains("返回战场"))
	assert(menu.get_node("%SavePortrait").texture != null)
	assert(menu.get_node("%SaveSummary").text.contains("君主 2 级"))

	for trooper in [0, 1]:
		menu.get_node("%Practice").pressed.emit()
		var dialog := menu.get_child(menu.get_child_count() - 1) as ConfirmationDialog
		assert(dialog != null and dialog.title == "战场演练")
		if trooper == 0:
			dialog.confirmed.emit()
		else:
			dialog.custom_action.emit(&"infantry")
		await _wait_for_scene("BattleScene.tscn")
		var battle := current_scene
		assert(game.training_battle)
		assert(bridge.get_battle_unit(0).arms_type == trooper)
		assert(bridge.get_battle_unit(1).arms_type == 2)
		assert(not bridge.battle_path(0, 4, 2).is_empty())
		assert(not battle.save_checkpoint(true))
		assert(not game.save_campaign(true))
		if trooper == 0:
			battle.battle_hud.get_node("%SaveReturn").pressed.emit()
		else:
			battle.retreat()
		await _wait_for_scene("MainMenu.tscn")
		menu = current_scene
		assert(not game.training_battle)
		assert(FileAccess.get_file_as_bytes(saves.campaign_path) == active)
		assert(FileAccess.get_file_as_bytes(saves.campaign_path + ".bak") == backup)

	menu.get_node("%Continue").pressed.emit()
	await _wait_for_scene("BattleScene.tscn")
	assert(current_scene.scene_file_path.ends_with("BattleScene.tscn"))
	assert(bridge.get_battle_unit(0).grid_pos == Vector2i(1, 0))
	assert(game.ruler_level == 2)
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(saves.campaign_path + suffix)
	print("PASS: four campaign entries, battle resume card, two practice rosters and isolated resume save")
	quit()

func _wait_for_scene(filename: String) -> void:
	for _frame in range(120):
		await process_frame
		if current_scene != null and current_scene.scene_file_path.ends_with(filename):
			return
	assert(false, "Scene did not open: " + filename)
