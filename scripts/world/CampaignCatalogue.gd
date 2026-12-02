extends RefCounted
class_name CampaignCatalogue

const NAMES := ["董卓弄权", "曹操崛起", "赤壁之战", "三足鼎立"]
const YEARS := [190, 198, 208, 225]
const RECOMMENDED := [6, 6, 7, 2]
const RIVAL_COLORS := [
	Color("#f28c75"), Color("#83aaff"), Color("#d6a5f5"), Color("#e7c478"), Color("#e26ba1"),
	Color("#7bc6e7"), Color("#b2cf72"), Color("#f2ac73"), Color("#9792eb"), Color("#f4838c"),
	Color("#9baa6e"), Color("#6e94cb"), Color("#dfa9c4"), Color("#d5a96b"), Color("#a7c8fb"),
	Color("#e8a17f"), Color("#c8b5ed"), Color("#b87db6"), Color("#e1d88a"),
]
const BRIEFINGS := [
	"群雄初起。适合从一座前线城学起，先经营，再整军试攻邻城。",
	"诸侯已有地盘。多城势力可以在后方生产，再调拨物资到前线。",
	"北强南立。可以选多城势力练习调度，也可以从少城势力挑战突围。",
	"三方都有大片领地。先看经营总览，再选一条前线集中投入。"
]

static func factions_for(period: int) -> Array[Dictionary]:
	var key := "period_%d" % period
	var regions: Dictionary = ResourceManager.load_json_data("res://data/cities/cities.json")
	var people: Dictionary = ResourceManager.load_json_data("res://data/generals/generals.json")
	var generals: Array = people.get(key, {}).get("generals", [])
	var factions := {}
	for city: Dictionary in regions.get(key, {}).get("cities", []):
		var owner := int(city.get("belong", 0))
		if owner <= 0 or owner > generals.size():
			continue
		if not factions.has(owner):
			factions[owner] = {"id": owner, "name": ruler_display_name(generals[owner - 1].name), "cities": []}
		factions[owner].cities.append(city.name)
	var result: Array[Dictionary] = []
	for faction in factions.values():
		result.append(faction)
	result.sort_custom(func(a: Dictionary, b: Dictionary): return a.id < b.id)
	return result

static func opening_goal(city_count: int) -> int:
	return mini(38, maxi(6, city_count + 3))

static func faction_color(owner: int, player: int) -> Color:
	if owner <= 0:
		return UITheme.MUTED
	if owner == player:
		return UITheme.JADE
	return RIVAL_COLORS[(owner - 1) % RIVAL_COLORS.size()]

static func ruler_display_name(raw: String) -> String:
	return "李傕" if raw == "李��" else raw
