extends SceneTree

const HOME := 8
const REAR := 3
const COMMANDER := 5

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	var time := root.get_node("TimeManager")
	var save := root.get_node("SaveManager")
	var army := root.get_node("ArmyManager")
	var bridge: Node = game.bridge
	save.campaign_path = "user://campaign/defense-test-%d.json" % OS.get_process_id()

	assert(game.start_new_game(1, 6, false))
	var local: Array = bridge.get_city_commanders(HOME)
	var reinforcement := -1
	for id: int in local:
		if id != COMMANDER:
			assert(bridge.march_squad(HOME, REAR, id) == 0)
			reinforcement = id

	var world := (load("res://scenes/strategic_map/WorldMap.tscn") as PackedScene).instantiate()
	root.add_child(world)
	var hud := world.get_node("WorldHUD")
	hud.get_node("%EndTurn").pressed.emit()
	var warning: Dictionary = game.pending_invasion.duplicate()
	assert(int(warning.target) == HOME and not game.invasion_due())
	assert(hud.get_node("%RivalNews").text.contains("军情预警"))
	assert(world.city_buttons[HOME].threatened)
	assert(game.save_campaign(true))
	assert(game.start_new_game(2, 6, true))
	assert(game.resume_campaign() == "world")
	assert(int(game.pending_invasion.source) == int(warning.source))

	assert(bridge.march_squad(REAR, HOME, reinforcement) == 0)
	assert(bridge.exec_order(24, HOME, COMMANDER, 900) == 0)
	assert(bridge.muster_squad(HOME, COMMANDER, 1, 900) == 0)
	var month_before: int = bridge.get_month()
	hud.get_node("%EndTurn").pressed.emit()
	assert(hud.month_preview.visible and hud.month_preview.dialog_text.contains("敌军"))
	assert(bridge.get_month() == month_before)
	hud.month_preview.get_ok_button().pressed.emit()
	assert(game.invasion_due())
	assert(hud.get_node("%EndTurn").text.contains("应对攻城"))
	var due_month: int = bridge.get_month()
	time.advance_month()
	assert(bridge.get_month() == due_month)
	assert(not bridge.start_defense(warning.source, HOME, warning.owner, []))

	var desk: Window
	for item in hud.get_node("Interface").get_children():
		if item is Window and item.title == "守城编队":
			desk = item
			break
	assert(desk != null)
	desk.dispatch.pressed.emit()
	world.queue_free()
	await process_frame
	assert(game.pending_invasion.is_empty() and army.active_dispatch.defending)
	assert(bridge.get_battle_info().player_defends)
	assert(bridge.get_battle_unit(1).person_id == reinforcement)
	assert(bridge.get_battle_gate().grid_pos == Vector2i(2, 2))
	assert(not bridge.battle_can_hit_gate(0))
	for _step in range(3):
		assert(bridge.battle_end_bout() == 0)
		if bridge.get_battle_gate().hp < 120:
			break
	var gate: Dictionary = bridge.get_battle_gate()
	assert(gate.hp < 120)
	assert(game.save_campaign())
	assert(game.start_new_game(2, 6, true))
	assert(game.resume_campaign() == "battle")
	assert(bridge.get_battle_gate() == gate and army.active_dispatch.defending)

	var result := 0
	var breached := false
	while result == 0:
		breached = breached or bridge.get_battle_gate().hp == 0
		var info: Dictionary = bridge.get_battle_info()
		for ally: int in range(info.attacker_count):
			for enemy: int in range(info.attacker_count, info.unit_count):
				if bridge.battle_can_target(ally, enemy, false):
					bridge.battle_attack(ally, enemy)
					break
		result = bridge.battle_end_bout()
	assert(breached and result == 1 and game.owns_city(HOME))
	assert(bridge.get_city_info(int(warning.source)).belong == int(warning.owner))

	for guarded in [true, false]:
		assert(game.start_new_game(1, 6, false))
		for id: int in bridge.get_city_commanders(HOME):
			if not guarded or id != COMMANDER:
				assert(bridge.march_squad(HOME, REAR, id) == 0)
		time.advance_month()
		warning = game.pending_invasion.duplicate()
		time.advance_month()
		assert(game.invasion_due())
		var defenders := [COMMANDER] if guarded else []
		assert(bridge.start_defense(warning.source, HOME, warning.owner, defenders))
		if guarded:
			assert(bridge.battle_retreat())
			assert(bridge.get_person_info(COMMANDER).station != HOME)
		assert(bridge.get_city_info(HOME).belong == int(warning.owner))

	for ext in ["", ".bak"]:
		DirAccess.remove_absolute(save.campaign_path + ext)
	print("PASS: invasion warning, preparation turn, reinforcement, gate combat, checkpoint, successful defense, retreat and empty-city capture")
	quit()
