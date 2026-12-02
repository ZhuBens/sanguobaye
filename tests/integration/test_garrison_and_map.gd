extends SceneTree

const WORLD := "res://scenes/strategic_map/WorldMap.tscn"
const BATTLE := "res://scenes/battle/BattleScene.tscn"

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	var bridge: Node = game.bridge
	assert(game.start_new_game(4, 2, false))
	var city_rules: Script = load("res://scripts/world/CityManager.gd")
	var front: Array[int] = city_rules.batch_cities(1)
	var rear: Array[int] = city_rules.batch_cities(2)
	var before := {}
	for id: int in game.owned_cities():
		var officer: int = game.actor_for_city(id)
		bridge.exec_order(24, id, officer, 300)
		before[id] = bridge.get_city_info(id)

	assert(change_scene_to_file(WORLD) == OK)
	await _wait_scene(WORLD)
	var world := current_scene
	var hud := world.get_node("WorldHUD")
	assert(world.influence.owners.size() == bridge.get_city_count())
	assert(world.influence.visible_layer)
	world.get_node("%ZoomIn").pressed.emit()
	assert(is_equal_approx(world.map_zoom, 1.25))
	assert(world.get_node("%ZoomLevel").text == "125%")
	world.get_node("%ZoomLevel").pressed.emit()
	assert(is_equal_approx(world.map_zoom, 1.0) and world.get_node("%ZoomOut").disabled)
	hud._set_map_lens(1)
	assert(not world.influence.visible_layer)
	hud._set_map_lens(0)
	assert(world.influence.visible_layer)

	hud.get_node("%Manage").pressed.emit()
	var management := hud.get_node("Interface").get_child(-1) as Window
	management.batch_scope.select(1)
	for button: Button in management.find_children("*", "Button", true, false):
		if button.text == "补充驻军…":
			button.pressed.emit()
			break
	var desk := hud.get_node("Interface").get_child(-1) as Window
	assert(desk.title == "批量补充驻军" and desk.scope.selected == 1)
	desk.target.value = 1200
	await process_frame
	await process_frame
	var plans: Array[Dictionary] = desk.plans.duplicate(true)
	assert(plans.size() == front.size() and not desk.confirm.disabled)
	var executed := 0
	desk.confirm.pressed.emit()
	for plan: Dictionary in plans:
		var id := int(plan.city)
		assert(id in front and id not in rear)
		var city: Dictionary = bridge.get_city_info(id)
		assert(int(city.mothball_arms) == int(before[id].mothball_arms) - int(plan.added))
		assert(int(city.horses) == int(before[id].horses) - int(plan.horses))
		if plan.added > 0:
			executed += 1
			var officer: Dictionary = bridge.get_person_info(plan.actor)
			assert(officer.arms == plan.strength and officer.arms_type == plan.type)
	assert(executed >= 2)
	for id in rear:
		assert(bridge.get_city_info(id) == before[id])
	assert(game.operations.metrics.orders == 1)
	desk.close_requested.emit()
	await process_frame
	assert(management.visible)
	management.close_requested.emit()

	assert(game.start_training_battle(0))
	assert(change_scene_to_file(BATTLE) == OK)
	await _wait_scene(BATTLE)
	var battle := current_scene
	var board: Node = battle.battle_map
	var field_hud: Node = battle.battle_hud
	assert(not board.routes.is_empty())
	var tile: Vector2i = board.routes.keys()[0]
	board.hovered = tile
	board._emit_hover_details()
	assert(field_hud.get_node("%Legend").text.contains("路线 %d 格" % board.routes[tile].size()))
	assert(field_hud.get_node("%GateProgress").visible)
	assert(field_hud.get_node("%UnitStrength").visible)
	assert(field_hud.get_node("%PhaseNotice").visible)
	var unit: Dictionary = bridge.get_battle_unit(0)
	unit.opening_arms = 200
	unit.arms = 85
	var piece_script: Script = board.pieces[0].get_script()
	var restored_piece: Node = piece_script.new()
	restored_piece.configure(unit, true)
	assert(restored_piece.initial_arms == 200 and restored_piece.displayed_arms == 85)
	restored_piece.free()
	current_scene.queue_free()
	await process_frame
	print("PASS: faction influence, zoom, batch preview and consumption, scope isolation, and battle HUD")
	quit()

func _wait_scene(path: String) -> void:
	for _frame in range(120):
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path:
			return
	assert(false, "Missing scene " + path)
