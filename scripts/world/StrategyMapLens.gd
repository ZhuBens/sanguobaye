extends RefCounted
class_name StrategyMapLens

enum Mode { POLITICAL, CIVIC, MILITARY }

static func civic_gap(city: Dictionary) -> String:
	var gaps := PackedStringArray()
	if city.state != CityManager.CivicState.NORMAL:
		gaps.append(CityManager.civic_status(city))
	if int(city.people_devotion) < CampaignFinale.STABLE_LOYALTY:
		gaps.append("民忠差 %d" % (CampaignFinale.STABLE_LOYALTY - int(city.people_devotion)))
	if int(city.avoid_calamity) < CampaignFinale.STABLE_PREVENTION:
		gaps.append("防灾差 %d" % (CampaignFinale.STABLE_PREVENTION - int(city.avoid_calamity)))
	return "、".join(gaps)

static func civic_candidates(bridge: Node, owned: Array[int]) -> Array[int]:
	var scores := {}
	var ranked: Array[int] = []
	for id in owned:
		var city: Dictionary = bridge.get_city_info(id)
		if CampaignFinale.is_stable(city):
			continue
		scores[id] = maxi(0, CampaignFinale.STABLE_LOYALTY - int(city.people_devotion)) \
			+ maxi(0, CampaignFinale.STABLE_PREVENTION - int(city.avoid_calamity)) \
			+ (30 if city.state != CityManager.CivicState.NORMAL else 0)
		ranked.append(id)
	ranked.sort_custom(func(a: int, b: int) -> bool:
		return a < b if scores[a] == scores[b] else scores[a] < scores[b])
	return ranked.slice(0, 6)

static func front_targets(bridge: Node, owned: Array[int]) -> Dictionary:
	var frontier := {}
	for city in owned:
		for id: int in bridge.get_city_neighbors(city):
			if id not in owned:
				frontier[id] = true
	return frontier
