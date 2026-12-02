extends Node
class_name FactionManager

var factions: Dictionary = {}

func load_factions(path: String = "res://data/factions/factions.json") -> bool:
	factions.clear()
	var data: Variant = ResourceManager.load_json_data(path)
	if typeof(data) != TYPE_ARRAY:
		return false
	for f in (data as Array):
		var fid := int(f.get("id", -1))
		if fid >= 0 and not factions.has(fid):
			factions[fid] = f
	return factions.size() > 0

func get_relation(f1: int, f2: int) -> int:
	var d: Dictionary = factions.get(f1, {})
	var rels: Dictionary = d.get("relations", {})
	return int(rels.get(str(f2), 0))

func set_relation(f1: int, f2: int, val: int) -> void:
	if factions.has(f1):
		factions[f1]["relations"][str(f2)] = clampi(val, -100, 100)
	if factions.has(f2):
		factions[f2]["relations"][str(f1)] = clampi(val, -100, 100)
