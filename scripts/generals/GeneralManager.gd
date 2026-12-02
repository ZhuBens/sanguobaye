extends Node
class_name GeneralManager

var generals: Dictionary = {} # id -> General

func load_from_json(path: String = "res://data/generals/generals.json", period_key: String = "period_1") -> Dictionary:
	generals.clear()
	var root: Variant = ResourceManager.load_json_data(path, false)
	if typeof(root) != TYPE_DICTIONARY or not (root as Dictionary).has(period_key):
		return {"ok": false, "error": "Missing period %s" % period_key}

	var list: Array = (root as Dictionary)[period_key].get("generals", [])
	for item in list:
		var gid := int(item.get("id", -1))
		if gid < 0 or generals.has(gid):
			return {"ok": false, "error": "Duplicate or invalid general ID: %d" % gid}
		var g := General.new()
		g.id = gid
		g.general_name = String(item.get("name", ""))
		g.faction_id = int(item.get("belong", 0))
		g.level = int(item.get("level", 1))
		g.experience = int(item.get("experience", 0))
		g.force = int(item.get("force", 50))
		g.iq = int(item.get("iq", 50))
		g.command = int((g.force + g.iq) / 2)
		g.politics = g.iq
		g.charm = mini(100, int(g.iq * 0.6 + g.level * 2))
		g.devotion = int(item.get("devotion", 80))
		g.arms_type = int(item.get("arms_type", 1))
		g.arms = int(item.get("arms", 100))
		generals[gid] = g
	return {"ok": true, "count": generals.size()}

func get_general(gid: int) -> General:
	return generals.get(gid, null)
