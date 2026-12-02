extends Node2D
class_name BattleManager

@onready var battle_map: BattleMap = $BattleMap
@onready var battle_hud: BattleHUD = $BattleHUD

var combat := CombatSystem.new()
var selected_unit := 0
var combat_action: int = CombatSystem.Action.ATTACK
var busy := false
var enemy_phase := false
var gate: Dictionary = {}
var defending := false
var ready_units: Array[int] = []
var pending_touch_action := ""
var auto_battle := false
var fast_speed := false
var auto_running := false
var chaotic_units: Dictionary = {}

func _ready() -> void:
	var bridge := GameManager.bridge
	if bridge == null:
		return
	GameAudio.play_bgm(&"battle")
	if bridge.get_city_count() == 0 and GameManager.start_new_game():
		GameManager.select_city(8)
		bridge.start_battle(8, 14, GameManager.selected_actor)
	var info: Dictionary = bridge.get_battle_info()
	defending = bool(info.get("player_defends", false))
	for y in range(BattleMap.MAP_H):
		for x in range(BattleMap.MAP_W):
			battle_map.terrain.append(bridge.get_battle_tile(x, y))

	add_child(combat)
	var dispatch := ArmyManager.active_dispatch
	var base_morale := dispatch.morale if dispatch != null else 80
	var start_rage := 40
	var relic_bonus: int = GameManager.relic_morale_bonus()
	if relic_bonus > 0:
		start_rage += mini(25, GameManager.captured_relics.size() * 5)
	var f_trait := WastelandEvents.faction_trait(GameManager.faction_name())
	base_morale += int(f_trait.get("morale_bonus", 0))
	start_rage += int(f_trait.get("rage_bonus", 0))
	var opening_bonuses: PackedStringArray = []
	var src_spec: int = GameManager.city_specialty_for(int(info.attacker_city))
	if defending and src_spec == GameManager.CitySpecialty.FORTRESS:
		base_morale += 15
		start_rage += 35
		opening_bonuses.append("【前线堡垒】守城士气 +15、开局战意 +35")
	elif not defending and src_spec == GameManager.CitySpecialty.ARMORY:
		start_rage += 20
		opening_bonuses.append("【重甲工坊】出征开局战意 +20")
	var enemy_morale_penalty := 0
	var sab_tag: String = GameManager.consume_sabotage(int(info.defender_city)) if not defending else ""
	if sab_tag == "军心涣散":
		base_morale += 15
		start_rage += 35
		enemy_morale_penalty = 20
		opening_bonuses.append("【军心涣散】敌军士气 -20，我军士气 +15、战意 +35")
	elif sab_tag == "粮道受阻":
		start_rage += 20
		enemy_morale_penalty = 10
		bridge.exec_order(206, 0, 0, 35)
		opening_bonuses.append("【粮道受阻】敌城城门耐久开局 -35、士气 -10，我军战意 +20")
	elif not sab_tag.is_empty():
		base_morale += 15
		start_rage += 35
		enemy_morale_penalty = 15
		bridge.exec_order(206, 0, 0, 25)
		opening_bonuses.append("【%s】敌城城门耐久 -25、士气 -15，我军士气 +15、战意 +35" % sab_tag)
	combat.init_morale(info.unit_count, clampi(base_morale + relic_bonus, 0, 100), clampi(start_rage, 0, 100))
	if enemy_morale_penalty > 0:
		for e_idx in range(int(info.attacker_count), int(info.unit_count)):
			combat.unit_morale[e_idx] = maxi(20, combat.get_morale(e_idx) - enemy_morale_penalty)
	InputManager.action_select_single.connect(_on_select_single)
	InputManager.action_command_at.connect(_on_command_at)
	InputManager.action_cast_skill.connect(_on_cast_skill)
	InputManager.action_camera_pan.connect(_on_camera_pan)
	battle_map.terrain_hovered.connect(battle_hud.show_terrain)
	InputManager.action_camera_zoom.connect(_on_camera_zoom)
	TimeManager.pause_changed.connect(_on_pause_changed)
	var profile := battle_map.field_profile()
	var weather := _pick_weather(profile)
	battle_map.set_weather(weather)
	battle_hud.setup(info, _read_units(info.unit_count), profile)
	battle_hud.set_weather(weather)
	GameAudio.set_battle_intensity(0.0)
	GameAudio.play_ambience(&"rain" if weather == BattleMap.Weather.RAIN else (&"waterfront" if profile == &"waterfront" else &"battle"))
	var restored := GameManager.battle_ui
	if not restored.is_empty():
		selected_unit = clampi(int(restored.get("selected", 0)), -1, int(info.attacker_count) - 1)
		var legacy_action := CombatSystem.Action.FIRE if bool(restored.get("fire", false)) else CombatSystem.Action.ATTACK
		var saved_action := int(restored.get("action", legacy_action))
		if CombatSystem.is_valid_action(saved_action):
			combat_action = saved_action
		chaotic_units.clear()
		for k in restored.get("chaos", {}):
			chaotic_units[int(k)] = true
		for k in restored.get("rage", {}):
			combat.unit_rage[int(k)] = clampi(int(restored.rage[k]), 0, 100)
		for k in restored.get("morale", {}):
			combat.unit_morale[int(k)] = clampi(int(restored.morale[k]), 0, 100)
		if restored.has("ai_ult_mask"):
			bridge.exec_order(205, 0, 1, int(restored.get("ai_ult_mask", 0)))
		battle_hud.restore_log(restored.get("log", []))
	if GameManager.checkpoint_recovered:
		battle_hud.log_event("已从备份恢复战斗。")
		GameManager.checkpoint_recovered = false
	elif restored.is_empty():
		var ft := WastelandEvents.faction_trait(GameManager.faction_name())
		battle_hud.log_event("【%s】%s" % [ft.title, ft.desc])
		for b_note in opening_bonuses:
			battle_hud.log_event(b_note)
		battle_hud.log_event("敌军进犯。击退敌军，或撑到守城回合结束。" if defending else "两军已列阵。先选武将，再下达指令。")
	_refresh()
	if restored.is_empty():
		_play_opening_callouts.call_deferred()

func _read_units(count: int) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	for idx in range(count):
		var u: Dictionary = GameManager.bridge.get_battle_unit(idx)
		if chaotic_units.has(idx) and int(u.get("arms", 0)) > 0:
			u["chaos"] = true
		units.append(u)
	return units

func _refresh() -> void:
	_clear_touch_preview()
	var bridge := GameManager.bridge
	var info: Dictionary = bridge.get_battle_info()
	var units := _read_units(info.unit_count)
	battle_map.attacker_count = info.attacker_count
	if selected_unit >= units.size() or (selected_unit >= 0 and int(units[selected_unit].arms) == 0):
		selected_unit = -1
	if selected_unit < 0:
		for idx in range(info.attacker_count):
			if int(units[idx].arms) > 0:
				selected_unit = idx
				break
	if combat_action == CombatSystem.Action.ULTIMATE and (selected_unit < 0 or not combat.is_rage_ready(selected_unit) or not bool(units[selected_unit].can_act) or bool(units[selected_unit].get("silenced", false)) or bool(units[selected_unit].get("chaos", false))):
		combat_action = CombatSystem.Action.ATTACK
	var routes := {}
	var targets: Array[int] = []
	if not busy and selected_unit >= 0 and units[selected_unit].can_act:
		if units[selected_unit].can_move:
			for y in range(BattleMap.MAP_H):
				for x in range(BattleMap.MAP_W):
					var path: Array = bridge.battle_path(selected_unit, x, y)
					if not path.is_empty():
						routes[Vector2i(x, y)] = path
		if combat_action == CombatSystem.Action.ULTIMATE:
			var ult_id := int(CombatSystem.ultimate_info(units[selected_unit]).get("id", 11))
			for idx in range(info.attacker_count, units.size()):
				if _can_ultimate_target(selected_unit, idx, units, ult_id):
					targets.append(idx)
		elif CombatSystem.is_ally_skill(combat_action):
			for idx in range(info.attacker_count):
				if bridge.battle_can_target_skill(selected_unit, idx, combat_action):
					targets.append(idx)
		else:
			for idx in range(info.attacker_count, units.size()):
				if bridge.battle_can_target_skill(selected_unit, idx, combat_action):
					targets.append(idx)
	gate = bridge.get_battle_gate()
	battle_map.gate_tile = gate.get("grid_pos", Vector2i(-1, -1))
	battle_map.gate_integrity = float(gate.get("hp", 0)) / maxf(1.0, float(gate.get("max_hp", 1)))
	battle_map.gate_targetable = not busy and combat_action in [CombatSystem.Action.ATTACK, CombatSystem.Action.FIRE, CombatSystem.Action.ULTIMATE] and bridge.battle_can_hit_gate(selected_unit)
	if not gate.is_empty() and int(gate.hp) == 0:
		var tile: Vector2i = gate.grid_pos
		battle_map.terrain[tile.y * BattleMap.MAP_W + tile.x] = bridge.get_battle_tile(tile.x, tile.y)
	ready_units.clear()
	if not busy:
		for idx in range(info.attacker_count):
			if units[idx].can_act and _has_legal_action(idx, units, info.attacker_count, routes):
				ready_units.append(idx)
	battle_map.refresh_board(units, selected_unit, routes, targets)
	battle_hud.show_gate(gate)
	battle_hud.refresh(info, units, selected_unit, combat_action, busy, enemy_phase, not targets.is_empty())
	battle_hud.show_next_unit(units, _next_ready_unit())
	_refresh_lesson(units, routes, targets, info.attacker_count)

func _has_legal_action(idx: int, units: Array[Dictionary], first_enemy: int, selected_routes: Dictionary) -> bool:
	var bridge := GameManager.bridge
	if bridge.battle_can_hit_gate(idx):
		return true
	for target in range(first_enemy, units.size()):
		for action in [CombatSystem.Action.ATTACK, CombatSystem.Action.FIRE, CombatSystem.Action.WATER, CombatSystem.Action.ROCK, CombatSystem.Action.CHAOS, CombatSystem.Action.HOLD]:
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

func _refresh_lesson(units: Array[Dictionary], routes: Dictionary, targets: Array[int], first_enemy: int) -> void:
	var tutorial := GameManager.tutorial
	var empty := Vector2i(-1, -1)
	battle_map.recommend_move(empty)
	if not busy and combat_action == CombatSystem.Action.HOLD:
		battle_hud.lesson("", "")
		return
	if defending:
		var hint := "城门可暂时阻挡敌军。门破后，注意城门格。"
		if int(gate.get("hp", 0)) == 0:
			hint = "守住城门，击退敌军，或撑到回合结束。"
		battle_hud.lesson("守城", hint if not busy else "")
		return
	if not tutorial.enabled:
		battle_hud.lesson("", "")
		return
	if not gate.is_empty() and int(gate.hp) > 0:
		_show_siege_lesson(routes)
		return
	if not busy and not gate.is_empty() and selected_unit >= 0 and targets.is_empty():
		var gate_pos: Vector2i = gate.grid_pos
		var unit_pos: Vector2i = units[selected_unit].grid_pos
		if unit_pos.x < gate_pos.x and routes.has(gate_pos):
			battle_map.recommend_move(gate_pos)
			battle_hud.lesson("攻城 · 入城", "点铜色菱形的城门格入城，两侧城墙仍不能通过。")
			return
	if busy:
		battle_hud.lesson("新手 4 / 4 · 守军行动" if enemy_phase else "新手 4 / 4 · 指令执行中", "")
		return
	var enemies_alive := false
	for idx in range(first_enemy, units.size()):
		enemies_alive = enemies_alive or int(units[idx].arms) > 0
	if not enemies_alive:
		battle_hud.lesson("新手 4 / 4 · 结算胜利", "守军已退。点「结算胜利」接管城池。", "end")
		return
	if selected_unit < 0:
		battle_hud.lesson("新手 4 / 4 · 选择武将", "点一名己方武将，查看可移动的青格。")
		return
	var unit := units[selected_unit]
	if not unit.can_act:
		var other_ready := false
		for idx in range(first_enemy):
			other_ready = other_ready or bool(units[idx].can_act)
		var hint := "可点另一位武将继续，或结束我方行动。" if other_ready else "我军已行动。结束我方行动，让守军行动。"
		battle_hud.lesson("新手 4 / 4 · 交给守军", hint, "end")
	elif not targets.is_empty():
		battle_hud.lesson("新手 4 / 4 · 攻击守军", "点带铜色角标的敌军进攻。攻击后本队本回合结束。")
	else:
		for idx in range(first_enemy, units.size()):
			if GameManager.bridge.battle_can_target(selected_unit, idx, true):
				battle_hud.lesson("新手 4 / 4 · 切换火攻", "点「火攻」，三格内可打带角标的敌军。", "fire")
				return
		var recommended := tutorial.recommended_position(routes, units, first_enemy)
		if recommended != empty:
			battle_map.recommend_move(recommended)
			battle_hud.lesson("新手 4 / 4 · 接近守军", "%s已选中。点带铜色菱形的青格接近守军。" % unit.name)
		else:
			battle_hud.lesson("新手 4 / 4 · 等待下一回合", "本队够不到守军。可换武将，或结束我方行动。", "end")


func _show_siege_lesson(routes: Dictionary) -> void:
	if busy:
		battle_hud.lesson("攻城 · 守军行动" if enemy_phase else "攻城 · 指令执行中", "")
		return
	if battle_map.gate_targetable:
		battle_hud.lesson("攻城 · 冲击城门", "点击门板撞门，会用掉本队的进攻机会。")
		return
	if selected_unit >= 0 and int(battle_map.units[selected_unit].arms_type) == 2:
		for idx in range(battle_map.attacker_count):
			var ally := battle_map.units[idx]
			if int(ally.arms) > 0 and int(ally.arms_type) != 2:
				battle_hud.lesson("攻城 · 选择近战", "弓兵负责远射。先切换步兵或骑兵撞门，再跟进入城。")
				return
	var approach: Vector2i = gate.grid_pos - Vector2i(1, 0)
	var next := Vector2i(-1, -1)
	var best := 999
	for tile: Vector2i in routes:
		var distance := absi(tile.x - approach.x) + absi(tile.y - approach.y)
		if distance < best:
			best = distance
			next = tile
	if next.x >= 0 and selected_unit >= 0 and battle_map.units[selected_unit].grid_pos != approach:
		battle_map.recommend_move(next)
		battle_hud.lesson("攻城 · 接近城门", "点铜色菱形格前进。城墙封住两侧，要从正门攻入。")
	else:
		battle_hud.lesson("攻城 · 整顿部队", "本队暂不能撞门。可换武将，或结束我方行动。", "end")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		if battle_hud.end_bout_prompt.visible:
			return
		get_viewport().set_input_as_handled()
		if select_next_ready_unit():
			return
		for offset in range(1, battle_map.attacker_count + 1):
			var idx := (selected_unit + offset) % battle_map.attacker_count
			if int(battle_map.units[idx].arms) > 0:
				select_unit(idx)
				break

func _next_ready_unit() -> int:
	for offset in range(1, battle_map.attacker_count):
		var idx := (selected_unit + offset) % battle_map.attacker_count
		if ready_units.has(idx):
			return idx
	return -1

func select_next_ready_unit() -> bool:
	var idx := _next_ready_unit()
	if busy or idx < 0:
		return false
	select_unit(idx)
	return true

func select_unit(idx: int) -> void:
	if busy or idx < 0 or idx >= battle_map.attacker_count or int(battle_map.units[idx].arms) == 0:
		return
	selected_unit = idx
	_refresh()

func _on_select_single(screen_pos: Vector2) -> void:
	if busy:
		return
	var unit := battle_map.find_unit(screen_pos)
	if unit >= 0 and unit < battle_map.attacker_count:
		if CombatSystem.is_ally_skill(combat_action) and selected_unit >= 0 \
				and GameManager.bridge.battle_can_target_skill(selected_unit, unit, combat_action):
			_on_command_at(screen_pos)
		else:
			select_unit(unit)
	else:
		_on_command_at(screen_pos)

func _on_command_at(screen_pos: Vector2) -> void:
	if busy or selected_unit < 0:
		return
	var grid := battle_map.command_tile(screen_pos)
	if not gate.is_empty() and int(gate.hp) > 0 and grid == gate.grid_pos:
		if combat_action == CombatSystem.Action.ULTIMATE:
			if not GameManager.bridge.battle_can_hit_gate(selected_unit):
				battle_hud.guide("请先移动至城门正前方，再释放战法猛攻城门。")
			elif _approve_touch("ult_gate", grid, "再点一次城门，确认释放战法猛攻。"):
				cast_ultimate(-1, true)
		elif combat_action not in [CombatSystem.Action.ATTACK, CombatSystem.Action.FIRE]:
			battle_hud.guide("%s只对部队生效。切换普攻可撞门。" % CombatSystem.SKILL_NAMES.get(combat_action, "当前计谋"))
		elif not GameManager.bridge.battle_can_hit_gate(selected_unit) or _approve_touch("gate", grid, "再点一次城门，确认撞门。"):
			_hit_gate()
		return
	var unit := battle_map.find_unit(screen_pos)
	if CombatSystem.is_ally_skill(combat_action) and unit >= 0 and unit < battle_map.attacker_count:
		var legal: bool = GameManager.bridge.battle_can_target_skill(selected_unit, unit, combat_action)
		if not legal or _approve_touch("heal_%d" % unit, battle_map.units[unit].grid_pos, "再点一次己方部队，确认治疗。"):
			_attack_target(unit)
	elif unit >= battle_map.attacker_count:
		if CombatSystem.is_ally_skill(combat_action):
			battle_hud.guide("治疗只能对己方伤兵释放。")
			return
		if combat_action == CombatSystem.Action.ULTIMATE:
			var ult_id := int(CombatSystem.ultimate_info(battle_map.units[selected_unit]).get("id", 11))
			var legal_ult := _can_ultimate_target(selected_unit, unit, battle_map.units, ult_id)
			if not legal_ult:
				battle_hud.guide("目标超出战法射程或被城墙阻挡。")
			elif _approve_touch("ult_%d" % unit, battle_map.units[unit].grid_pos, "再点一次目标，确认释放名将战法。"):
				cast_ultimate(unit, false)
			return
		var legal: bool = GameManager.bridge.battle_can_target_skill(selected_unit, unit, combat_action)
		if not legal or _approve_touch("enemy_%d" % unit, battle_map.units[unit].grid_pos, "再点一次目标，确认进攻。"):
			_attack_target(unit)
	elif unit >= 0:
		if InputManager.touch_mode:
			select_unit(unit)
	else:
		if grid.x >= 0 and grid.x < BattleMap.MAP_W and grid.y >= 0 and grid.y < BattleMap.MAP_H:
			if battle_map.terrain[grid.y * BattleMap.MAP_W + grid.x] == BattleMap.WALL:
				battle_hud.guide("城墙不可通行，请从城门格通过。")
			elif not battle_map.routes.has(grid) or _approve_touch("move_%s" % str(grid), grid,
					"路线 %d 格。再点一次同一格，确认移动。" % battle_map.routes[grid].size()):
				_move_unit(grid)

func _approve_touch(key: String, grid: Vector2i, hint: String) -> bool:
	if not InputManager.touch_mode:
		return true
	if not SettingsManager.touch_confirmation or pending_touch_action == key:
		_clear_touch_preview()
		if SettingsManager.mobile_haptics and OS.has_feature("android"):
			Input.vibrate_handheld(18)
		return true
	pending_touch_action = key
	battle_map.preview_touch(grid)
	battle_hud.guide(hint)
	return false

func _clear_touch_preview() -> void:
	if not pending_touch_action.is_empty():
		pending_touch_action = ""
		battle_map.preview_touch(Vector2i(-1, -1))

func _hit_gate() -> void:
	var bridge := GameManager.bridge
	var damage: int = bridge.battle_hit_gate(selected_unit)
	if damage == 0:
		battle_hud.guide("选一队尚未进攻的武将，移到城门正前方再点击门板。")
		return
	combat.add_rage(selected_unit, 35)
	busy = true
	battle_hud.lock_commands()
	var target: Vector2i = gate.grid_pos
	var impact := battle_map.iso_to_screen(target.x, target.y)
	var gate_after: Dictionary = bridge.get_battle_gate()
	await _play_gate_hit(selected_unit, impact, damage, gate_after)
	var opened := int(gate_after.hp) <= 0
	if opened:
		GameAudio.set_battle_intensity(1.0)
		GameAudio.play_sfx(&"war_cry", -2.0)
	battle_hud.log_event("城门已破。沿城门格入城。" if opened else "攻城命中，城门耐久减少 %d。" % damage)
	busy = false
	_refresh()
	if opened:
		battle_hud.guide("城门已破。下回合移入城门格，或换一队仍可移动的武将。")
	save_checkpoint()

func _move_unit(grid: Vector2i) -> void:
	var path: Array = battle_map.routes.get(grid, [])
	if path.is_empty():
		battle_hud.guide("选中青色格才能移动。" if battle_map.units[selected_unit].can_move else "本队已用完移动机会。")
		return
	if not GameManager.bridge.battle_move(selected_unit, grid.x, grid.y):
		_refresh()
		return
	var commander: String = battle_map.units[selected_unit].name
	busy = true
	battle_hud.lock_commands()
	battle_map.recommend_move(Vector2i(-1, -1))
	battle_map.confirm_destination(grid)
	await battle_map.walk_piece(selected_unit, path)
	battle_hud.log_event("%s移动了 %d 格。" % [commander, path.size()])
	busy = false
	_refresh()
	save_checkpoint()

func _attack_target(target: int) -> void:
	var bridge := GameManager.bridge
	var attacker := battle_map.units[selected_unit]
	if not attacker.can_act:
		battle_hud.guide("本队已完成进攻。切换武将，或结束我方行动。")
		return
	var target_unit := battle_map.units[target]
	if not bridge.battle_can_target_skill(selected_unit, target, combat_action):
		var reach := int(attacker.attack_range) if combat_action == CombatSystem.Action.ATTACK else 3
		var offset: Vector2i = (attacker.grid_pos - target_unit.grid_pos).abs()
		var distance := maxi(offset.x, offset.y) if reach == 1 else offset.x + offset.y
		if distance > reach:
			battle_hud.guide("目标超出 %d 格指令范围。" % reach)
		elif combat_action != CombatSystem.Action.ATTACK and attacker.silenced:
			battle_hud.guide("该部队被禁咒，当前无法施计。")
		elif combat_action == CombatSystem.Action.HEAL:
			battle_hud.guide("该己方部队兵力已满，无需治疗。")
		elif combat_action == CombatSystem.Action.HOLD and target_unit.held:
			battle_hud.guide("该敌军本回合已被定身。")
		elif combat_action == CombatSystem.Action.CHAOS and bool(target_unit.get("chaos", false)):
			battle_hud.guide("该敌军本回合已陷入混乱。")
		else:
			battle_hud.guide("城墙挡住了攻击路线。")
		return
	busy = true
	battle_hud.lock_commands()
	var attack := combat.execute_attack(selected_unit, target, combat_action)
	var after: Dictionary = bridge.get_battle_unit(target)
	var damage := int(attack.damage)
	if combat_action == CombatSystem.Action.HEAL:
		battle_hud.play_cutin(attacker, "治疗 · 军医援护", Color("#52f0a0"))
		var caster := battle_map.pieces[selected_unit]
		var ally := battle_map.pieces[target]
		if target != selected_unit:
			await caster.aim(ally.position)
		var healed := int(attack.get("healed", 0))
		CombatVfx.show_heal(battle_map, ally.position, healed)
		battle_hud.log_event("%s为%s治疗，恢复 %d 兵力。" % [attacker.name, after.name, healed])
	elif combat_action == CombatSystem.Action.HOLD:
		battle_hud.play_cutin(attacker, "定身 · 八卦锁阵", UITheme.JADE)
		var caster := battle_map.pieces[selected_unit]
		var defender := battle_map.pieces[target]
		await caster.aim(defender.position)
		CombatVfx.show_hold(battle_map, defender.position, attack.hit)
		var outcome := "定住%s，敌军本回合无法移动。" % after.name if attack.hit else "对%s的定身落空。" % after.name
		battle_hud.log_event(attacker.name + outcome)
	elif combat_action == CombatSystem.Action.CHAOS:
		battle_hud.play_cutin(attacker, "混乱 · 攻心离间", Color("#ff6b4a"))
		var caster := battle_map.pieces[selected_unit]
		var defender := battle_map.pieces[target]
		await caster.aim(defender.position)
		if attack.hit:
			chaotic_units[target] = true
		CombatVfx.show_chaos(battle_map, defender.position, attack.hit)
		var outcome := "使%s陷入混乱，本回合无法行动。" % after.name if attack.hit else "对%s的混乱落空。" % after.name
		battle_hud.log_event(attacker.name + outcome)
	elif combat_action == CombatSystem.Action.FIRE:
		battle_hud.play_cutin(attacker, "火攻 · 烈焰焚营", UITheme.EMBER)
		await _play_projectile(battle_map.pieces[selected_unit], battle_map.pieces[target], damage, int(after.arms), CombatSystem.Action.FIRE)
	elif combat_action == CombatSystem.Action.WATER:
		battle_hud.play_cutin(attacker, "水淹 · 决堤怒涛", Color("#45d8ff"))
		await _play_projectile(battle_map.pieces[selected_unit], battle_map.pieces[target], damage, int(after.arms), CombatSystem.Action.WATER)
	elif combat_action == CombatSystem.Action.ROCK:
		battle_hud.play_cutin(attacker, "落石 · 崩山碎石", Color("#d9a958"))
		await _play_projectile(battle_map.pieces[selected_unit], battle_map.pieces[target], damage, int(after.arms), CombatSystem.Action.ROCK)
	else:
		await _play_normal_attack(selected_unit, target, damage, int(attacker.attack_range) > 1, int(after.arms))
	if combat_action not in [CombatSystem.Action.HOLD, CombatSystem.Action.CHAOS, CombatSystem.Action.HEAL]:
		var action: String = CombatSystem.SKILL_NAMES.get(combat_action, "攻击") if combat_action != CombatSystem.Action.ATTACK else ("射击" if int(attacker.attack_range) > 1 else "攻击")
		if damage > 0:
			_log_hit(attacker.name, after, damage, action)
		else:
			battle_hud.log_event("%s的%s落空。" % [attacker.name, action])
	busy = false
	_refresh()
	save_checkpoint()

func _pick_weather(profile: StringName) -> int:
	var month: int = int(GameManager.bridge.get_month()) if GameManager.bridge != null else 4
	if profile == &"waterfront" and month in [4, 5, 6, 7, 8]:
		return BattleMap.Weather.RAIN
	if profile == &"pass" and month in [10, 11, 12, 1, 2]:
		return BattleMap.Weather.WIND
	return [BattleMap.Weather.SUNNY, BattleMap.Weather.CLOUDY, BattleMap.Weather.RAIN, BattleMap.Weather.WIND][month % 4]

func _play_opening_callouts() -> void:
	BattleCallouts.play_opening(self, battle_map)

func _maybe_low_hp_callout(piece: BattlePiece, remaining: int) -> void:
	BattleCallouts.maybe_low_hp(piece, remaining)

func _play_gate_hit(index: int, impact: Vector2, damage: int, gate_after: Dictionary) -> void:
	var piece := battle_map.pieces[index]
	var direction := impact - piece.position
	var integrity := float(gate_after.hp) / maxf(1.0, float(gate_after.max_hp))
	if integrity <= 0.0:
		battle_hud.play_cutin(piece.unit, "破门 · 攻克关隘", UITheme.BRASS)
		piece.say_callout(CombatSystem.hero_callout(str(piece.unit.get("name", "")), "crit"), UITheme.BRASS, 1.8)
	await piece.strike(impact, func():
		battle_map.animate_gate(impact, damage, integrity)
		battle_map.shake_impact(direction, 7.0 if integrity <= 0.0 else 3.5)
		battle_hud.show_gate(gate_after)
	, true)

func _play_normal_attack(attacker: int, target: int, damage: int, ranged: bool, remaining: int) -> void:
	var source := battle_map.pieces[attacker]
	var defender := battle_map.pieces[target]
	if ranged:
		await _play_projectile(source, defender, damage, remaining, CombatSystem.Action.ATTACK)
		_maybe_low_hp_callout(defender, remaining)
		return
	var finish := defender.position
	var direction := finish - source.position
	var heavy := damage > 0 and (remaining == 0 or float(damage) / (damage + remaining) >= 0.34)
	if heavy and attacker < battle_map.attacker_count:
		var arms_type := int(source.unit.get("arms_type", 1))
		var move_title := "铁骑冲锋 · 破阵" if arms_type == 0 else ("水师突袭 · 斩将" if arms_type == 3 else "重甲猛攻 · 斩将")
		battle_hud.play_cutin(source.unit, move_title, UITheme.BRASS)
		source.say_callout(CombatSystem.hero_callout(str(source.unit.get("name", "")), "crit"), UITheme.BRASS, 1.7)
		_camera_zoom_punch(0.06)
	var reactions: Array[Tween] = []
	await source.strike(finish, func():
		if damage > 0:
			var metal := int(defender.unit.attack_range) == 1 and not heavy
			CombatVfx.spawn_slash(battle_map, finish, direction, damage, metal, heavy)
			if heavy:
				battle_map.shake_impact(direction, 3.5)
			reactions.append(defender.react(remaining, direction))
		else:
			CombatVfx.spawn_damage_text(battle_map, finish, "落空", UITheme.PAPER)
	)
	if not reactions.is_empty() and reactions[0].is_running():
		await reactions[0].finished
	_maybe_low_hp_callout(defender, remaining)

func _play_projectile(source: BattlePiece, defender: BattlePiece, damage: int, remaining: int, kind: int) -> void:
	var direction := defender.position - source.position
	var is_skill := kind != CombatSystem.Action.ATTACK
	var offset := Vector2(0, -48 if is_skill else -42)
	await source.aim(defender.position, not is_skill)
	var reactions: Array[Tween] = []
	var contact := func():
		reactions.append(defender.react(remaining, direction))
		if is_skill:
			battle_map.shake_impact(direction, 3.6 if kind == CombatSystem.Action.ROCK else 3.0)
	var start := source.position + offset
	var finish := defender.position + offset
	var flight: Tween
	match kind:
		CombatSystem.Action.FIRE:
			flight = CombatVfx.spawn_fireball(battle_map, start, finish, damage, contact)
		CombatSystem.Action.WATER:
			flight = CombatVfx.spawn_water(battle_map, start, finish, damage, contact)
		CombatSystem.Action.ROCK:
			flight = CombatVfx.spawn_rock(battle_map, start, finish, damage, contact)
		_:
			flight = CombatVfx.spawn_arrow(battle_map, start, finish, damage, contact)
	await flight.finished
	if not reactions.is_empty() and reactions[0].is_running():
		await reactions[0].finished

func _log_hit(commander: String, target: Dictionary, damage: int, action: String) -> void:
	battle_hud.log_event("%s%s%s，损失 %d 兵力。%s" % [
		commander, action, target.name, damage, " 该部队溃退。" if int(target.arms) == 0 else ""
	])

func set_combat_action(action: int) -> void:
	if busy:
		return
	combat_action = action
	_refresh()

func end_bout() -> void:
	if busy or GameManager.bridge == null:
		return
	busy = true
	enemy_phase = true
	_refresh()
	var bridge := GameManager.bridge
	var before := GameManager.city_owners() if defending else PackedInt32Array()
	# Resolve and show each defender before advancing the native turn.
	while true:
		var gate_before := int(bridge.get_battle_gate().get("hp", 0))
		var ai_ult := [0]
		var ult_listener := func(tag: String, _a: int, b: int):
			if tag == "battle.ai_ultimate":
				ai_ult[0] = b
		EventBus.c_event_received.connect(ult_listener)
		var idx: int = bridge.battle_defender_step()
		EventBus.c_event_received.disconnect(ult_listener)
		if idx < 0:
			break
		await _show_defender_action(idx, gate_before, ai_ult[0])
		_refresh()
	var result: int = bridge.battle_end_bout()
	chaotic_units.clear()
	if result != 0:
		if defending:
			if result == 2:
				GameManager.record_rival_moves(before)
			await _show_result(result, "守城成功" if result == 1 else "城池失守")
		else:
			await _show_result(result, "攻城告捷" if result == 1 else "攻城失利")
		return
	enemy_phase = false
	busy = false
	_refresh()
	GameAudio.play_sfx(&"turn", -5.0)
	battle_hud.log_event("第 %d 回合开始。" % bridge.get_battle_info().bout_count)
	save_checkpoint()

func _show_defender_action(idx: int, gate_before: int, ai_ult_id := 0) -> void:
	var before := battle_map.units
	var after := _read_units(before.size())
	var commander: String = after[idx].name
	var walked: bool = after[idx].grid_pos != before[idx].grid_pos
	if walked:
		await battle_map.walk_piece(idx, [after[idx].grid_pos])
	if ai_ult_id > 0:
		var ult := CombatSystem.ultimate_by_id(ai_ult_id)
		GameAudio.play_sfx(&"war_cry", -2.0)
		battle_hud.play_cutin(after[idx], "★ 敌将战法 · " + str(ult.name), ult.color)
		battle_map.pieces[idx].say_callout(CombatSystem.hero_callout(commander, "ult"), ult.color, 2.0)
		_camera_zoom_punch(0.085)
		if ai_ult_id == 6:
			battle_map.set_weather(BattleMap.Weather.SUNNY)
			battle_hud.set_weather(BattleMap.Weather.SUNNY)
		var source := battle_map.pieces[idx]
		var vfx_mode := str(ult.get("vfx", "slash"))
		var total_dmg := 0
		for target in range(battle_map.attacker_count):
			var dmg := int(before[target].arms) - int(after[target].arms)
			var newly_held := not bool(before[target].get("held", false)) and bool(after[target].get("held", false))
			var newly_chaos := not bool(before[target].get("chaos", false)) and bool(after[target].get("chaos", false))
			if dmg > 0:
				total_dmg += dmg
				var defender := battle_map.pieces[target]
				if vfx_mode == "fire":
					await _play_projectile(source, defender, dmg, int(after[target].arms), CombatSystem.Action.FIRE)
				elif vfx_mode == "water":
					await _play_projectile(source, defender, dmg, int(after[target].arms), CombatSystem.Action.WATER)
				elif vfx_mode == "arrow":
					await _play_projectile(source, defender, dmg, int(after[target].arms), CombatSystem.Action.ATTACK)
				else:
					await _play_normal_attack(idx, target, dmg, false, int(after[target].arms))
			if newly_chaos:
				CombatVfx.show_chaos(battle_map, battle_map.pieces[target].position, true)
			elif newly_held:
				CombatVfx.show_hold(battle_map, battle_map.pieces[target].position, true)
		for ally in range(battle_map.attacker_count, after.size()):
			var healed := int(after[ally].arms) - int(before[ally].arms)
			if healed > 0:
				CombatVfx.show_heal(battle_map, battle_map.pieces[ally].position, healed)
		battle_hud.log_event("★ 敌将%s释放战法【%s】，对我军共造成 %d 点伤害！" % [commander, ult.name, total_dmg])
		return
	var gate_state: Dictionary = GameManager.bridge.get_battle_gate()
	var gate_after := int(gate_state.get("hp", 0))
	if gate_after < gate_before:
		var tile: Vector2i = gate_state.grid_pos
		var impact := battle_map.iso_to_screen(tile.x, tile.y)
		await _play_gate_hit(idx, impact, gate_before - gate_after, gate_state)
		battle_hud.log_event("%s撞击城门，耐久 −%d。%s" % [commander, gate_before - gate_after,
			"城门已破。" if gate_after == 0 else ""])
		return
	for ally in range(battle_map.attacker_count, after.size()):
		var healed := int(after[ally].arms) - int(before[ally].arms)
		if healed > 0:
			var caster := battle_map.pieces[idx]
			var ally_piece := battle_map.pieces[ally]
			if ally != idx:
				await caster.aim(ally_piece.position)
			CombatVfx.show_heal(battle_map, ally_piece.position, healed)
			battle_hud.log_event("%s施计为%s治疗，恢复 %d 兵力。" % [commander, after[ally].name, healed])
			return
	for target in range(battle_map.attacker_count):
		if not bool(before[target].get("held", false)) and bool(after[target].get("held", false)):
			var caster := battle_map.pieces[idx]
			var target_piece := battle_map.pieces[target]
			await caster.aim(target_piece.position)
			CombatVfx.show_hold(battle_map, target_piece.position, true)
			battle_hud.log_event("%s施放定身，定住了%s！" % [commander, after[target].name])
			return
		if not bool(before[target].get("chaos", false)) and bool(after[target].get("chaos", false)):
			var caster := battle_map.pieces[idx]
			var target_piece := battle_map.pieces[target]
			await caster.aim(target_piece.position)
			CombatVfx.show_chaos(battle_map, target_piece.position, true)
			battle_hud.log_event("%s施放混乱，%s陷入混乱！" % [commander, after[target].name])
			return
		var damage := int(before[target].arms) - int(after[target].arms)
		if damage <= 0:
			continue
		var reach := int(after[idx].attack_range)
		var offset: Vector2i = (after[idx].grid_pos - after[target].grid_pos).abs()
		var dist := maxi(offset.x, offset.y) if reach == 1 else offset.x + offset.y
		if dist > reach:
			var tile_kind := battle_map.terrain[after[target].grid_pos.y * BattleMap.MAP_W + after[target].grid_pos.x]
			var skill_kind := CombatSystem.Action.WATER if tile_kind == BattleMap.RIVER else (
				CombatSystem.Action.ROCK if tile_kind == BattleMap.HILL else CombatSystem.Action.FIRE
			)
			await _play_projectile(battle_map.pieces[idx], battle_map.pieces[target], damage, int(after[target].arms), skill_kind)
			_log_hit(commander, after[target], damage, CombatSystem.SKILL_NAMES.get(skill_kind, "计谋"))
			return
		var ranged := reach > 1
		await _play_normal_attack(idx, target, damage, ranged, int(after[target].arms))
		_log_hit(commander, after[target], damage, "射击" if ranged else "攻击")
		return
	battle_hud.log_event("%s向我方推进。" % commander if walked else "%s原地待命。" % commander)
	if not walked:
		await get_tree().create_timer(0.18, false).timeout

func retreat() -> void:
	if defending and not busy:
		var dialog := ConfirmationDialog.new()
		dialog.title = "弃城撤退"
		dialog.transient = true
		dialog.exclusive = true
		dialog.dialog_text = "撤退后，敌军将接管这座城。"
		dialog.ok_button_text = "确认弃城"
		dialog.cancel_button_text = "继续守城"
		dialog.dialog_autowrap = true
		dialog.theme = battle_hud.get_node("Interface").theme
		battle_hud.add_child(dialog)
		dialog.confirmed.connect(_resolve_retreat)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.canceled.connect(dialog.queue_free)
		UITheme.show_window(dialog, Vector2i(520, 170))
		return
	await _resolve_retreat()

func _resolve_retreat() -> void:
	var before := GameManager.city_owners() if defending else PackedInt32Array()
	if not busy and GameManager.bridge != null and GameManager.bridge.battle_retreat():
		if defending:
			GameManager.record_rival_moves(before)
		busy = true
		battle_hud.lock_commands()
		await _show_result(2, "弃城撤退" if defending else "已撤军")

func _show_result(result: int, message: String) -> void:
	GameAudio.set_battle_intensity(0.0)
	GameAudio.play_sfx(&"victory" if result == 1 else &"defeat", -1.0)
	if result == 1:
		GameAudio.play_sfx(&"victory_fanfare", -3.0)
		GameAudio.play_sfx(&"war_cry", -4.0)
	battle_hud.present_result(message, result == 1)
	battle_hud.guide("演练结束，返回首页。" if GameManager.training_battle else "正在清点部队，返回战略地图。")
	battle_hud.log_event(message)
	await get_tree().create_timer(0.72, false).timeout
	_return_to_world(result, message)

func _return_to_world(result: int, message: String) -> void:
	if GameManager.training_battle:
		GameManager.leave_training_battle()
		return
	InputManager.has_selection = false
	var remaining := 0
	var dispatch := ArmyManager.active_dispatch
	if dispatch != null:
		var commander: Dictionary = GameManager.bridge.get_person_info(dispatch.commander_id)
		remaining = int(commander.get("arms", 0))
	ArmyManager.apply_battle_result(result, remaining, combat.get_morale(0), message)
	GameManager.battle_ui.clear()
	GameManager.commit_strategy_action()
	SceneManager.goto_scene("world")


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	TimeManager.reset_pause()
	if InputManager.action_select_single.is_connected(_on_select_single):
		InputManager.action_select_single.disconnect(_on_select_single)
	if InputManager.action_command_at.is_connected(_on_command_at):
		InputManager.action_command_at.disconnect(_on_command_at)
	if InputManager.action_cast_skill.is_connected(_on_cast_skill):
		InputManager.action_cast_skill.disconnect(_on_cast_skill)
	if InputManager.action_camera_pan.is_connected(_on_camera_pan):
		InputManager.action_camera_pan.disconnect(_on_camera_pan)
	if InputManager.action_camera_zoom.is_connected(_on_camera_zoom):
		InputManager.action_camera_zoom.disconnect(_on_camera_zoom)
	if TimeManager.pause_changed.is_connected(_on_pause_changed):
		TimeManager.pause_changed.disconnect(_on_pause_changed)

func _on_cast_skill(idx: int) -> void:
	var actions := [
		CombatSystem.Action.ATTACK, CombatSystem.Action.FIRE, CombatSystem.Action.HOLD,
		CombatSystem.Action.WATER, CombatSystem.Action.ROCK, CombatSystem.Action.CHAOS, CombatSystem.Action.HEAL
	]
	if idx >= 0 and idx < actions.size():
		set_combat_action(actions[idx])

func _on_camera_pan(delta: Vector2) -> void:
	if is_instance_valid(battle_map):
		battle_map.pan_camera(delta)
		if InputManager.touch_mode:
			_clear_touch_preview()

func _on_camera_zoom(delta: float, pivot: Vector2) -> void:
	if is_instance_valid(battle_map):
		battle_map.zoom_camera(delta, pivot)
		if InputManager.touch_mode:
			_clear_touch_preview()

func _on_pause_changed(paused: bool) -> void:
	if not paused and auto_battle:
		_schedule_auto_step()

func toggle_battle_speed() -> bool:
	fast_speed = not fast_speed
	Engine.time_scale = 2.0 if fast_speed else 1.0
	battle_hud.log_event("战斗速度已切换为 %s。" % ("2× 加速" if fast_speed else "1× 标准"))
	return fast_speed

func set_auto_battle(enabled: bool) -> void:
	auto_battle = enabled
	battle_hud.sync_auto_button(enabled)
	if enabled:
		battle_hud.log_event("已开启自动托管，再次点击可随时接管。")
		_schedule_auto_step()
	else:
		battle_hud.log_event("已切回手动指挥。")

func _schedule_auto_step() -> void:
	if not auto_battle or auto_running or busy or enemy_phase or TimeManager.is_paused:
		return
	auto_running = true
	call_deferred("_run_auto_step")

func _run_auto_step() -> void:
	while auto_battle and is_inside_tree():
		if busy or enemy_phase or TimeManager.is_paused:
			break
		var bridge := GameManager.bridge
		if bridge == null:
			break
		var info: Dictionary = bridge.get_battle_info()
		var units := _read_units(info.unit_count)
		var acted := false
		for idx in range(info.attacker_count):
			if not auto_battle or busy or enemy_phase:
				break
			if int(units[idx].arms) <= 0 or not bool(units[idx].can_act):
				continue
			select_unit(idx)
			var silenced := bool(units[idx].get("silenced", false))
			if combat.is_rage_ready(idx) and not silenced:
				var ult_id := int(CombatSystem.ultimate_info(units[idx]).get("id", 11))
				var best_ult := _pick_best_ultimate_target(idx, units, info.attacker_count, ult_id)
				if best_ult >= 0:
					await cast_ultimate(best_ult, false)
					acted = true
					break
				if not gate.is_empty() and int(gate.hp) > 0 and bridge.battle_can_hit_gate(idx):
					await cast_ultimate(-1, true)
					acted = true
					break
			if not silenced:
				var heal_target := -1
				var lowest_ratio := 0.55
				for ally in range(info.attacker_count):
					if int(units[ally].arms) > 0 and bridge.battle_can_target_skill(idx, ally, CombatSystem.Action.HEAL):
						var open_a := maxi(1, int(units[ally].get("opening_arms", units[ally].arms)))
						var ratio := float(units[ally].arms) / float(open_a)
						if ratio < lowest_ratio:
							lowest_ratio = ratio
							heal_target = ally
				if heal_target >= 0:
					combat_action = CombatSystem.Action.HEAL
					await _attack_target(heal_target)
					acted = true
					break
			if not gate.is_empty() and int(gate.hp) > 0 and bridge.battle_can_hit_gate(idx):
				combat_action = CombatSystem.Action.ATTACK
				await _hit_gate()
				acted = true
				break
			var best_target := -1
			var best_action := CombatSystem.Action.ATTACK
			var best_score := -1
			var actions_to_try := [CombatSystem.Action.ATTACK] if silenced else [CombatSystem.Action.ATTACK, CombatSystem.Action.FIRE, CombatSystem.Action.WATER, CombatSystem.Action.ROCK, CombatSystem.Action.CHAOS]
			for action in actions_to_try:
				for enemy in range(info.attacker_count, units.size()):
					if int(units[enemy].arms) <= 0 or not bridge.battle_can_target_skill(idx, enemy, action):
						continue
					var e_pos: Vector2i = units[enemy].grid_pos
					var tile_k := battle_map.terrain[e_pos.y * BattleMap.MAP_W + e_pos.x]
					var e_arms := int(units[enemy].arms)
					var score := maxi(10, 400 - e_arms / 3)
					if action == CombatSystem.Action.ATTACK:
						score += 45
					elif (action == CombatSystem.Action.WATER and tile_k == BattleMap.RIVER) or (action == CombatSystem.Action.ROCK and tile_k == BattleMap.HILL) or (action == CombatSystem.Action.FIRE and tile_k == 3):
						score += 95
					elif action == CombatSystem.Action.CHAOS:
						score = 260 + e_arms / 6 if e_arms >= 180 and not bool(units[enemy].get("chaos", false)) else 0
					if score > best_score:
						best_score = score
						best_target = enemy
						best_action = action
			if best_target >= 0:
				combat_action = best_action
				await _attack_target(best_target)
				acted = true
				break
			if bool(units[idx].can_move) and not battle_map.routes.is_empty():
				var goal_pos := Vector2i(-1, -1)
				if not gate.is_empty() and int(gate.hp) > 0:
					goal_pos = gate.grid_pos - Vector2i(1, 0)
				else:
					var best_dist := 999
					for enemy in range(info.attacker_count, units.size()):
						if int(units[enemy].arms) > 0:
							var d: int = absi(units[enemy].grid_pos.x - units[idx].grid_pos.x) + absi(units[enemy].grid_pos.y - units[idx].grid_pos.y)
							if d < best_dist:
								best_dist = d
								goal_pos = units[enemy].grid_pos
				if goal_pos.x >= 0:
					var best_tile := Vector2i(-1, -1)
					var best_step_dist := 999
					for tile: Vector2i in battle_map.routes:
						var d := absi(tile.x - goal_pos.x) + absi(tile.y - goal_pos.y)
						if d < best_step_dist:
							best_step_dist = d
							best_tile = tile
					if best_tile.x >= 0:
						await _move_unit(best_tile)
						acted = true
						break
		if not auto_battle or not is_inside_tree():
			break
		if not acted:
			await end_bout()
			if not is_inside_tree() or busy:
				break
	auto_running = false

func _camera_zoom_punch(boost := 0.06) -> void:
	if SettingsManager.reduced_motion or battle_map == null or battle_map.camera == null:
		return
	var cam := battle_map.camera
	var base_z := cam.zoom
	var tw := create_tween()
	tw.tween_property(cam, "zoom", base_z * (1.0 + boost), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam, "zoom", base_z, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _can_ultimate_target(caster: int, enemy: int, units: Array[Dictionary], ult_id: int) -> bool:
	if enemy < 0 or enemy >= units.size() or int(units[enemy].arms) <= 0:
		return false
	if GameManager.bridge.battle_can_target_skill(caster, enemy, CombatSystem.Action.FIRE):
		return true
	if ult_id == 22:
		var off: Vector2i = (units[caster].grid_pos - units[enemy].grid_pos).abs()
		return (off.x + off.y) <= 4
	return false

func _pick_best_ultimate_target(caster: int, units: Array[Dictionary], first_enemy: int, ult_id: int) -> int:
	var best := -1
	var best_score := -1
	var aoe_rad := 2 if ult_id in [7, 25] else (1 if ult_id in [1, 3, 6, 13, 21] else 0)
	for enemy in range(first_enemy, units.size()):
		if not _can_ultimate_target(caster, enemy, units, ult_id):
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

func toggle_ultimate_mode() -> void:
	if busy or selected_unit < 0 or GameManager.bridge == null:
		return
	if combat_action == CombatSystem.Action.ULTIMATE:
		set_combat_action(CombatSystem.Action.ATTACK)
		return
	var info: Dictionary = GameManager.bridge.get_battle_info()
	var units := _read_units(info.unit_count)
	if selected_unit >= units.size() or not bool(units[selected_unit].can_act) or not combat.is_rage_ready(selected_unit):
		return
	if bool(units[selected_unit].get("silenced", false)):
		battle_hud.guide("该部队被禁咒沉默，本回合无法释放战法。")
		return
	if bool(units[selected_unit].get("chaos", false)):
		battle_hud.guide("该部队陷入混乱，本回合无法行动。")
		return
	set_combat_action(CombatSystem.Action.ULTIMATE)

func cast_ultimate(explicit_target := -1, explicit_gate := false) -> void:
	if busy or selected_unit < 0 or GameManager.bridge == null:
		return
	var bridge := GameManager.bridge
	var info: Dictionary = bridge.get_battle_info()
	var before := _read_units(info.unit_count)
	if selected_unit >= before.size() or not bool(before[selected_unit].can_act) or not combat.is_rage_ready(selected_unit):
		return
	var attacker := before[selected_unit]
	if bool(attacker.get("silenced", false)):
		battle_hud.guide("该部队被禁咒沉默，本回合无法释放战法。")
		return
	if bool(attacker.get("chaos", false)):
		battle_hud.guide("该部队陷入混乱，本回合无法行动。")
		return
	var ult := CombatSystem.ultimate_info(attacker)
	var ult_id := int(ult.get("id", 11))
	var hit_gate := explicit_gate
	var target := explicit_target
	if not hit_gate and target < 0:
		target = _pick_best_ultimate_target(selected_unit, before, info.attacker_count, ult_id)
		if target < 0 and not gate.is_empty() and int(gate.hp) > 0 and bool(bridge.battle_can_hit_gate(selected_unit)):
			hit_gate = true
	if hit_gate and (gate.is_empty() or int(gate.hp) <= 0 or not bool(bridge.battle_can_hit_gate(selected_unit))):
		battle_hud.guide("请先移动至城门正前方，再释放战法猛攻城门。")
		return
	if not hit_gate and target < 0:
		battle_hud.guide("战法已就绪！请先移动至 %d 格内敌军或城门前再释放。" % (4 if ult_id == 22 else 3))
		return
	combat_action = CombatSystem.Action.ATTACK

	var gate_before := int(gate.get("hp", 0))
	var total_dmg := combat.execute_ultimate(selected_unit, target, ult_id, hit_gate)
	if total_dmg < 0:
		battle_hud.guide("当前无法释放战法（可能被城墙阻挡或状态受限）。")
		_refresh()
		return

	busy = true
	battle_hud.lock_commands()
	combat.consume_rage(selected_unit)
	GameAudio.play_sfx(&"war_cry", -2.0)
	battle_hud.play_cutin(attacker, "★ " + str(ult.name), ult.color)
	battle_map.pieces[selected_unit].say_callout(CombatSystem.hero_callout(str(attacker.name), "ult"), ult.color, 2.0)
	_camera_zoom_punch(0.085)

	var after := _read_units(info.unit_count)
	var gate_after: Dictionary = bridge.get_battle_gate()

	if ult_id == 6: # 诸葛亮：八阵天火焚强制转晴
		battle_map.set_weather(BattleMap.Weather.SUNNY)
		battle_hud.set_weather(BattleMap.Weather.SUNNY)

	if hit_gate:
		var impact := battle_map.iso_to_screen(gate.grid_pos.x, gate.grid_pos.y)
		await _play_gate_hit(selected_unit, impact, gate_before - int(gate_after.get("hp", 0)), gate_after)
		var opened := int(gate_after.get("hp", 0)) <= 0
		if opened:
			GameAudio.set_battle_intensity(1.0)
		battle_hud.log_event("%s释放战法【%s】猛攻城门，耐久 −%d！%s" % [
			attacker.name, ult.name, gate_before - int(gate_after.get("hp", 0)), "城门已破！" if opened else ""
		])
	else:
		var source := battle_map.pieces[selected_unit]
		var vfx_mode := str(ult.get("vfx", "slash"))
		for enemy in range(info.attacker_count, after.size()):
			var dmg := int(before[enemy].arms) - int(after[enemy].arms)
			var newly_held := not bool(before[enemy].get("held", false)) and bool(after[enemy].get("held", false))
			var newly_chaos := (ult_id == 5 and enemy == target and int(after[enemy].arms) > 0) or (
				not bool(before[enemy].get("chaos", false)) and bool(after[enemy].get("chaos", false))
			)
			if dmg > 0:
				combat.unit_morale[enemy] = maxi(0, combat.get_morale(enemy) - 18)
				var defender := battle_map.pieces[enemy]
				if vfx_mode == "fire":
					await _play_projectile(source, defender, dmg, int(after[enemy].arms), CombatSystem.Action.FIRE)
				elif vfx_mode == "water":
					await _play_projectile(source, defender, dmg, int(after[enemy].arms), CombatSystem.Action.WATER)
				elif vfx_mode == "arrow":
					await _play_projectile(source, defender, dmg, int(after[enemy].arms), CombatSystem.Action.ATTACK)
				else:
					await _play_normal_attack(selected_unit, enemy, dmg, false, int(after[enemy].arms))
			if newly_chaos:
				chaotic_units[enemy] = true
				CombatVfx.show_chaos(battle_map, battle_map.pieces[enemy].position, true)
			elif newly_held:
				CombatVfx.show_hold(battle_map, battle_map.pieces[enemy].position, true)

		var healed_count := 0
		for ally in range(info.attacker_count):
			var healed := int(after[ally].arms) - int(before[ally].arms)
			if healed > 0:
				healed_count += 1
				CombatVfx.show_heal(battle_map, battle_map.pieces[ally].position, healed)
			if ult_id == 8 and int(after[ally].arms) > 0: # 曹操号令全军鼓舞
				combat.unit_morale[ally] = mini(100, combat.get_morale(ally) + 15)
				if ally != selected_unit:
					combat.add_rage(ally, 25)

		var summary := "%s释放战法【%s】，共造成 %d 点伤害！" % [attacker.name, ult.name, total_dmg]
		if ult_id == 2 and bool(after[selected_unit].can_act):
			summary += " 斩将连动，可再次行动！"
		elif ult_id == 6:
			summary += " 奇门改天转晴！"
		elif ult_id == 8:
			summary += " 全军鼓舞（回血/士气+15/战意+25%）！"
		elif ult_id == 21:
			summary += " 范围禁咒沉默生效！"
		elif ult_id == 22:
			summary += " 百步穿杨超远狙击！"
		elif ult_id == 23:
			summary += " 恶来狂戟破甲反扑！"
		elif ult_id == 24:
			summary += " 弦无虚发二段追射！"
		elif ult_id == 25:
			summary += " 连营火海席卷敌阵！"
		elif healed_count > 0:
			summary += " 援护 %d 支友军恢复兵力！" % healed_count
		battle_hud.log_event(summary)

	busy = false
	_refresh()
	save_checkpoint()

func save_checkpoint(force := false) -> bool:
	if GameManager.training_battle:
		return false
	var ai_mask: int = GameManager.bridge.exec_order(205, 0, 0, 0) if GameManager.bridge != null else 0
	GameManager.battle_ui = {
		"selected": selected_unit, "action": combat_action, "log": battle_hud.entries.duplicate(),
		"chaos": chaotic_units.duplicate(), "rage": combat.unit_rage.duplicate(),
		"morale": combat.unit_morale.duplicate(), "ai_ult_mask": ai_mask
	}
	return GameManager.save_campaign(force)
