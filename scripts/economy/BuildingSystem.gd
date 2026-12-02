extends Node
class_name BuildingSystem

## P5: 数据驱动的 8 类城池建筑系统

var defs: Dictionary = {}

func load_buildings(path: String = "res://data/cities/buildings.json") -> bool:
	defs.clear()
	var arr: Variant = ResourceManager.load_json_data(path)
	if typeof(arr) != TYPE_ARRAY:
		return false
	for b in (arr as Array):
		defs[String(b.get("id", ""))] = b
	return defs.size() >= 8

func can_build(city_money: int, building_id: String, current_level: int) -> bool:
	if not defs.has(building_id):
		return false
	var b: Dictionary = defs[building_id]
	var max_lv := int(b.get("max_level", 5))
	var cost := int(b.get("base_cost", 100)) * (current_level + 1)
	return current_level < max_lv and city_money >= cost

func get_build_cost(building_id: String, current_level: int) -> int:
	if not defs.has(building_id):
		return 0
	return int(defs[building_id].get("base_cost", 100)) * (current_level + 1)
