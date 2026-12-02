extends SceneTree

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	var bridge: Node = game.bridge
	assert(game.start_new_game(1, 1, false))
	var weapons: Array = bridge.get_weapons()
	assert(weapons.size() == 11)
	var bonuses: Array = weapons.map(func(weapon: Dictionary): return weapon.bonus)
	assert(bonuses == [10, 10, 8, 8, 4, 3, 2, 10, 8, 3, 5])
	assert(weapons[0].holder == 20 and weapons[0].equipped)

	assert(bridge.start_battle_roster(15, 26, [20]))
	var unit: Dictionary = bridge.get_battle_unit(0)
	var person: Dictionary = bridge.get_person_info(20)
	var profile: Dictionary = bridge.get_troop_profile(person.arms_type)
	var attack := int((int(person.force) + 10) * (int(person.level) + 10) * float(profile.attack_index) / 100.0)
	assert(unit.weapon_name == "方天画戟" and unit.weapon_bonus == 10)
	assert(unit.base_force == person.force and absi(int(unit.attack) - attack) <= 1)
	assert(bridge.battle_retreat())

	assert(bridge.muster_squad(15, 20, 2, int(person.arms)) == 0)
	assert(not bridge.get_weapons()[0].equipped)
	assert(bridge.start_battle_roster(15, 16, [0, 20]))
	unit = bridge.get_battle_unit(1)
	assert(unit.weapon_name == "制式铁胎弓" and unit.weapon_bonus == 0 and unit.attack_range == 3)
	assert(bridge.battle_retreat())

	game.select_city(15)
	assert(change_scene_to_file("res://scenes/strategic_map/WorldMap.tscn") == OK)
	await process_frame
	await process_frame
	var hud := current_scene.get_node("WorldHUD")
	hud.get_node("%Equipment").pressed.emit()
	var codex: Window = hud.get_node("Interface").get_child(-1)
	assert(codex.visible and codex.entries.size() == 13 and codex.title_label.text == "赤兔马")
	assert(codex.details.text.contains("当前归属 · 吕布") and codex.preview.visible)
	codex._select(1)
	assert(codex.title_label.text == "方天画戟" and codex.tags.text.contains("+10"))
	assert(codex.details.text.contains("当前编为弓兵") and codex.preview.visible)
	codex._select(2)
	assert(codex.preview.visible and not codex.notice.visible)
	codex.hide()
	codex.queue_free()
	await process_frame
	print("PASS: eleven weapon bonuses, native attack panel, bow substitution, and codex models")
	quit()
