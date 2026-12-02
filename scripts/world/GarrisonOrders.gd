extends RefCounted
class_name GarrisonOrders

const INFANTRY := 1
const DEFAULT_TARGET := 300

static func preview(bridge: Node, cities: Array[int], target: int) -> Array[Dictionary]:
	var plans: Array[Dictionary] = []
	for id in cities:
		plans.append(_city_plan(bridge, id, target))
	return plans

static func _city_plan(bridge: Node, city_id: int, target: int) -> Dictionary:
	var city: Dictionary = bridge.get_city_info(city_id)
	var local: Array = bridge.get_city_commanders(city_id)
	var garrison := 0
	var officers: Array[Dictionary] = []
	for id: int in local:
		var officer: Dictionary = bridge.get_person_info(id)
		garrison += int(officer.arms)
		officer.id = id
		officers.append(officer)
	var plan := {"city": city_id, "name": city.name, "before": garrison, "added": 0, "horses": 0, "reason": ""}
	if garrison >= target:
		plan.reason = "已达目标"
	elif officers.is_empty():
		plan.reason = "无驻城武将"
	elif int(city.mothball_arms) == 0:
		plan.reason = "无本城预备兵"
	else:
		plan.reason = "马匹不足或武将已满编"
		var strongest := -1
		for officer in officers:
			var current := int(officer.arms)
			var type := int(officer.arms_type) if current > 0 else INFANTRY
			var mounted := ArmyManager.uses_horses(type)
			var local_reserve := mini(int(city.mothball_arms), int(city.horses)) if mounted else int(city.mothball_arms)
			var add := mini(target - garrison, mini(int(officer.max_arms) - current, local_reserve))
			if add <= 0 or add < int(plan.added) or (add == int(plan.added) and current <= strongest):
				continue
			strongest = current
			plan.merge({"actor": officer.id, "officer": officer.name, "type": type, "strength": current + add,
				"added": add, "horses": add if mounted else 0,
				"reason": "可达目标" if garrison + add >= target else "可部分补充"}, true)
	return plan
