extends RefCounted
class_name CampaignOperations

const OCCUPATION_MONTHS := 3
const CONNECT := "connect"
const SUPPLY := "supply"
const DEFEND := "defend"

var opening: Dictionary = {}
var occupations: Dictionary = {}
var metrics: Dictionary = {}

func begin(game: Node) -> void:
	metrics = {"months": 0, "sieges": 0, "defenses": 0, "orders": 0,
		"repeated": 0, "verbs": {}, "finale_entry": {}}
	var owned: Array[int] = game.owned_cities()
	var front := CityManager.batch_cities(CityManager.BatchScope.FRONTLINE)
	if front.is_empty():
		return
	var bridge: Node = game.bridge
	var staffed := front.filter(func(id: int) -> bool: return not bridge.get_city_commanders(id).is_empty())
	if owned.size() >= 6 and staffed.size() >= 2:
		staffed.sort_custom(func(a: int, b: int) -> bool:
			var nearby_a := CityManager.attack_targets(a).size()
			var nearby_b := CityManager.attack_targets(b).size()
			return a < b if nearby_a == nearby_b else nearby_a > nearby_b)
		var posts := {}
		for id in staffed.slice(0, 2):
			posts[str(id)] = maxi(180, garrison(bridge, id) + 80)
		opening = {"type": DEFEND, "posts": posts, "done": false}
		return
	var city := int(front[0])
	for id in front:
		var routes: Array = bridge.get_supply_destinations(id)
		if not routes.is_empty():
			opening = {"type": SUPPLY, "city": id, "required": 180, "delivered": 0, "done": false}
			return
	opening = {"type": CONNECT, "home": city, "city": -1, "required": 120, "delivered": 0, "done": false}

func opening_status(game: Node) -> Dictionary:
	if opening.is_empty():
		return {}
	var bridge: Node = game.bridge
	var lines := PackedStringArray()
	var city := int(opening.get("city", -1))
	var title := ""
	match opening.type:
		CONNECT:
			title = "打通粮道"
			var home: Dictionary = bridge.get_city_info(int(opening.home))
			lines.append("从%s夺取一座相邻城池，再向新城运粮 %d。" % [home.name, opening.required])
			if city < 0:
				city = int(opening.home)
			else:
				lines.append("%s · 已运粮 %d / %d" % [bridge.get_city_info(city).name, opening.delivered, opening.required])
		SUPPLY:
			title = "前线转运"
			lines.append("从连通的己方城池向%s调粮 %d。" % [bridge.get_city_info(city).name, opening.required])
			lines.append("已运粮 %d / %d" % [opening.delivered, opening.required])
		DEFEND:
			title = "两线布防"
			lines.append("为两座边城补员或从邻城调兵。")
			for key: String in opening.posts:
				var id := int(key)
				var required := int(opening.posts[key])
				var stationed := garrison(bridge, id) if game.owns_city(id) else 0
				if city < 0 or (game.owns_city(city) and stationed < required):
					city = id
				lines.append("%s · 驻军 %d / %d" % [bridge.get_city_info(id).name, stationed, required])
	return {"title": title, "lines": lines, "city": city, "done": opening.done,
		"supply_city": int(opening.get("city", -1)), "type": opening.type}

func record_capture(game: Node, city: int, previous_owner: int) -> void:
	occupations[str(city)] = {"since": game._campaign_month(), "previous_owner": previous_owner}
	if opening.get("type", "") == CONNECT and not bool(opening.done):
		var home := int(opening.home)
		var neighbors: Array = game.bridge.get_city_neighbors(home)
		if int(opening.city) < 0 and game.owns_city(home) and city in neighbors:
			opening.city = city

func record_supply(from: int, to: int, amount: int) -> void:
	if opening.is_empty() or bool(opening.done) or opening.type == DEFEND:
		return
	var city := int(opening.city)
	if to == city:
		opening.delivered = mini(int(opening.required), int(opening.delivered) + amount)
		opening.done = opening.delivered >= opening.required
	elif from == city:
		opening.delivered = maxi(0, int(opening.delivered) - amount)

func update(game: Node) -> void:
	var month: int = game._campaign_month()
	for key: String in occupations.keys():
		if not game.owns_city(int(key)) or month - int(occupations[key].since) >= OCCUPATION_MONTHS:
			occupations.erase(key)
	if not opening.is_empty() and not bool(opening.done):
		if opening.type == DEFEND:
			var completed := true
			for key: String in opening.posts:
				var id := int(key)
				completed = completed and game.owns_city(id) and garrison(game.bridge, id) >= int(opening.posts[key])
			opening.done = completed
		elif not game.owns_city(int(opening.city)):
			opening.delivered = 0
			if opening.type == CONNECT:
				opening.city = -1
	if not metrics.is_empty() and metrics.finale_entry.is_empty() and int(game.bridge.get_story_info().chapter) >= 5:
		metrics.finale_entry = {"months": metrics.months, "sieges": metrics.sieges,
			"orders": metrics.orders, "repeated": metrics.repeated}

func record_order(verb: String) -> void:
	if verb.is_empty() or metrics.is_empty():
		return
	metrics.orders += 1
	if metrics.verbs.has(verb):
		metrics.repeated += 1
	metrics.verbs[verb] = true

func record_month() -> void:
	if not metrics.is_empty():
		metrics.months += 1
		metrics.verbs.clear()

func record_battle(defending: bool) -> void:
	if not metrics.is_empty():
		metrics["defenses" if defending else "sieges"] += 1

static func garrison(bridge: Node, city: int, deployment_limit := 0) -> int:
	var troops: Array[int] = []
	for id: int in bridge.get_city_commanders(city):
		troops.append(int(bridge.get_person_info(id).arms))
	if deployment_limit > 0:
		troops.sort()
		troops = troops.slice(-deployment_limit)
	var total := 0
	for arms in troops:
		total += arms
	return total

func counterattack(game: Node) -> Dictionary:
	var bridge: Node = game.bridge
	var holdings := {}
	for owner in game.city_owners():
		holdings[owner] = int(holdings.get(owner, 0)) + 1
	var diff: int = int(game.difficulty)
	var coalition: int = int(game.coalition_level)
	var max_age := OCCUPATION_MONTHS + diff + coalition
	var margin := maxi(10, 70 - diff * 25 - coalition * 15)
	var candidates: Dictionary = {}
	for key: String in occupations:
		var target := int(key)
		if game.owns_city(target):
			var age: int = game._campaign_month() - int(occupations[key].since)
			if age < max_age:
				candidates[target] = {"age": age, "previous_owner": int(occupations[key].previous_owner), "coalition": coalition >= 1}
	if diff >= GameManager.Difficulty.HARD or coalition >= 1:
		for city_id in game.owned_cities():
			if not candidates.has(city_id):
				candidates[city_id] = {"age": 1, "previous_owner": 0, "coalition": true}
	var best := {}
	var best_score := 0
	for target: int in candidates:
		var meta: Dictionary = candidates[target]
		var age: int = int(meta.age)
		var defense := garrison(bridge, target, 2)
		for source: int in bridge.get_city_neighbors(target):
			var city: Dictionary = bridge.get_city_info(source)
			var owner := int(city.belong)
			if owner <= 0 or owner == game.player_faction or not bridge.invasion_ready(source, target, owner):
				continue
			var strength := field_strength(bridge, source)
			if strength <= margin + defense:
				continue
			var score := strength - defense + 25 * mini(int(holdings[owner]), 8) + 45 * maxi(1, max_age - age)
			if owner == int(meta.previous_owner):
				score += 90
			var earlier := not best.is_empty() and (target < int(best.target) \
				or (target == int(best.target) and source < int(best.source)))
			if score > best_score or (score == best_score and earlier):
				best_score = score
				best = {
					"source": source, "target": target, "owner": owner,
					"troops": strength, "counterattack": true, "coalition": bool(meta.coalition)
				}
	return best

static func field_strength(bridge: Node, source: int) -> int:
	var units: Array[int] = []
	for id: int in bridge.get_city_commanders(source):
		if int(bridge.get_person_info(id).arms) > 0:
			units.append(id)
	if units.size() < 2:
		return 0
	units.sort_custom(func(a: int, b: int) -> bool: return bridge.get_person_info(a).arms > bridge.get_person_info(b).arms)
	var strength := int(bridge.get_person_info(units[0]).arms)
	var supply := int(bridge.battle_supply(units[0]))
	var food := int(bridge.get_city_info(source).food)
	if food < supply:
		return 0
	if units.size() >= 3 and food >= supply + int(bridge.battle_supply(units[1])):
		strength += int(bridge.get_person_info(units[1]).arms)
	return strength

func checkpoint() -> Dictionary:
	return {"opening": opening, "occupations": occupations, "metrics": metrics}

func restore(data: Dictionary) -> void:
	opening = data.get("opening", {})
	occupations = data.get("occupations", {})
	metrics = data.get("metrics", {})
