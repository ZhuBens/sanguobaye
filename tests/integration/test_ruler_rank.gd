extends SceneTree

func _initialize() -> void:
	verify.call_deferred()

func verify() -> void:
	var game := root.get_node("GameManager")
	var save := root.get_node("SaveManager")
	var bridge: Node = game.bridge
	var city_orders: Script = load("res://scripts/world/CityManager.gd")
	save.campaign_path = "user://campaign/test-ruler-rank-%d.json" % OS.get_process_id()
	assert(game.start_new_game(1, 8))
	assert(game.ruler_level == 1)
	assert(game.save_campaign(true))
	assert(game.resume_campaign() == "world" and game.ruler_level == 1)

	# Kong Rong starts with enough cities, grain and horses for level 2.
	var city := int(game.selected_city)
	var actor: int = game.actor_for_city(city)
	var opening: Dictionary = game.ruler_resources()
	assert(RulerRank.requirements_met(opening, 2) == 3, str(opening))
	var shortage := int(RulerRank.REQUIREMENTS[1][2]) - int(opening.troops)
	assert(city_orders.recruit(city, actor, shortage - 1).people == shortage - 1)
	assert(game.ruler_level == 1)
	assert(city_orders.recruit(city, actor, 1).people == 1)
	assert(game.ruler_level == 2 and game.is_ruler_promotion_month())

	var total: Dictionary = game.ruler_resources()
	var cavalry_id := -1
	for id: int in bridge.get_city_commanders(city):
		var person: Dictionary = bridge.get_person_info(id)
		if int(person.arms_type) == 0 and int(person.arms) > 0:
			cavalry_id = id
			break
	assert(cavalry_id >= 0)
	var cavalry: Dictionary = bridge.get_person_info(cavalry_id)
	assert(bridge.muster_squad(city, cavalry_id, 0, int(cavalry.arms) + 30) == 0)
	game.commit_strategy_action()
	var mounted: Dictionary = game.ruler_resources()
	assert(mounted.troops == total.troops and mounted.horses == total.horses)
	assert(mounted.mothball_arms == total.mothball_arms - 30)

	root.size = Vector2i(1400, 820)
	root.gui_embed_subwindows = true
	var world := load("res://scenes/strategic_map/WorldMap.tscn").instantiate() as Node2D
	root.add_child(world)
	await process_frame
	var hud := world.get_node("WorldHUD")
	var rank_button := hud.get_node("%FactionRuler") as Button
	assert(rank_button.text.ends_with("2 级"))
	assert(hud.get_node("%RulerPromotion").visible)
	rank_button.pressed.emit()
	await process_frame
	var desk: Window
	for child in hud.get_node("Interface").get_children():
		if child is Window and child.title == "君主档案":
			desk = child
	assert(desk != null and desk.visible)
	assert(desk.find_children("*", "ProgressBar", true, false).size() == 4)
	var table := desk.find_children("*", "GridContainer", true, false)[0] as GridContainer
	assert(table.get_child_count() == 5 * (RulerRank.max_level() + 1))
	if DisplayServer.get_name() != "headless":
		var minimum: Vector2 = desk.get_child(0).get_combined_minimum_size()
		assert(minimum.x <= desk.size.x and minimum.y <= desk.size.y, "%s exceeds %s" % [minimum, desk.size])
	world.queue_free()
	await process_frame

	assert(game.start_new_game(3, 5) and game.ruler_level == 1)
	assert(game.resume_campaign() == "world" and game.ruler_level == 2)
	var legacy: Dictionary = save.campaign_preview()
	legacy.erase("ruler_level")
	legacy.erase("ruler_promotion_month")
	assert(save.record_campaign(bridge, legacy))
	assert(game.resume_campaign() == "world" and game.ruler_level == 2)
	assert(RulerRank.qualified_level(opening, 2) == 2)
	assert(RulerRank.qualified_level({"cities": 38, "food": 55000, "troops": 40000, "horses": 4200}, 1) == 10)

	assert(game.start_new_game(3, 5) and game.ruler_level == 1)
	root.get_node("TimeManager").advance_month()
	assert(game.ruler_level >= 5 and game.is_ruler_promotion_month())

	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(save.campaign_path + suffix)
	print("PASS: rank thresholds, military accounting, rank panel, saved rank, legacy checkpoint and monthly promotion")
	quit()
