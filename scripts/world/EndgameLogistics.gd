extends RefCounted
class_name EndgameLogistics

const GOLD_CARGO_IDX := 0
const FOOD_CARGO_IDX := 1
const TROOPS_CARGO_IDX := 2
const REAR_RESERVE_FOOD := 320
const REAR_RESERVE_TROOPS := 250
const REAR_RESERVE_GOLD := 300
const MAX_TRANSFER_PER_CITY := 180
const MAX_AUX_TRANSFER_PER_CITY := 150

static func ensure_state(game: Node) -> Dictionary:
	if not (game.logistics is Dictionary):
		game.logistics = {"enabled": false, "frontline_city": -1, "ship_troops": false, "ship_gold": false}
	if not game.logistics.has("enabled"):
		game.logistics["enabled"] = false
	if not game.logistics.has("frontline_city"):
		game.logistics["frontline_city"] = -1
	if not game.logistics.has("ship_troops"):
		game.logistics["ship_troops"] = false
	if not game.logistics.has("ship_gold"):
		game.logistics["ship_gold"] = false
	return game.logistics

static func is_enabled(game: Node) -> bool:
	return bool(ensure_state(game).get("enabled", false))

static func set_enabled(game: Node, enabled: bool, frontline_city := -1) -> void:
	var st := ensure_state(game)
	st["enabled"] = enabled
	st["frontline_city"] = frontline_city
	game.save_campaign()

static func set_cargo_options(game: Node, ship_troops: bool, ship_gold: bool) -> void:
	var st := ensure_state(game)
	st["ship_troops"] = ship_troops
	st["ship_gold"] = ship_gold
	game.save_campaign()

static func rear_cities(game: Node) -> Array[int]:
	var out: Array[int] = []
	for cid in game.owned_cities():
		if not CityManager.has_frontier(cid):
			out.append(cid)
	return out

static func frontline_cities(game: Node) -> Array[int]:
	var out: Array[int] = []
	for cid in game.owned_cities():
		if CityManager.has_frontier(cid):
			out.append(cid)
	return out

static func resolve_frontline_target(game: Node, source_city: int) -> int:
	var bridge: Node = game.bridge
	var routes: Array = bridge.get_supply_destinations(source_city)
	if routes.is_empty():
		return -1
	var preferred := int(ensure_state(game).get("frontline_city", -1))
	if preferred >= 0 and game.owns_city(preferred) and preferred in routes:
		return preferred
	var best_city := -1
	var lowest_food := 999999
	for dst: int in routes:
		if not CityManager.has_frontier(dst):
			continue
		var food := int(bridge.get_city_info(dst).get("food", 0))
		if food < lowest_food:
			lowest_food = food
			best_city = dst
	return best_city

static func run_monthly_logistics(game: Node) -> String:
	if game.bridge == null or not is_enabled(game):
		return ""
	var bridge: Node = game.bridge
	var rears := rear_cities(game)
	if rears.is_empty():
		return ""
	var st := ensure_state(game)
	var ship_troops := bool(st.get("ship_troops", false))
	var ship_gold := bool(st.get("ship_gold", false))
	var governed := 0
	var shipped_food := 0
	var shipped_troops := 0
	var shipped_gold := 0
	var last_target_name := ""
	for cid in rears:
		# Auto-develop rear cities that are still on MANUAL policy
		if game.policy_for(cid) == InteriorSystem.AutoPolicy.MANUAL:
			var act := InteriorSystem.run_auto_interior(cid, game.actor_for_city(cid), InteriorSystem.AutoPolicy.BALANCED, false)
			if act == "buy_horses" or act in InteriorSystem.ACTION_NAMES.values():
				governed += 1
		var info: Dictionary = bridge.get_city_info(cid)
		var target := resolve_frontline_target(game, cid)
		if target < 0:
			continue
		var surplus_food := int(info.get("food", 0)) - REAR_RESERVE_FOOD
		if surplus_food >= 60:
			var send_amt := mini(surplus_food, MAX_TRANSFER_PER_CITY)
			if bridge.transfer_supplies(cid, target, FOOD_CARGO_IDX, send_amt) == 0:
				shipped_food += send_amt
				last_target_name = str(bridge.get_city_info(target).get("name", "前线"))
		if ship_troops:
			var surplus_troops := int(info.get("mothball_arms", 0)) - REAR_RESERVE_TROOPS
			if surplus_troops >= 50:
				var send_troops := mini(surplus_troops, MAX_AUX_TRANSFER_PER_CITY)
				if bridge.transfer_supplies(cid, target, TROOPS_CARGO_IDX, send_troops) == 0:
					shipped_troops += send_troops
					last_target_name = str(bridge.get_city_info(target).get("name", "前线"))
		if ship_gold:
			var surplus_gold := int(info.get("money", 0)) - REAR_RESERVE_GOLD
			if surplus_gold >= 50:
				var send_gold := mini(surplus_gold, MAX_AUX_TRANSFER_PER_CITY)
				if bridge.transfer_supplies(cid, target, GOLD_CARGO_IDX, send_gold) == 0:
					shipped_gold += send_gold
					last_target_name = str(bridge.get_city_info(target).get("name", "前线"))
	if governed == 0 and shipped_food == 0 and shipped_troops == 0 and shipped_gold == 0:
		return ""
	var parts := PackedStringArray()
	if governed > 0:
		parts.append("后方治理 %d 城" % governed)
	var cargos := PackedStringArray()
	if shipped_food > 0:
		cargos.append("粮 %d" % shipped_food)
	if shipped_troops > 0:
		cargos.append("兵 %d" % shipped_troops)
	if shipped_gold > 0:
		cargos.append("金 %d" % shipped_gold)
	if not cargos.is_empty():
		parts.append("自动向前线【%s】调拨 %s" % [last_target_name, "、".join(cargos)])
	return "后勤战区托管：%s。" % "，".join(parts)

static func can_trigger_showdown(game: Node) -> bool:
	if game.bridge == null or not game.finale.result.is_empty():
		return false
	if game.training_battle or game.tutorial.enabled:
		return false
	var chapter := int(game.bridge.get_story_info().get("chapter", 0))
	if game.coalition_level < 2 and chapter < 5:
		return false
	return not pick_showdown_pair(game).is_empty()

static func pick_showdown_pair(game: Node) -> Dictionary:
	var bridge: Node = game.bridge
	var best := {}
	var best_score := -1
	for src in game.owned_cities():
		var actor := game.actor_for_city(src)
		if not CityManager.can_issue_order(src, actor):
			continue
		var my_arms := CampaignOperations.garrison(bridge, src)
		for nb: int in bridge.get_city_neighbors(src):
			if game.owns_city(nb):
				continue
			var ci: Dictionary = bridge.get_city_info(nb)
			var owner := int(ci.get("belong", 0))
			if owner <= 0:
				continue
			var tier: int = int(CityAtlas.profile_for(str(ci.get("name", ""))).y)
			var enemy_arms := CampaignOperations.garrison(bridge, nb)
			var score := tier * 1000 + enemy_arms + my_arms / 2
			if score > best_score:
				best_score = score
				best = {
					"source": src,
					"source_name": str(bridge.get_city_info(src).get("name", "")),
					"target": nb,
					"target_name": str(ci.get("name", "")),
					"owner": owner,
					"enemy_arms": enemy_arms
				}
	return best
