extends Node
class_name UnitTypeSystem

var unit_types: Dictionary = {}

func load_unit_types(path: String = "res://data/units/unit_types.json") -> bool:
	unit_types.clear()
	var data: Variant = ResourceManager.load_json_data(path)
	if typeof(data) != TYPE_ARRAY:
		return false
	for u in (data as Array):
		var uid := int(u.get("id", -1))
		if uid >= 0 and not unit_types.has(uid):
			unit_types[uid] = u
	return unit_types.size() >= 6

func get_restraint_multiplier(atk_type: int, def_type: int) -> float:
	var u: Dictionary = unit_types.get(atk_type, {})
	var counters: Dictionary = u.get("counters", {})
	return float(counters.get(str(def_type), 1.0))
