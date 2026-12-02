extends Node
class_name EquipmentManager

var items: Dictionary = {}

func load_equipment(path: String = "res://data/units/goods.json") -> bool:
	items.clear()
	var data: Variant = ResourceManager.load_json_data(path)
	if typeof(data) != TYPE_ARRAY:
		return false
	for item in (data as Array):
		var iid := int(item.get("id", -1))
		if iid >= 0 and not items.has(iid):
			items[iid] = item
	return items.size() > 0

func get_weapon_name_for_general(g: General) -> String:
	if g == null:
		return "制式长剑"
	match g.general_name:
		"吕布": return "方天画戟"
		"关羽": return "青龙偃月刀"
		"张飞": return "丈八蛇矛"
		"曹操": return "倚天剑"
		"刘备": return "双股剑"
		"诸葛亮": return "白羽扇"
		"董卓": return "七星宝刀"
	match g.arms_type:
		0: return "制式长矛"
		1: return "制式环首刀"
		2: return "制式铁胎弓"
		3: return "制式短戟"
		4: return "精钢长枪"
		5: return "木柄羽扇"
	return "制式长剑"

func has_red_hare(g: General) -> bool:
	return g != null and g.general_name == "吕布"
