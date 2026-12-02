extends SceneTree

const WORLD := "res://scenes/strategic_map/WorldMap.tscn"

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	var army := root.get_node("ArmyManager")
	var saves := root.get_node("SaveManager")
	var bridge: Node = game.bridge
	saves.campaign_path = "user://campaign/operations-test-%d.json" % OS.get_process_id()
	assert(game.start_new_game(1, 16, false))
	assert(game.operations.opening.type == "connect")
	assert(bridge.exec_order(24, 24, 98, 300) == 0)
	assert(bridge.muster_squad(24, 98, 1, 350) == 0)
	assert(army.dispatch_army(98, 24, 19, [98]))
	await _wait_scene("BattleScene.tscn")
	assert(game.save_campaign(true))
	assert(game.resume_campaign() == "battle")
	assert(army.active_dispatch.previous_owner == 0)
	var battle := current_scene
	var result := 0
	for _round in range(30):
		var position: Vector2i = bridge.get_battle_unit(0).grid_pos
		var best := position
		var gate_front := Vector2i(4, 2)
		var foe := -1
		var info: Dictionary = bridge.get_battle_info()
		for slot in range(info.attacker_count, info.unit_count):
			if int(bridge.get_battle_unit(slot).arms) > 0:
				foe = slot
				break
		if foe >= 0 and int(bridge.get_battle_gate().hp) == 0:
			gate_front = bridge.get_battle_unit(foe).grid_pos
		for x in range(7):
			for y in range(5):
				var tile := Vector2i(x, y)
				if tile.distance_squared_to(gate_front) < best.distance_squared_to(gate_front) \
						and not bridge.battle_path(0, x, y).is_empty():
					best = tile
		if best != position:
			assert(bridge.battle_move(0, best.x, best.y))
		if bridge.battle_can_hit_gate(0):
			bridge.battle_hit_gate(0)
		elif foe >= 0:
			if bridge.battle_can_target(0, foe, false):
				bridge.battle_attack(0, foe)
			else:
				bridge.battle_cast_skill(0, foe, 1)
		result = bridge.battle_end_bout()
		if result != 0:
			break
	assert(result == 1)
	battle._return_to_world(result, "攻城胜利")
	await _wait_scene("WorldMap.tscn")
	await process_frame
	assert(army.campaign_report.occupied and game.operations.opening.city == 19)
	assert(game.operations.metrics.sieges == 1)
	assert(game.operations.occupations.has("19"))
	var world := current_scene
	var hud := world.get_node("WorldHUD")
	assert(hud.get_node("%Ownership").text.contains("新占城"))
	var report := hud.get_node("Interface").get_child(-1) as AcceptDialog
	assert(report.dialog_text.contains("民忠") and report.dialog_text.contains("驻军") and report.dialog_text.contains("存粮"))
	for button: Button in report.find_children("*", "Button", true, false):
		if button.text == "调拨粮草":
			button.pressed.emit()
			break
	await process_frame
	var transfer := hud.get_node("Interface").get_child(-1) as Window
	assert(transfer.title == "物资调拨" and transfer.destination.get_selected_id() == 19 and transfer.cargo.selected == 1)
	assert(not transfer.send.disabled)
	transfer.send.pressed.emit()
	assert(game.operations.opening.done)
	assert(game.operations.metrics.orders == 1)
	assert(world.city_buttons[19].arrival > 0 or world.city_buttons[19].arrival_motion.is_running())
	assert(world.roads.get_child_count() > world.road_lines.size() + 1)
	transfer.close_requested.emit()
	await process_frame
	hud.get_node("%CampaignObjectives").pressed.emit()
	var objectives := hud.get_node("Interface").get_child(-1) as Window
	for button: Button in objectives.find_children("*", "Button", true, false):
		if button.text.contains("查看治理地图"):
			button.pressed.emit()
			break
	assert(world.city_buttons[19].badge in ["治", "安"])
	assert(hud.get_node("%PublicOrder").text.contains("差") or hud.get_node("%PublicOrder").text.contains("已达安定"))
	hud._set_map_lens(2)
	assert(world.city_buttons[14].badge == "重")
	hud._set_map_lens(0)
	assert(world.city_buttons[14].badge.is_empty())
	assert(game.resume_campaign() == "world")
	assert(game.operations.occupations.has("19") and game.operations.opening.done)
	assert(game.operations.metrics.orders == 1)
	assert(game.operations.metrics.sieges == 1)

	assert(game.start_new_game(4, 1, false))
	assert(game.operations.opening.type == "defend" and game.operations.opening.posts.size() == 2)
	for id: String in game.operations.opening.posts:
		var city := int(id)
		var officer: int = game.actor_for_city(city)
		var person: Dictionary = bridge.get_person_info(officer)
		assert(bridge.exec_order(24, city, officer, 300) == 0)
		assert(bridge.muster_squad(city, officer, 1, int(person.arms) + 80) == 0)
		game.commit_strategy_action(false, "muster")
	assert(game.operations.opening.done and game.operations.metrics.repeated == 1)

	assert(game.start_new_game(1, 6, false))
	assert(game.operations.opening.type == "supply")
	for id: int in bridge.get_city_commanders(8):
		if id != 5:
			assert(bridge.march_squad(8, 3, id) == 0)
	game.operations.record_capture(game, 8, 19)
	root.get_node("TimeManager").advance_month()
	assert(game.pending_invasion.get("counterattack", false))
	assert(game.pending_invasion.target == 8 and game.pending_invasion.source == 14)
	assert(not game.invasion_due())
	assert(game.save_campaign(true))
	assert(game.resume_campaign() == "world" and game.pending_invasion.get("counterattack", false))
	game.autosave_enabled = false
	assert(bridge.exec_order(24, 8, 5, 900) == 0)
	assert(bridge.muster_squad(8, 5, 1, 900) == 0)
	game.commit_strategy_action(false, "muster")
	assert(game.pending_invasion.is_empty(), "Reinforcements should deter the raid before arrival")
	assert(game.resume_campaign() == "world" and game.pending_invasion.get("counterattack", false))
	root.get_node("TimeManager").advance_month()
	assert(game.invasion_due())
	game.pending_invasion.clear()
	for _turn in range(3):
		root.get_node("TimeManager").advance_month()
		game.pending_invasion.clear()
	assert(not game.operations.occupations.has("8"))

	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(saves.campaign_path + suffix)
	print("PASS: native conquest, occupation report, food delivery, opening assignments, map lenses and restored counterattack")
	quit()

func _wait_scene(filename: String) -> void:
	for _frame in range(120):
		await process_frame
		if current_scene != null and current_scene.scene_file_path.ends_with(filename):
			return
	assert(false, "Missing scene: " + filename)
