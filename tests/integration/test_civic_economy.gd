extends SceneTree

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	var time := root.get_node("TimeManager")
	var save := root.get_node("SaveManager")
	var city_manager = load("res://scripts/world/CityManager.gd")
	var bridge: Node = game.bridge
	var checkpoint := "user://campaign/civic-test-%d.json" % OS.get_process_id()
	save.campaign_path = checkpoint

	assert(game.start_new_game(1, 19, true))
	var city: Dictionary = bridge.get_city_info(14)
	assert(city.people_devotion < 40 and city.tax < city.base_tax)
	var receipt: Dictionary = city_manager.exec_owned(5)
	assert(receipt.tax_gain > 0)
	city = bridge.get_city_info(14)
	assert(city.people_devotion >= 40 and city.tax == city.base_tax)
	while int(city.people_devotion) < 70:
		assert(bridge.exec_order(5, 14, game.actor_for_city(14), 0) == 0)
		city = bridge.get_city_info(14)
	assert(city.tax > city.base_tax)
	time.advance_month()
	assert(bridge.get_city_info(14).money == city.money + city.tax)

	assert(game.start_new_game(1, 6, true))
	assert(bridge.start_defense(14, 8, 19, [5]))
	city = bridge.get_city_info(8)
	assert(bridge.battle_retreat())
	var captured: Dictionary = bridge.get_city_info(8)
	assert(captured.belong == 19 and captured.people_devotion == int(city.people_devotion) - 20)
	assert(captured.tax < city.tax)

	assert(game.start_new_game(1, 6, true))
	var warned := -1
	for _turn in range(8):
		time.advance_month()
		for id: int in game.owned_cities():
			if city_manager.has_calamity_warning(bridge.get_city_info(id)):
				warned = id
				break
		if warned >= 0:
			break
	assert(warned >= 0 and int(bridge.get_month()) % 3 == 0)
	var forecast: Dictionary = bridge.get_city_info(warned)
	assert(forecast.forecast_harvest < forecast.base_harvest)
	assert(game.save_campaign(true))
	save.campaign_path = checkpoint + ".outcome"
	time.advance_month()
	var affected: Dictionary = bridge.get_city_info(warned)
	var expected_loss := int(forecast.base_harvest) - int(forecast.forecast_harvest)
	assert(affected.food == forecast.food + forecast.forecast_harvest)
	assert(int(game.latest_harvest_losses[str(warned)]) == expected_loss)
	assert(affected.forecast_harvest == affected.base_harvest)
	assert(game.resume_campaign() == "world")
	assert(int(game.latest_harvest_losses[str(warned)]) == expected_loss)

	save.campaign_path = checkpoint
	assert(game.resume_campaign() == "world")
	assert(city_manager.has_calamity_warning(bridge.get_city_info(warned)))
	receipt = city_manager.exec_owned(4)
	assert(receipt.cleared == 1 and receipt.harvest_gain == expected_loss)
	assert(bridge.get_city_info(warned).state == 0)
	time.advance_month()
	assert(bridge.get_city_info(warned).food == forecast.food + forecast.base_harvest)
	assert(game.latest_harvest_losses.is_empty())

	assert(game.start_new_game(1, 6, true))
	var home := 8
	var commander: int = game.actor_for_city(home)
	city = bridge.get_city_info(home)
	var troops: int = bridge.get_person_info(commander).arms
	assert(bridge.exec_order(24, home, commander, 300) == 0)
	assert(bridge.muster_squad(home, commander, 0, troops + int(city.horses)) == 0)
	city = bridge.get_city_info(home)
	troops = bridge.get_person_info(commander).arms
	assert(city.horses == 0 and city.mothball_arms > 30)
	game.set_policy(home, 4)
	time.advance_month()
	var purchased := mini(30, floori((int(city.money) - 50) / float(bridge.get_horse_price())))
	assert(purchased > 0)
	assert(bridge.get_city_info(home).horses == purchased and bridge.get_person_info(commander).arms == troops)
	assert(game.latest_policy_report.contains("已购马"))
	time.advance_month()
	assert(bridge.get_city_info(home).horses == 0 and bridge.get_person_info(commander).arms == troops + purchased)

	assert(game.start_new_game(1, 6, true))
	assert(bridge.exec_order(24, home, commander, 300) == 0)
	city = bridge.get_city_info(home)
	var drain := floori(int(city.money) / float(bridge.get_horse_price()))
	assert(bridge.buy_horses(home, drain) == 0)
	troops = int(bridge.get_person_info(commander).arms) + int(city.horses) + drain
	assert(bridge.muster_squad(home, commander, 0, troops) == 0)
	city = bridge.get_city_info(home)
	game.set_policy(home, 4)
	game.run_monthly_policies()
	assert(bridge.get_city_info(home).horses == 0 and bridge.get_city_info(home).money == city.money)
	assert(game.latest_policy_report.contains("缺马且购马资金不足"))

	assert(game.start_new_game(1, 6, true))
	for id: int in bridge.get_city_commanders(3):
		bridge.march_squad(3, 8, id)
	assert(bridge.get_city_commanders(3).is_empty() and game.actor_for_city(3) >= 0)
	var farm: int = bridge.get_city_info(3).farming
	game.set_policy(3, 3)
	game.run_monthly_policies()
	assert(bridge.get_city_info(3).farming == farm and game.latest_policy_report.contains("无驻城武将"))

	for path in [checkpoint, checkpoint + ".outcome"]:
		for suffix in ["", ".bak"]:
			DirAccess.remove_absolute(path + suffix)
	print("PASS: civic economy, seasonal checkpoint and monthly remounts and staffing")
	quit()
