extends SceneTree

class Territory extends Node:
	var chapter := 4
	var stable := 6
	var month := 2

	func get_story_info() -> Dictionary:
		return {"chapter": chapter, "victory_goal": 6}

	func get_city_count() -> int:
		return 38

	func get_city_info(city_id: int) -> Dictionary:
		var names := ["长安", "邺", "汉中", "洛阳", "许昌"]
		return {"name": names[city_id] if city_id < names.size() else "城池",
			"state": 0, "people_devotion": 70, "avoid_calamity": 60 if city_id < stable else 59}

	func get_year() -> int:
		return 191

	func get_month() -> int:
		return month

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	var rules: Script = game.finale.get_script()
	var finale = rules.new()
	var territory := Territory.new()
	var cities: Array[int] = []
	cities.assign(range(16))
	assert(rules.targets(38, 6) == {"military": 20, "civic": 16, "stable": 6})
	assert(rules.targets(38, 18) == {"military": 25, "civic": 22, "stable": 6})

	finale.update(territory, cities, true)
	assert(finale.stabilizing_months == 0 and finale.result.is_empty())
	territory.chapter = 5
	finale.update(territory, cities, false)
	assert(finale.stabilizing_months == 0)
	finale.update(territory, cities, true)
	assert(finale.stabilizing_months == 1)
	var resumed = rules.new()
	resumed.restore(finale.checkpoint())
	resumed.update(territory, cities, false)
	assert(resumed.stabilizing_months == 1 and resumed.result.is_empty())
	territory.stable = 5
	resumed.update(territory, cities, false)
	assert(resumed.stabilizing_months == 0)
	territory.stable = 6
	resumed.update(territory, cities, true)
	territory.month += 1
	resumed.update(territory, cities, true)
	assert(resumed.result.route == rules.CIVIC and resumed.result.month == territory.month)
	assert(resumed.result.cities == 16 and resumed.result.stable == 6)
	cities.clear()
	resumed.update(territory, cities, true)
	assert(resumed.result.route == rules.CIVIC)

	var conquest = rules.new()
	cities.assign(range(19))
	conquest.update(territory, cities, false)
	assert(conquest.result.is_empty())
	cities.append(19)
	conquest.update(territory, cities, false)
	assert(conquest.result.route == rules.MILITARY)
	assert(not rules.is_stable({"state": 5, "people_devotion": 70, "avoid_calamity": 60}))
	var long_conquest = rules.new()
	long_conquest.pace = 1
	cities.assign(range(25))
	long_conquest.update(territory, cities, true)
	assert(long_conquest.front_months == 1 and long_conquest.result.is_empty())
	var restored_long = rules.new()
	restored_long.restore(long_conquest.checkpoint())
	assert(restored_long.pace == 1 and restored_long.front_months == 1)
	cities.erase(0)
	cities.append(25)
	restored_long.update(territory, cities, false)
	assert(restored_long.front_months == 0)
	cities.append(0)
	restored_long.update(territory, cities, true)
	restored_long.update(territory, cities, true)
	assert(restored_long.result.route == rules.MILITARY)

	var long_civic = rules.new()
	long_civic.pace = 1
	territory.stable = 9
	cities.assign(range(20))
	for _month in range(3):
		long_civic.update(territory, cities, true)
	assert(long_civic.result.is_empty())
	long_civic.update(territory, cities, true)
	assert(long_civic.result.route == rules.CIVIC and long_civic.stabilizing_months == 4)
	territory.free()

	var saves := root.get_node("SaveManager")
	saves.campaign_path = "user://campaign/finale-test-%d.json" % OS.get_process_id()
	var city_manager := load("res://scripts/world/CityManager.gd")
	assert(game.start_new_game(4, 2, false))
	var bridge: Node = game.bridge
	var frontline: Array[int] = city_manager.batch_cities(1)
	var rear: Array[int] = city_manager.batch_cities(2)
	assert(not frontline.is_empty() and not rear.is_empty())
	assert(frontline.size() + rear.size() == game.owned_cities().size())
	var rear_farms := {}
	for id in rear:
		rear_farms[id] = bridge.get_city_info(id).farming
	var summary: Dictionary = city_manager.exec_owned(1, 1)
	assert(summary.completed > 0 and summary.completed <= frontline.size())
	for id in rear:
		assert(bridge.get_city_info(id).farming == rear_farms[id])

	game.finale.restore(resumed.checkpoint())
	assert(game.save_campaign(true))
	assert(game.start_new_game(1, 6, false))
	assert(game.finale.result.is_empty())
	assert(game.resume_campaign() == "world")
	assert(game.finale.result.cities == 16 and game.finale.result.route == rules.CIVIC)
	var world := (load("res://scenes/strategic_map/WorldMap.tscn") as PackedScene).instantiate()
	root.add_child(world)
	var hud := world.get_node("WorldHUD")
	assert(hud.get_node("%Chapter").text == "战役胜利")
	hud.get_node("%CampaignObjectives").pressed.emit()
	var desk := hud.get_node("Interface").get_child(-1) as Window
	assert(desk.visible and desk.title == "战役目标")
	for button: Button in desk.find_children("*", "Button", true, false):
		if button.text == "查看城池治理":
			button.pressed.emit()
			break
	await process_frame
	var management := hud.get_node("Interface").get_child(-1) as Window
	assert(management.visible and management.title == "经营总览")
	management.batch_scope.select(2)
	management.batch_scope.item_selected.emit(2)
	assert(management.scope_count.text.begins_with(str(rear.size())))

	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(saves.campaign_path + suffix)
	print("PASS: finale gate, two victory routes, interrupted streak, result checkpoint, campaign UI and scoped orders")
	quit()
