extends SceneTree
func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	assert(game.start_new_game())
	var bridge: Node = game.bridge
	var city_id := 8
	var actor := 5
	var local: Array = bridge.get_city_commanders(city_id)
	var support := int(local[1])
	assert(bridge.exec_order(24, city_id, actor, 300) == 0)
	assert(bridge.buy_horses(city_id, 30) == 0)
	assert(bridge.transfer_supplies(3, city_id, 3, 10) == 0)
	var city: Dictionary = bridge.get_city_info(city_id)
	assert(city.horses == 70)
	assert(bridge.muster_squad(city_id, actor, 0, 171) == 6)
	assert(bridge.get_city_info(city_id) == city)
	assert(bridge.muster_squad(city_id, actor, 0, 150) == 0)
	assert(bridge.get_city_info(city_id).horses == 20)
	assert(bridge.muster_squad(city_id, support, 2, 125) == 0)
	var food := int(bridge.get_city_info(city_id).food)
	assert(not bridge.start_battle_roster(city_id, 14, [support]))
	assert(not bridge.start_battle_roster(city_id, 14, [actor, actor]))
	assert(not bridge.start_battle_roster(city_id, 14, [actor, 0]))
	assert(bridge.get_city_info(city_id).food == food)
	assert(bridge.start_battle_roster(city_id, 14, [actor, support]))
	assert(bridge.get_city_info(city_id).food == food - bridge.battle_supply(actor) - bridge.battle_supply(support))
	assert(bridge.get_battle_unit(0).opening_arms == 150)
	assert(bridge.get_battle_unit(1).opening_arms == 125)
	assert(bridge.get_battle_unit(1).attack_range == 3)

	for turn in range(10):
		var pos: Vector2i = bridge.get_battle_unit(0).grid_pos
		if pos != Vector2i(4, 2):
			var best := pos
			var distance := (pos - Vector2i(4, 2)).length_squared()
			for x in range(5):
				for y in range(5):
					var other := Vector2i(x, y)
					if (other - Vector2i(4, 2)).length_squared() < distance and not bridge.battle_path(0, x, y).is_empty():
						best = other
						distance = (other - Vector2i(4, 2)).length_squared()
			assert(best != pos)
			assert(bridge.battle_move(0, best.x, best.y))
		if bridge.battle_can_hit_gate(0):
			assert(bridge.battle_hit_gate(0) > 0)
		assert(bridge.battle_end_bout() == 0)
		if bridge.get_battle_gate().hp == 0:
			break
	assert(bridge.get_battle_gate().hp == 0)
	if not bridge.battle_path(0, 5, 2).is_empty():
		assert(bridge.battle_move(0, 5, 2))
		assert(bridge.battle_end_bout() == 0)
	else:
		assert(bridge.get_battle_unit(2).grid_pos == Vector2i(5, 2) 			or bridge.get_battle_unit(3).grid_pos == Vector2i(5, 2))
	var left := int(bridge.get_battle_unit(0).arms)
	assert(left < 150, "defenders should cause a real mounted loss")
	assert(bridge.battle_retreat())
	assert(bridge.get_person_info(actor).arms == left)
	assert(bridge.get_person_info(actor).station == city_id)
	var shortage := 150 - left
	city = bridge.get_city_info(city_id)
	if int(city.horses) < shortage:
		assert(bridge.muster_squad(city_id, actor, 0, 150) == 6)
		assert(bridge.buy_horses(city_id, shortage - int(city.horses)) == 0)
	var available := int(bridge.get_city_info(city_id).horses)
	var reserve := int(bridge.get_city_info(city_id).mothball_arms)
	assert(bridge.muster_squad(city_id, actor, 0, 150) == 0)
	assert(bridge.get_city_info(city_id).horses == available - shortage)
	assert(bridge.get_city_info(city_id).mothball_arms == reserve - shortage)
	assert(bridge.muster_squad(city_id, actor, 1, 150) == 0)
	assert(bridge.get_city_info(city_id).horses == available - shortage + 150)
	var path := ProjectSettings.globalize_path("user://military-test-%d.bin" % OS.get_process_id())
	assert(bridge.march_squad(city_id, 3, support) == 0)
	assert(bridge.save_campaign(path))
	assert(game.start_new_game())
	assert(bridge.load_campaign(path))
	assert(bridge.get_person_info(actor).arms_type == 1 and bridge.get_person_info(actor).arms == 150)
	assert(bridge.get_person_info(support).station == 3)
	assert(bridge.get_city_info(city_id).horses == available - shortage + 150)
	DirAccess.remove_absolute(path)
	print("PASS: real mount losses, local rosters, opening strength, summed provisions, resupply, type conversion, relocation and versioned save")
	quit()
