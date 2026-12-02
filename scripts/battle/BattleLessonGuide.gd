extends RefCounted
class_name BattleLessonGuide

static func refresh(manager: BattleManager, units: Array[Dictionary], routes: Dictionary, targets: Array[int], first_enemy: int) -> void:
	var tutorial := GameManager.tutorial
	var empty := Vector2i(-1, -1)
	manager.battle_map.recommend_move(empty)
	if not manager.busy and manager.combat_action == CombatSystem.Action.HOLD:
		manager.battle_hud.lesson("", "")
		return
	if manager.defending:
		var hint := "城门可暂时阻挡敌军。门破后，注意城门格。"
		if int(manager.gate.get("hp", 0)) == 0:
			hint = "守住城门，击退敌军，或撑到回合结束。"
		manager.battle_hud.lesson("守城", hint if not manager.busy else "")
		return
	if not tutorial.enabled:
		manager.battle_hud.lesson("", "")
		return
	if not manager.gate.is_empty() and int(manager.gate.hp) > 0:
		_show_siege_lesson(manager, routes)
		return
	if not manager.busy and not manager.gate.is_empty() and manager.selected_unit >= 0 and targets.is_empty():
		var gate_pos: Vector2i = manager.gate.grid_pos
		var unit_pos: Vector2i = units[manager.selected_unit].grid_pos
		if unit_pos.x < gate_pos.x and routes.has(gate_pos):
			manager.battle_map.recommend_move(gate_pos)
			manager.battle_hud.lesson("攻城 · 入城", "点铜色菱形的城门格入城，两侧城墙仍不能通过。")
			return
	if manager.busy:
		manager.battle_hud.lesson("新手 4 / 4 · 守军行动" if manager.enemy_phase else "新手 4 / 4 · 指令执行中", "")
		return
	var enemies_alive := false
	for idx in range(first_enemy, units.size()):
		enemies_alive = enemies_alive or int(units[idx].arms) > 0
	if not enemies_alive:
		manager.battle_hud.lesson("新手 4 / 4 · 结算胜利", "守军已退。点「结算胜利」接管城池。", "end")
		return
	if manager.selected_unit < 0:
		manager.battle_hud.lesson("新手 4 / 4 · 选择武将", "点一名己方武将，查看可移动的青格。")
		return
	var unit := units[manager.selected_unit]
	if not unit.can_act:
		var other_ready := false
		for idx in range(first_enemy):
			other_ready = other_ready or bool(units[idx].can_act)
		var hint := "可点另一位武将继续，或结束我方行动。" if other_ready else "我军已行动。结束我方行动，让守军行动。"
		manager.battle_hud.lesson("新手 4 / 4 · 交给守军", hint, "end")
	elif not targets.is_empty():
		manager.battle_hud.lesson("新手 4 / 4 · 攻击守军", "点带铜色角标的敌军进攻。攻击后本队本回合结束。")
	else:
		for idx in range(first_enemy, units.size()):
			if GameManager.bridge.battle_can_target(manager.selected_unit, idx, true):
				manager.battle_hud.lesson("新手 4 / 4 · 切换火攻", "点「火攻」，三格内可打带角标的敌军。", "fire")
				return
		var recommended := tutorial.recommended_position(routes, units, first_enemy)
		if recommended != empty:
			manager.battle_map.recommend_move(recommended)
			manager.battle_hud.lesson("新手 4 / 4 · 接近守军", "%s已选中。点带铜色菱形的青格接近守军。" % unit.name)
		else:
			manager.battle_hud.lesson("新手 4 / 4 · 等待下一回合", "本队够不到守军。可换武将，或结束我方行动。", "end")

static func _show_siege_lesson(manager: BattleManager, routes: Dictionary) -> void:
	if manager.busy:
		manager.battle_hud.lesson("攻城 · 守军行动" if manager.enemy_phase else "攻城 · 指令执行中", "")
		return
	if manager.battle_map.gate_targetable:
		manager.battle_hud.lesson("攻城 · 冲击城门", "点击门板撞门，会用掉本队的进攻机会。")
		return
	if manager.selected_unit >= 0 and int(manager.battle_map.units[manager.selected_unit].arms_type) == 2:
		for idx in range(manager.battle_map.attacker_count):
			var ally := manager.battle_map.units[idx]
			if int(ally.arms) > 0 and int(ally.arms_type) != 2:
				manager.battle_hud.lesson("攻城 · 选择近战", "弓兵负责远射。先切换步兵或骑兵撞门，再跟进入城。")
				return
	var approach: Vector2i = manager.gate.grid_pos - Vector2i(1, 0)
	var next := Vector2i(-1, -1)
	var best := 999
	for tile: Vector2i in routes:
		var distance := absi(tile.x - approach.x) + absi(tile.y - approach.y)
		if distance < best:
			best = distance
			next = tile
	if next.x >= 0 and manager.selected_unit >= 0 and manager.battle_map.units[manager.selected_unit].grid_pos != approach:
		manager.battle_map.recommend_move(next)
		manager.battle_hud.lesson("攻城 · 接近城门", "点铜色菱形格前进。城墙封住两侧，要从正门攻入。")
	else:
		manager.battle_hud.lesson("攻城 · 整顿部队", "本队暂不能撞门。可换武将，或结束我方行动。", "end")
