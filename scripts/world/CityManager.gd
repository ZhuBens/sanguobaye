extends Node
class_name CityManager

enum OrderCode {
	ASSART = 1,
	ATTRACT_BIZ = 2,
	SEARCH = 3,
	GOVERN = 4,
	INSPECT = 5,
	SURRENDER = 6,
	ALIENATE = 15,
	CANVASS = 16,
	INDUCE = 19,
	CONSCRIPTION = 24,
	DISTRIBUTE = 25
}

enum BatchScope { ALL, FRONTLINE, REAR }
const BATCH_SCOPE_NAMES := ["全部城池", "前线城池", "后方城池"]

enum CivicState { NORMAL, FAMINE, DROUGHT, FLOOD, REBELLION, DROUGHT_WARNING, FLOOD_WARNING }
const CIVIC_STATES := ["正常", "饥荒", "旱灾", "水灾", "骚乱", "旱灾预警", "水灾预警"]

const BATCH_FIELDS := {
	OrderCode.ASSART: "farming",
	OrderCode.ATTRACT_BIZ: "commerce",
	OrderCode.CONSCRIPTION: "mothball_arms",
	OrderCode.GOVERN: "avoid_calamity",
	OrderCode.INSPECT: "people_devotion"
}

static func exec(kind: int, city_id: int, actor_id: int, param: int = 0, notify := true) -> int:
	if not can_issue_order(city_id, actor_id):
		return 1
	var res: int = GameManager.bridge.exec_order(kind, city_id, actor_id, param)
	if notify:
		if res == 0:
			GameManager.commit_strategy_action(false, "city_%d" % kind)
		EventBus.story_updated.emit(GameManager.bridge.get_story_info())
	return res

static func can_issue_order(city_id: int, actor_id: int) -> bool:
	return GameManager.owns_city(city_id) and actor_id >= 0 \
		and int(GameManager.bridge.get_person_info(actor_id).get("belong", 0)) == GameManager.player_faction

static func recruit(city_id: int, actor_id: int, requested: int, notify := true) -> Dictionary:
	var receipt := {"code": 1, "people": 0, "gold": 0, "reserve_reward": 0}
	if not can_issue_order(city_id, actor_id):
		return receipt
	var bridge := GameManager.bridge
	var before: Dictionary = bridge.get_city_info(city_id)
	# The native order reports recruitment before chapter rewards enter the reserve.
	var record := func(tag: String, city: int, count: int):
		if tag == "order.conscript" and city == city_id:
			receipt.people = count
	EventBus.c_event_received.connect(record)
	receipt.code = exec(OrderCode.CONSCRIPTION, city_id, actor_id, requested, false)
	EventBus.c_event_received.disconnect(record)
	var after: Dictionary = bridge.get_city_info(city_id)
	receipt.gold = int(before.money) - int(after.money)
	receipt.reserve_reward = int(after.mothball_arms) - int(before.mothball_arms) - int(receipt.people)
	if notify and receipt.code == 0:
		GameManager.commit_strategy_action(false, "city_%d" % OrderCode.CONSCRIPTION)
		EventBus.story_updated.emit(bridge.get_story_info())
	return receipt

static func exec_owned(kind: int, scope := BatchScope.ALL) -> Dictionary:
	var summary := {"completed": 0, "gain": 0, "skipped": {}, "chapter_advanced": false,
		"recruited": 0, "recruit_gold": 0, "tax_gain": 0, "harvest_gain": 0, "cleared": 0}
	if not BATCH_FIELDS.has(kind) or GameManager.bridge == null:
		return summary
	var bridge := GameManager.bridge
	var field: String = BATCH_FIELDS[kind]
	var chapter := int(bridge.get_story_info().chapter)
	var before_total := 0
	var after_total := 0
	var civic_before := {}
	var cities := batch_cities(scope)
	# 招兵可能在范围外的君主驻地发放章节奖励。
	var measured := GameManager.owned_cities() if kind == OrderCode.CONSCRIPTION else cities
	for city in measured:
		var before: Dictionary = bridge.get_city_info(city)
		before_total += int(before[field])
		if kind == OrderCode.INSPECT or kind == OrderCode.GOVERN:
			civic_before[city] = before
	for city in cities:
		var garrison: Array = bridge.get_city_commanders(city)
		var actor := GameManager.actor_for_city(city)
		var result := 1
		if not garrison.is_empty():
			if actor not in garrison or int(bridge.get_person_info(actor).thew) < 4:
				actor = int(garrison[0])
				for id: int in garrison:
					if int(bridge.get_person_info(id).thew) >= 4:
						actor = id
						break
			if kind == OrderCode.CONSCRIPTION:
				var receipt := recruit(city, actor, 300, false)
				result = int(receipt.code)
				summary.recruited += int(receipt.people)
				summary.recruit_gold += int(receipt.gold)
			else:
				result = exec(kind, city, actor, 0, false)
		if result == 0:
			summary.completed += 1
		else:
			if not summary.skipped.has(result):
				summary.skipped[result] = PackedStringArray()
			var names: PackedStringArray = summary.skipped[result]
			names.append(bridge.get_city_info(city).name)
			summary.skipped[result] = names
	for city in measured:
		var after: Dictionary = bridge.get_city_info(city)
		after_total += int(after[field])
		if civic_before.has(city):
			var before: Dictionary = civic_before[city]
			summary.tax_gain += int(after.tax) - int(before.tax)
			summary.harvest_gain += int(after.forecast_harvest) - int(before.forecast_harvest)
			summary.cleared += int(int(before.state) != CivicState.NORMAL and int(after.state) == CivicState.NORMAL)
	summary.gain = after_total - before_total
	summary.chapter_advanced = int(bridge.get_story_info().chapter) > chapter
	if summary.completed > 0:
		GameManager.commit_strategy_action(false, "city_%d" % kind)
		EventBus.story_updated.emit(bridge.get_story_info())
	return summary

static func batch_cities(scope: int) -> Array[int]:
	var eligible: Array[int] = []
	for city_id in GameManager.owned_cities():
		if scope == BatchScope.ALL or has_frontier(city_id) == (scope == BatchScope.FRONTLINE):
			eligible.append(city_id)
	return eligible

static func has_frontier(city_id: int) -> bool:
	return not attack_targets(city_id).is_empty()

static func civic_status(city: Dictionary) -> String:
	var state := int(city.state)
	return CIVIC_STATES[state] if state >= 0 and state < CIVIC_STATES.size() else "异常"

static func tax_text(city: Dictionary) -> String:
	var delta := int(city.tax) - int(city.base_tax)
	var detail := "（民忠 %+d）" % delta if delta != 0 else ""
	return "每月税收 +%d%s" % [city.tax, detail]

static func harvest_text(city: Dictionary) -> String:
	var loss := int(city.base_harvest) - int(city.forecast_harvest)
	var detail := "（%s −%d）" % [civic_status(city), loss] if loss > 0 else ""
	return "下季预计收粮 +%d%s" % [city.forecast_harvest, detail]

static func has_calamity_warning(city: Dictionary) -> bool:
	return int(city.state) in [CivicState.DROUGHT_WARNING, CivicState.FLOOD_WARNING]

static func attack_targets(city_id: int) -> Array[int]:
	var targets: Array[int] = []
	if GameManager.owns_city(city_id):
		for neighbor: int in GameManager.bridge.get_city_neighbors(city_id):
			if neighbor != city_id and not GameManager.owns_city(neighbor):
				targets.append(neighbor)
	return targets

static func launch_attack(atk_city: int, actor_id: int, def_city: int, roster: Array = []) -> bool:
	if not can_issue_order(atk_city, actor_id):
		return false
	if def_city not in attack_targets(atk_city) and GameManager.bridge.get_red_hare_route(atk_city, def_city, actor_id).is_empty():
		return false
	return ArmyManager.dispatch_army(actor_id, atk_city, def_city, roster)

static func red_hare_routes(city_id: int) -> Dictionary:
	var targets := {}
	if GameManager.owns_city(city_id):
		var bridge := GameManager.bridge
		for actor: int in bridge.get_city_commanders(city_id):
			if not bool(bridge.get_person_info(actor).has_red_hare):
				continue
			for target in range(bridge.get_city_count()):
				var route: Dictionary = bridge.get_red_hare_route(city_id, target, actor)
				if not route.is_empty():
					route["actor"] = actor
					targets[target] = route
			break
	return targets
