extends RefCounted
class_name CampaignFinale

const STABLE_LOYALTY := 70
const STABLE_PREVENTION := 60
const REQUIRED_MONTHS := 2
enum Pace { STANDARD, LONG, CONQUEST }
const PACE_NAMES := ["标准战役", "长线战役", "霸业一统"]
const MILITARY := "military"
const CIVIC := "civic"
const SHOWDOWN := "showdown"
const ROUTE_NAMES := {MILITARY: "逐鹿称雄", CIVIC: "安定州郡", SHOWDOWN: "会盟决战 · 荡平群雄"}

var pace := Pace.STANDARD
var front_months := 0
var stabilizing_months := 0
var result: Dictionary = {}

static func is_stable(city: Dictionary) -> bool:
	return int(city.state) == CityManager.CivicState.NORMAL \
		and int(city.people_devotion) >= STABLE_LOYALTY and int(city.avoid_calamity) >= STABLE_PREVENTION

static func targets(total: int, foothold: int) -> Dictionary:
	var civic := mini(total, maxi(foothold + 4, ceili(total * 0.4)))
	return {"military": mini(total, maxi(civic + 3, total / 2 + 1)),
		"civic": civic, "stable": mini(civic, 6)}

func progress(bridge: Node, owned: Array[int]) -> Dictionary:
	var story: Dictionary = bridge.get_story_info()
	var goal := targets(bridge.get_city_count(), int(story.victory_goal))
	var stable := 0
	var strongholds := 0
	var stronghold_goal := 0
	var civic_month_goal := REQUIRED_MONTHS
	var military_month_goal := 0
	if pace == Pace.LONG or pace == Pace.CONQUEST:
		var total: int = bridge.get_city_count()
		var total_strongholds := 0
		for city_id in range(total):
			var city: Dictionary = bridge.get_city_info(city_id)
			if CityAtlas.profile_for(city.name).y == CityAtlas.Tier.CORE:
				total_strongholds += 1
				strongholds += int(city_id in owned)
		if pace == Pace.LONG:
			goal.civic = mini(total, goal.civic + 4)
			goal.military = mini(total, maxi(int(goal.military) + 5, int(goal.civic) + 3))
			goal.stable = mini(int(goal.civic), 9)
			civic_month_goal = 4
			military_month_goal = 2
			stronghold_goal = mini(total_strongholds, 5)
		else:
			goal.civic = mini(total, maxi(int(goal.civic) + 8, ceili(total * 0.72)))
			goal.military = total
			goal.stable = mini(int(goal.civic), 14)
			civic_month_goal = 6
			military_month_goal = 1
			stronghold_goal = total_strongholds
	for city_id in owned:
		stable += int(is_stable(bridge.get_city_info(city_id)))
	return {
		"unlocked": int(story.chapter) >= 5, "cities": owned.size(), "stable": stable,
		"military_goal": goal.military, "civic_goal": goal.civic, "stable_goal": goal.stable,
		"months": stabilizing_months, "civic_month_goal": civic_month_goal,
		"front_months": front_months, "military_month_goal": military_month_goal,
		"strongholds": strongholds, "stronghold_goal": stronghold_goal, "result": result
	}

func update(bridge: Node, owned: Array[int], settled_month: bool) -> void:
	if not result.is_empty():
		return
	var status := progress(bridge, owned)
	if not status.unlocked:
		return
	var viable := int(status.cities) >= int(status.civic_goal) and int(status.stable) >= int(status.stable_goal)
	if not viable:
		stabilizing_months = 0
	elif settled_month:
		stabilizing_months += 1
	var military_ready := int(status.cities) >= int(status.military_goal) and int(status.strongholds) >= int(status.stronghold_goal)
	if not military_ready:
		front_months = 0
	elif settled_month:
		front_months += 1
	var route := ""
	if military_ready and front_months >= int(status.military_month_goal):
		route = MILITARY
	elif stabilizing_months >= int(status.civic_month_goal):
		route = CIVIC
	if not route.is_empty():
		result = {"route": route, "year": bridge.get_year(), "month": bridge.get_month(),
			"cities": status.cities, "stable": status.stable}

func claim_showdown_victory(bridge: Node, owned: Array[int]) -> void:
	if not result.is_empty():
		return
	var status := progress(bridge, owned)
	result = {"route": SHOWDOWN, "year": bridge.get_year(), "month": bridge.get_month(),
		"cities": status.cities, "stable": status.stable}

func checkpoint() -> Dictionary:
	return {"months": stabilizing_months, "front_months": front_months, "pace": pace, "result": result}

func restore(data: Dictionary) -> void:
	pace = clampi(int(data.get("pace", Pace.STANDARD)), Pace.STANDARD, Pace.CONQUEST)
	var max_stable_months := 6 if pace == Pace.CONQUEST else (4 if pace == Pace.LONG else REQUIRED_MONTHS)
	stabilizing_months = clampi(int(data.get("months", 0)), 0, max_stable_months)
	front_months = clampi(int(data.get("front_months", 0)), 0, 2)
	var saved: Dictionary = data.get("result", {})
	result = saved if ROUTE_NAMES.has(saved.get("route", "")) else {}
