extends RefCounted
class_name BattleAutoTactics

const ULTIMATE_AOE_RADIUS_2 := [CombatSystem.UltId.ZHOUYU, CombatSystem.UltId.LUXUN]
const ULTIMATE_AOE_RADIUS_1 := [
	CombatSystem.UltId.LVBU,
	CombatSystem.UltId.ZHANGFEI,
	CombatSystem.UltId.ZHUGELIANG,
	CombatSystem.UltId.ARCHER_GENERIC,
	CombatSystem.UltId.SIMAYI,
]
const LEGAL_OFFENSE_ACTIONS := [
	CombatSystem.Action.ATTACK,
	CombatSystem.Action.FIRE,
	CombatSystem.Action.WATER,
	CombatSystem.Action.ROCK,
	CombatSystem.Action.CHAOS,
	CombatSystem.Action.HOLD,
]
const AUTO_OFFENSE_ACTIONS := [
	CombatSystem.Action.ATTACK,
	CombatSystem.Action.FIRE,
	CombatSystem.Action.WATER,
	CombatSystem.Action.ROCK,
	CombatSystem.Action.CHAOS,
]

static func has_legal_action(idx: int, selected_unit: int, units: Array[Dictionary], first_enemy: int, selected_routes: Dictionary) -> bool:
	var bridge := GameManager.bridge
	if bridge.battle_can_hit_gate(idx):
		return true
	for target in range(first_enemy, units.size()):
		for action in LEGAL_OFFENSE_ACTIONS:
			if bridge.battle_can_target_skill(idx, target, action):
				return true
	for ally in range(first_enemy):
		if bridge.battle_can_target_skill(idx, ally, CombatSystem.Action.HEAL):
			return true
	if not units[idx].can_move:
		return false
	if idx == selected_unit:
		return not selected_routes.is_empty()
	var pos: Vector2i = units[idx].grid_pos
	for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx := pos.x + step.x
		var ny := pos.y + step.y
		if nx >= 0 and nx < BattleMap.MAP_W and ny >= 0 and ny < BattleMap.MAP_H and not bridge.battle_path(idx, nx, ny).is_empty():
			return true
	return false

static func can_ultimate_target(caster: int, enemy: int, units: Array[Dictionary], ult_id: int) -> bool:
	if enemy < 0 or enemy >= units.size() or int(units[enemy].arms) <= 0:
		return false
	if GameManager.bridge.battle_can_target_skill(caster, enemy, CombatSystem.Action.FIRE):
		return true
	if ult_id == CombatSystem.UltId.HUANGZHONG:
		var off: Vector2i = (units[caster].grid_pos - units[enemy].grid_pos).abs()
		return (off.x + off.y) <= 4
	return false

static func pick_best_ultimate_target(caster: int, units: Array[Dictionary], first_enemy: int, ult_id: int) -> int:
	var best := -1
	var best_score := -1
	var aoe_rad := 2 if ult_id in ULTIMATE_AOE_RADIUS_2 else (1 if ult_id in ULTIMATE_AOE_RADIUS_1 else 0)
	for enemy in range(first_enemy, units.size()):
		if not can_ultimate_target(caster, enemy, units, ult_id):
			continue
		var score := 100 + maxi(0, 300 - int(units[enemy].arms) / 2)
		if aoe_rad > 0:
			for other in range(first_enemy, units.size()):
				if other != enemy and int(units[other].arms) > 0:
					var d: int = absi(units[other].grid_pos.x - units[enemy].grid_pos.x) + absi(units[other].grid_pos.y - units[enemy].grid_pos.y)
					if d <= aoe_rad:
						score += 180
		if score > best_score:
			best_score = score
			best = enemy
	return best

static func pick_heal_target(caster: int, units: Array[Dictionary], attacker_count: int) -> int:
	var bridge := GameManager.bridge
	var heal_target := -1
	var lowest_ratio := 0.55
	for ally in range(attacker_count):
		if int(units[ally].arms) > 0 and bridge.battle_can_target_skill(caster, ally, CombatSystem.Action.HEAL):
			var open_a := maxi(1, int(units[ally].get("opening_arms", units[ally].arms)))
			var ratio := float(units[ally].arms) / float(open_a)
			if ratio < lowest_ratio:
				lowest_ratio = ratio
				heal_target = ally
	return heal_target

static func pick_attack_plan(caster: int, units: Array[Dictionary], attacker_count: int, terrain: PackedInt32Array, silenced: bool) -> Dictionary:
	var bridge := GameManager.bridge
	var best_target := -1
	var best_action := CombatSystem.Action.ATTACK
	var best_score := -1
	var actions_to_try: Array = [CombatSystem.Action.ATTACK] if silenced else AUTO_OFFENSE_ACTIONS
	for action in actions_to_try:
		for enemy in range(attacker_count, units.size()):
			if int(units[enemy].arms) <= 0 or not bridge.battle_can_target_skill(caster, enemy, action):
				continue
			var e_pos: Vector2i = units[enemy].grid_pos
			var tile_k := terrain[e_pos.y * BattleMap.MAP_W + e_pos.x]
			var e_arms := int(units[enemy].arms)
			var score := maxi(10, 400 - e_arms / 3)
			if action == CombatSystem.Action.ATTACK:
				score += 45
			elif (action == CombatSystem.Action.WATER and tile_k == BattleMap.RIVER) \
					or (action == CombatSystem.Action.ROCK and tile_k == BattleMap.HILL) \
					or (action == CombatSystem.Action.FIRE and tile_k == BattleMap.WOODS):
				score += 95
			elif action == CombatSystem.Action.CHAOS:
				score = 260 + e_arms / 6 if e_arms >= 180 and not bool(units[enemy].get("chaos", false)) else 0
			if score > best_score:
				best_score = score
				best_target = enemy
				best_action = action
	return {"target": best_target, "action": best_action}

static func pick_advance_tile(caster: int, units: Array[Dictionary], attacker_count: int, gate: Dictionary, routes: Dictionary) -> Vector2i:
	var goal_pos := Vector2i(-1, -1)
	if not gate.is_empty() and int(gate.hp) > 0:
		goal_pos = gate.grid_pos - Vector2i(1, 0)
	else:
		var best_dist := 999
		for enemy in range(attacker_count, units.size()):
			if int(units[enemy].arms) > 0:
				var d: int = absi(units[enemy].grid_pos.x - units[caster].grid_pos.x) + absi(units[enemy].grid_pos.y - units[caster].grid_pos.y)
				if d < best_dist:
					best_dist = d
					goal_pos = units[enemy].grid_pos
	if goal_pos.x < 0:
		return Vector2i(-1, -1)
	var best_tile := Vector2i(-1, -1)
	var best_step_dist := 999
	for tile: Vector2i in routes:
		var d := absi(tile.x - goal_pos.x) + absi(tile.y - goal_pos.y)
		if d < best_step_dist:
			best_step_dist = d
			best_tile = tile
	return best_tile
