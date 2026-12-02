extends Node
class_name BattleAI

## 敌军状态机 AI (IDLE -> MARCHING -> ENGAGING -> ROUTED)

enum AIState {
	IDLE,
	MARCHING,
	ENGAGING,
	ROUTED
}

func evaluate_unit(unit_idx: int, unit_pos: Vector2i, target_pos: Vector2i, morale: int) -> AIState:
	if morale <= 15:
		return AIState.ROUTED
	var dist := absi(unit_pos.x - target_pos.x) + absi(unit_pos.y - target_pos.y)
	if dist <= 1:
		return AIState.ENGAGING
	if dist <= 12:
		return AIState.MARCHING
	return AIState.IDLE
