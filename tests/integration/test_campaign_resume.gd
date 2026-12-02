extends SceneTree

func _initialize() -> void:
	call_deferred("verify_campaign")

func verify_campaign() -> void:
	var game := root.get_node("GameManager")
	var save := root.get_node("SaveManager")
	var time := root.get_node("TimeManager")
	var bridge: Node = game.bridge
	save.campaign_path = "user://campaign/test-%d.json" % OS.get_process_id()

	var leaders := [6, 6, 7, 2]
	var years := [190, 198, 208, 225]
	var goals := [6, 6, 8, 8]
	for index in range(4):
		assert(game.start_new_game(index + 1, leaders[index], true))
		assert(bridge.get_year() == years[index] and bridge.get_player_king() == leaders[index])
		assert(game.owns_city(game.selected_city))
		assert(game.tutorial.training_target in bridge.get_city_neighbors(game.selected_city))
		assert(bridge.get_story_info().victory_goal == goals[index])

	assert(game.start_new_game(1, 6, true))
	var source: Dictionary = bridge.get_city_info(3)
	var destination: Dictionary = bridge.get_city_info(8)
	assert(bridge.transfer_supplies(3, 14, 1, 50) != 0)
	assert(bridge.transfer_supplies(3, 8, 1, 65535) != 0)
	assert(bridge.transfer_supplies(3, 8, 1, 50) == 0)
	assert(bridge.get_city_info(3).food == int(source.food) - 50)
	assert(bridge.get_city_info(8).food == int(destination.food) + 50)
	assert(8 not in bridge.get_city_neighbors(0) and 8 in bridge.get_supply_destinations(0))
	var rear_food := int(bridge.get_city_info(0).food)
	var transit_food := int(bridge.get_city_info(3).food)
	assert(bridge.transfer_supplies(0, 8, 1, 25) == 0)
	assert(bridge.get_city_info(0).food == rear_food - 25)
	assert(bridge.get_city_info(3).food == transit_food)
	assert(bridge.get_city_info(8).food == int(destination.food) + 75)
	var civic_before: Dictionary = bridge.get_city_info(8)
	assert(bridge.exec_order(4, 8, 5, 0) == 0)
	assert(bridge.exec_order(5, 8, 5, 0) == 0)
	assert(bridge.get_city_info(8).avoid_calamity > civic_before.avoid_calamity)
	assert(bridge.get_city_info(8).people_devotion > civic_before.people_devotion)
	game.set_policy(8, 2)
	assert(game.save_campaign(true))
	var trade_before: int = bridge.get_city_info(8).commerce
	var owners_before: PackedInt32Array = game.city_owners()
	time.advance_month()
	assert(bridge.get_city_info(8).commerce > trade_before and bridge.get_month() == 2)
	var after: Dictionary = bridge.get_city_info(8)
	var moves: Array = game.latest_rival_moves()
	assert(moves.size() == 1)
	var move: Dictionary = moves[0]
	assert(owners_before[move.city] == move.previous and bridge.get_city_info(move.city).belong == move.owner)
	assert(move.owner != game.player_faction)

	assert(game.start_new_game(4, 2, false))
	assert(game.rival_history.is_empty())
	assert(game.resume_campaign() == "world")
	assert(game.latest_rival_moves() == moves)
	assert(bridge.get_month() == 2 and bridge.get_city_info(8).commerce == after.commerce)
	assert(game.policy_for(8) == 2 and game.tutorial.enabled)
	assert(14 in bridge.get_city_neighbors(8))
	assert(bridge.get_story_info().chapter == 1)

	var local: Array = bridge.get_city_commanders(8)
	var supporter := int(local[1])
	var supply: int = bridge.battle_supply(5) + bridge.battle_supply(supporter)
	var food: int = bridge.get_city_info(8).food
	assert(bridge.start_battle_roster(8, 14, [5, supporter]))
	assert(bridge.get_city_info(8).food == food - supply)
	assert(bridge.battle_move(0, 1, 0))
	assert(game.save_campaign())
	assert(game.start_new_game(2, 6, false))
	assert(game.resume_campaign() == "battle")
	assert(bridge.get_battle_unit(0).grid_pos == Vector2i(1, 0))
	assert(not bridge.battle_move(0, 2, 0))
	assert(bridge.get_city_info(8).food == food - supply)
	assert(bridge.battle_end_bout() == 0)
	assert(bridge.get_battle_info().bout_count == 2)
	assert(bridge.battle_retreat())
	assert(game.save_campaign())

	var corrupt := FileAccess.open(save.campaign_path, FileAccess.WRITE)
	corrupt.store_string("{invalid}")
	corrupt.close()
	assert(game.resume_campaign() == "battle")
	assert(bridge.get_battle_info().bout_count == 1)
	for ext in ["", ".bak"]:
		DirAccess.remove_absolute(save.campaign_path + ext)
	print("PASS: scenarios, civic orders, cargo, policy, rival expansion, world and battle checkpoints, backup recovery")
	quit()
