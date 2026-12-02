extends Node
class_name FactionAI

## P7: 势力战略 AI (简单/普通/困难难度 — 通过决策深度与风险评估而非作弊资源)

enum Difficulty { EASY = 0, NORMAL = 1, HARD = 2 }

@export var difficulty: Difficulty = Difficulty.NORMAL

func evaluate_faction_turn(faction_id: int, cities: Array[Dictionary], actor_id: int) -> Array[String]:
	var actions: Array[String] = []
	for c in cities:
		if int(c.get("belong", 0)) != faction_id:
			continue
		var cid := int(c.get("id", 0))
		var money := int(c.get("money", 0))
		var arms := int(c.get("mothball_arms", 0))

		if money < 40:
			actions.append(InteriorSystem.run_auto_interior(cid, actor_id, InteriorSystem.AutoPolicy.COMMERCE))
		elif arms < 600:
			actions.append(InteriorSystem.run_auto_interior(cid, actor_id, InteriorSystem.AutoPolicy.MILITARY))
		elif difficulty == Difficulty.HARD and arms >= 1200:
			actions.append("prepare_offensive")
		else:
			actions.append(InteriorSystem.run_auto_interior(cid, actor_id, InteriorSystem.AutoPolicy.BALANCED))
	return actions
