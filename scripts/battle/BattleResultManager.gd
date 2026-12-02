extends Node
class_name BattleResultManager

## P4: 战斗胜负判定、撤退与战后回写战略世界

static func evaluate_outcome(units: Array[UnitBase], bout: int, max_bout: int) -> int:
	var atk_alive := false
	var def_alive := false
	for u in units:
		if u.active_in_pool and u.data.hp > 0:
			if u.data.faction_id == 1:
				atk_alive = true
			else:
				def_alive = true
	if not def_alive:
		return 1 # 攻方胜利
	if not atk_alive or bout >= max_bout:
		return 2 # 守方胜利
	return 0     # 继续战斗

static func settle_and_return(result: int, remaining_arms: int, final_morale: int) -> Dictionary:
	var summary := ArmyManager.apply_battle_result(result, remaining_arms, final_morale)
	SceneManager.goto_scene("world")
	return summary
