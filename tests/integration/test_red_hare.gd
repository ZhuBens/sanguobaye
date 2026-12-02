extends SceneTree

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	var bridge: Node = game.bridge
	var checkpoint := ProjectSettings.globalize_path("user://red-hare-test-%d.bin" % OS.get_process_id())
	assert(game.start_new_game(1, 1, false))
	var lu_bu: Dictionary = bridge.get_person_info(20)
	assert(lu_bu.has_red_hare and lu_bu.station == 15 and lu_bu.strategic_hops == 3)
	var route: Dictionary = bridge.get_red_hare_route(15, 26, 20)
	assert(route.path == [15, 10, 20, 26] and route.extra_food == 50 and not route.used)
	assert(bridge.get_red_hare_route(15, 26, 0).is_empty())
	assert(bridge.get_red_hare_route(10, 26, 20).is_empty())
	assert(bridge.get_red_hare_route(15, 14, 20).is_empty())
	assert(not bridge.start_battle_roster(15, 26, [20, 0]))
	assert(not bridge.start_battle_roster(15, 26, [0]))

	game.select_city(15)
	assert(change_scene_to_file("res://scenes/strategic_map/WorldMap.tscn") == OK)
	await process_frame
	await process_frame
	var hud := current_scene.get_node("WorldHUD")
	hud.get_node("%Attack").pressed.emit()
	assert(hud.pick_map_target(26) and hud.destination.get_item_text(hud.destination.selected).contains("赤兔奔袭"))
	hud.get_node("%Confirm").pressed.emit()
	var desk: Window = hud.get_node("Interface").get_child(-1)
	assert(desk.lead.get_selected_id() == 20 and desk.support.disabled and not desk.dispatch.disabled)
	assert(desk.goal.text.contains("洛阳 → 长安 → 宛城 → 襄阳") and desk.goal.text.contains("额外耗粮 50"))
	desk.hide()
	desk.queue_free()

	var food: int = bridge.get_city_info(15).food
	var cost: int = bridge.battle_supply(20) + route.extra_food
	assert(bridge.start_battle(15, 26, 20))
	assert(bridge.get_battle_info().attacker_count == 1 and bridge.get_battle_info().defender_city == 26)
	assert(bridge.get_battle_unit(0).has_red_hare and bridge.get_city_info(15).food == food - cost)
	assert(bridge.save_campaign(checkpoint) and bridge.load_campaign(checkpoint))
	assert(bridge.get_battle_info().active and bridge.get_battle_info().defender_city == 26)
	assert(bridge.battle_retreat() and bridge.get_person_info(20).station == 15)
	assert(bridge.get_red_hare_route(15, 9, 20).used and not bridge.start_battle_roster(15, 9, [20]))
	assert(bridge.get_red_hare().holder == 20)
	bridge.end_turn()
	assert(not bridge.get_red_hare_route(15, 9, 20).used)

	assert(game.start_new_game(2, 9, false))
	assert(bridge.get_person_info(8).has_red_hare and bridge.get_person_info(8).station == 12)
	for _month in range(24):
		bridge.end_turn()
	assert(bridge.get_year() == 200 and bridge.get_person_info(8).has_red_hare)
	assert(bridge.get_red_hare().history.size() == 1 and not bridge.get_person_info(31).has_red_hare)
	assert(bridge.start_defense(16, 12, 2, [8]) and bridge.battle_retreat())
	var custody: Dictionary = bridge.get_red_hare()
	assert(custody.stage == 2 and custody.holder == -1 and custody.custodian == 2 and custody.city == 12)
	assert(custody.history.size() == 2 and custody.history[1].year == 200)
	assert(bridge.save_campaign(checkpoint) and bridge.load_campaign(checkpoint))
	assert(bridge.get_red_hare() == custody)
	assert(not bridge.get_person_info(31).has_red_hare)

	assert(game.start_new_game(3, 6, false))
	assert(bridge.get_person_info(79).has_red_hare and bridge.get_person_info(79).station == 27)
	assert(bridge.get_red_hare().history[2].city == 16)
	for _month in range(144):
		bridge.end_turn()
	assert(bridge.get_year() == 220 and not bridge.get_person_info(79).has_red_hare)
	assert(bridge.get_red_hare().stage == 4 and bridge.get_red_hare().history.size() == 4)
	assert(DirAccess.remove_absolute(checkpoint) == OK)
	print("PASS: Red Hare event ownership, custody, history, route, supply and monthly use")
	quit()
