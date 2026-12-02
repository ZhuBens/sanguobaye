extends Node
class_name SkillManager

var skills: Dictionary = {}

func load_skills(path: String = "res://data/skills/skills.json") -> bool:
	skills.clear()
	var data: Variant = ResourceManager.load_json_data(path)
	if typeof(data) != TYPE_ARRAY:
		return false
	for item in (data as Array):
		var sid := int(item.get("id", -1))
		if sid >= 0 and not skills.has(sid):
			skills[sid] = item
	return skills.size() > 0

func get_skill(sid: int) -> Dictionary:
	return skills.get(sid, {})
