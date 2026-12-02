extends SceneTree

func _initialize() -> void:
	call_deferred("test_battle_flow")

func test_battle_flow() -> void:
	var game := root.get_node("GameManager")
	assert(game.bridge != null)
	assert(game.start_new_game())
	var bridge: Node = game.bridge
	var infantry: Dictionary = bridge.get_troop_profile(1)
	var cavalry: Dictionary = bridge.get_troop_profile(0)
	var archers: Dictionary = bridge.get_troop_profile(2)
	assert(infantry.defense_index > cavalry.defense_index and cavalry.defense_index > archers.defense_index)
	assert(cavalry.attack_index > infantry.attack_index and cavalry.move > infantry.move)
	assert(infantry.attack_range == 1 and archers.attack_range == 3)

	game.select_city(8)
	assert(game.selected_actor == 5)
	assert(not bridge.start_battle(8, 3, game.selected_actor))
	assert(not bridge.start_battle(8, 14, 0))
	assert(bridge.start_battle(8, 14, game.selected_actor))
	assert(bridge.get_battle_unit(0).name == "马腾")
	assert(bridge.get_battle_unit(0).arms == 100)
	assert(bridge.get_battle_unit(0).attack_range == 1)
	assert(bridge.get_battle_unit(0).attack > 0 and bridge.get_battle_unit(0).defense > 0)
	assert(bridge.get_battle_unit(2).name == "张鲁")
	assert(bridge.get_battle_unit(2).attack_range == 3 and bridge.get_battle_unit(2).weapon_name == "制式铁胎弓")
	assert(bridge.battle_path(0, 1, 1) == [Vector2i(1, 0), Vector2i(1, 1)])
	assert(bridge.battle_path(0, 0, 1).is_empty())
	assert(not bridge.battle_move(0, -1, 0))
	assert(not bridge.battle_can_target(0, 2, false))
	assert(not bridge.battle_cast_skill(0, 2, 1))
	assert(bridge.get_battle_unit(0).can_act)
	assert(bridge.battle_move(0, 1, 0))
	assert(bridge.get_battle_unit(0).grid_pos == Vector2i(1, 0))
	assert(bridge.battle_path(0, 2, 0).is_empty())
	assert(not bridge.battle_move(0, 2, 0))
	assert(bridge.get_battle_unit(0).can_act)

	var month: int = bridge.get_month()
	var gate: Dictionary = bridge.get_battle_gate()
	assert(gate.grid_pos == Vector2i(5, 2) and gate.hp == gate.max_hp)
	assert(bridge.get_battle_tile(5, 0) == 8 and bridge.get_battle_tile(5, 4) == 8)
	assert(bridge.get_battle_tile(5, 2) == 9)
	assert(not bridge.battle_can_hit_gate(0))
	assert(bridge.battle_hit_gate(0) == 0)
	assert(bridge.battle_defender_step() == 2)
	assert(bridge.get_battle_unit(2).grid_pos.x == 6)
	assert(not bridge.battle_move(1, 1, 1))
	assert(bridge.get_battle_info().bout_count == 1)
	assert(bridge.battle_end_bout() == 0)
	assert(bridge.get_battle_info().bout_count == 2)
	assert(bridge.battle_move(0, 4, 0))
	assert(not bridge.battle_can_target(0, 2, true))
	assert(not bridge.battle_cast_skill(0, 2, 1))
	assert(bridge.get_battle_unit(0).can_act)
	assert(bridge.battle_end_bout() == 0)
	for row in range(5):
		assert(bridge.battle_path(0, 5, row).is_empty())
	assert(bridge.battle_path(0, 6, 0).is_empty())
	assert(bridge.battle_move(0, 4, 2))
	assert(bridge.battle_can_hit_gate(0))
	var damage: int = bridge.battle_hit_gate(0)
	assert(damage > 0 and bridge.get_battle_gate().hp == int(gate.hp) - damage)
	assert(bridge.battle_hit_gate(0) == 0)
	for round_id in range(4):
		if bridge.get_battle_gate().hp == 0:
			break
		assert(bridge.battle_end_bout() == 0)
		assert(bridge.battle_hit_gate(0) > 0)
	assert(bridge.get_battle_gate().hp == 0)
	assert(bridge.get_battle_tile(5, 2) == 5)
	assert(bridge.get_battle_tile(5, 0) == 8 and bridge.get_battle_tile(5, 4) == 8)
	assert(bridge.battle_retreat())
	assert(not bridge.battle_retreat())
	assert(not bridge.get_battle_info().active)
	assert(bridge.get_city_info(14).belong == 19)
	bridge.end_turn()
	assert(bridge.get_month() == month + 1)

	assert(game.start_new_game())
	assert(not bridge.get_battle_info().active and bridge.get_month() == 1)
	assert(game.start_new_game(1, 6, true))
	assert(game.tutorial.enabled and game.selected_city == 8 and game.tutorial.training_target == 14)
	assert(game.start_new_game())
	assert(not game.tutorial.enabled and game.selected_city == 0)
	_verify_battlefields(game, bridge)
	print("PASS: battle rules, campaign resets, city battlefields and tactical checkpoint")
	quit()

func _verify_battlefields(game: Node, bridge: Node) -> void:
	assert(game.start_new_game(1, 1, false))
	assert(bridge.start_battle_roster(10, 9, [23]))
	assert(_count_tiles(bridge, 7) == 0 and _count_tiles(bridge, 2) == 0)
	assert(not bridge.battle_path(0, 3, 0).is_empty())
	assert(bridge.get_battle_gate().grid_pos == Vector2i(5, 2))
	assert(bridge.battle_retreat())

	assert(game.start_new_game(1, 1, false))
	assert(bridge.muster_squad(15, 0, 1, int(bridge.get_person_info(0).arms)) == 0)
	assert(bridge.start_battle_roster(15, 21, [0]))
	assert(_count_tiles(bridge, 7) == 8)
	# Infantry can reach the gate without crossing water via the central land route.
	assert(bridge.get_battle_unit(0).arms_type == 1)
	assert(bridge.battle_move(0, 2, 2))
	assert(bridge.battle_end_bout() == 0)
	assert(bridge.battle_path(0, 4, 2) == [Vector2i(3, 2), Vector2i(4, 2)])
	var checkpoint := ProjectSettings.globalize_path("user://siege-test-%d.bin" % OS.get_process_id())
	assert(bridge.save_campaign(checkpoint))
	assert(bridge.load_campaign(checkpoint))
	assert(_count_tiles(bridge, 7) == 8 and bridge.get_battle_tile(5, 2) == 9)
	assert(bridge.battle_move(0, 4, 2))
	assert(bridge.battle_hit_gate(0) > 0)
	assert(DirAccess.remove_absolute(checkpoint) == OK)

	assert(game.start_new_game(1, 4, false))
	assert(bridge.start_defense(15, 21, 1, [3]))
	assert(_count_tiles(bridge, 7) == 6 and bridge.get_battle_gate().grid_pos == Vector2i(2, 2))
	var full_gate: int = bridge.get_battle_gate().hp
	for _round in range(3):
		assert(bridge.battle_end_bout() == 0)
	assert(bridge.get_battle_gate().hp < full_gate)

func _count_tiles(bridge: Node, terrain: int) -> int:
	var count := 0
	for y in range(5):
		for x in range(7):
			count += int(bridge.get_battle_tile(x, y) == terrain)
	return count
