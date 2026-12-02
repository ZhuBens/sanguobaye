extends CanvasLayer
class_name BattleHUD

const FIELD_GUIDES := {
	&"pass": ["山地关隘", "山林拖慢骑兵，可沿两翼平地迂回。"],
	&"plains": ["平原城郭", "两翼开阔，村庄和营寨可作掩护。"],
	&"waterfront": ["水网城郭", "可沿中路避开河道，步弓入河即结束本次移动。"]
}
const TERRAIN_GUIDE := [
	"草地 · 通行开阔", "平原 · 通行开阔", "山地 · 骑兵、水军走得较慢",
	"林地 · 骑兵走得较慢，更容易被火攻击中", "村庄 · 防御小幅提高",
	"通道 · 可经此格通行", "营寨 · 防御提高", "河道 · 骑兵、水军可一回合跨过，步弓在河格停一回合",
	"城墙 · 不可通行，也不能隔墙攻击", "城门 · 走到门前一格，点击门板撞门"
]

@onready var title: Label = %Title
@onready var phase: Label = %Phase
@onready var melee: Button = %Melee
@onready var fire: Button = %Fire
@onready var hold: Button = %Hold
@onready var roster: HBoxContainer = %Roster
@onready var portrait: TextureRect = %Portrait
@onready var scenery_material: ShaderMaterial = $Scenery/Field.material

var roster_buttons: Array[Button] = []
var entries: Array[String] = []
var portrait_name := ""
var turn_text := ""
var field_hint := ""
var notice_before_pause := false
var gate_closed := false
var scenery_time := 0.0
var end_bout_prompt: ConfirmationDialog
var has_opposition := false
var displayed_enemy_phase := false
var phase_motion: Tween
var noticed_round := 0
var opposing_light := 0.0
var profile_caption := ""
var cutin_panel: PanelContainer
var cutin_portrait: TextureRect
var cutin_name: Label
var cutin_move: Label
var cutin_motion: Tween
var speed_button: Button
var auto_button: Button
var rage_bar: ProgressBar
var rage_label: Label
var ultimate_button: Button
var water: Button
var rock: Button
var chaos: Button
var heal: Button
var friendly_fill := UITheme.surface(UITheme.JADE, UITheme.JADE.lightened(0.2), 0, 3)
var warn_fill := UITheme.surface(UITheme.BRASS, UITheme.BRASS.lightened(0.2), 0, 3)
var enemy_fill := UITheme.surface(UITheme.RUST, UITheme.RUST.lightened(0.2), 0, 3)

func _ready() -> void:
	$Interface.theme = UITheme.build()
	%ForceSummary.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.GOLD_RIM.darkened(0.32), 10, 7))
	%FriendlyStrength.add_theme_color_override("font_color", UITheme.JADE)
	%OppositionStrength.add_theme_color_override("font_color", UITheme.RUST)
	%RoundProgress.tooltip_text = "当前回合 / 上限"
	%RoundProgress.add_theme_stylebox_override("fill", friendly_fill)
	%GateProgress.add_theme_stylebox_override("fill", enemy_fill)
	$Interface/Command.add_theme_stylebox_override("panel", UITheme.command_surface(15))
	var battle := get_parent() as BattleManager
	melee.pressed.connect(battle.set_combat_action.bind(CombatSystem.Action.ATTACK))
	fire.pressed.connect(battle.set_combat_action.bind(CombatSystem.Action.FIRE))
	hold.pressed.connect(battle.set_combat_action.bind(CombatSystem.Action.HOLD))
	%EndBout.pressed.connect(_request_end_bout)
	%NextReady.pressed.connect(battle.select_next_ready_unit)
	end_bout_prompt = ConfirmationDialog.new()
	end_bout_prompt.name = "EndBoutPrompt"
	end_bout_prompt.title = "仍有部队可行动"
	end_bout_prompt.ok_button_text = "结束我方行动"
	end_bout_prompt.cancel_button_text = "返回战场"
	end_bout_prompt.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	end_bout_prompt.confirmed.connect(battle.end_bout)
	$Interface.add_child(end_bout_prompt)
	%Retreat.pressed.connect(battle.retreat)
	%PauseBattle.pressed.connect(TimeManager.toggle_pause)
	_build_tactical_controls(battle)
	TimeManager.pause_changed.connect(_on_pause_changed)
	%Settings.pressed.connect(func(): SettingsDesk.open($Interface))
	%Help.pressed.connect(func(): TutorialGuideSystem.open_handbook($Interface))
	%SaveReturn.pressed.connect(_save_and_return)
	UITheme.polish_buttons($Interface)

func setup(info: Dictionary, units: Array[Dictionary], field: StringName) -> void:
	var source: Dictionary = GameManager.bridge.get_city_info(info.attacker_city)
	var target: Dictionary = GameManager.bridge.get_city_info(info.defender_city)
	if bool(info.get("player_defends", false)):
		title.text = "%s  →  %s守城战" % [target.name, source.name]
		%Retreat.text = "弃城撤退"
	else:
		title.text = "%s  →  %s" % [source.get("name", ""), target.get("name", "")]
	if GameManager.training_battle:
		title.text = "战场演练   ·   " + title.text
		%SaveReturn.text = "结束演练"
	var profile: Array = FIELD_GUIDES[field]
	profile_caption = profile[0]
	%TerrainProfile.text = profile_caption
	%TerrainProfile.add_theme_color_override("font_color", UITheme.BRASS)
	field_hint = profile[1]
	_build_cutin()
	show_terrain(-1)
	for idx in range(info.attacker_count):
		var button := Button.new()
		button.text = "%s · %s" % [units[idx].name, BattlePiece.troop_name(int(units[idx].arms_type))]
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 38
		button.pressed.connect(get_parent().select_unit.bind(idx))
		roster.add_child(button)
		roster_buttons.append(button)
	UITheme.polish_buttons(roster)

func _process(delta: float) -> void:
	if SettingsManager.reduced_motion:
		return
	scenery_time += delta
	scenery_material.set_shader_parameter(&"drift_time", scenery_time)

func refresh(info: Dictionary, units: Array[Dictionary], selected: int, action: int, busy: bool, enemy_phase: bool, has_targets: bool) -> void:
	var enemy_action := "攻城军行动" if bool(info.get("player_defends", false)) else "守军行动"
	turn_text = "第 %d 回合 / %d    ·    %s" % [
		info.bout_count, info.bout_max, enemy_action if enemy_phase else "我方行动"
	]
	if not TimeManager.is_paused:
		UITheme.set_value(phase, turn_text, true)
	if enemy_phase != displayed_enemy_phase:
		displayed_enemy_phase = enemy_phase
		%RoundProgress.add_theme_stylebox_override("fill", enemy_fill if enemy_phase else friendly_fill)
		UITheme.reveal(%RoundProgress, 0.4, 0.28)
	if noticed_round != int(info.bout_count) or (enemy_phase and not %PhaseNoticeText.text.contains(enemy_action)):
		noticed_round = int(info.bout_count)
		_show_phase_notice(enemy_action if enemy_phase else "第 %d 回合 · 我方行动" % noticed_round, enemy_phase)
	phase.add_theme_color_override("font_color", UITheme.RUST if enemy_phase else UITheme.JADE)
	UITheme.set_meter(%RoundProgress, info.bout_count, info.bout_max, true)
	for idx in range(roster_buttons.size()):
		var button := roster_buttons[idx]
		button.disabled = busy or int(units[idx].arms) == 0
		button.set_pressed_no_signal(idx == selected)
	var data: Dictionary = units[selected] if selected >= 0 else {}
	_refresh_card(data)
	var can_act := not busy and bool(data.get("can_act", false))
	var reach := int(data.get("attack_range", 0))
	melee.text = ("射箭" if reach > 1 else "普攻") + (" · %d 格" % reach if reach > 0 else "")
	melee.disabled = not can_act
	fire.disabled = not can_act or bool(data.get("silenced", false))
	hold.disabled = fire.disabled
	for btn in [water, rock, chaos, heal]:
		if btn != null:
			btn.disabled = fire.disabled
	melee.set_pressed_no_signal(action == CombatSystem.Action.ATTACK)
	fire.set_pressed_no_signal(action == CombatSystem.Action.FIRE)
	hold.set_pressed_no_signal(action == CombatSystem.Action.HOLD)
	if water != null: water.set_pressed_no_signal(action == CombatSystem.Action.WATER)
	if rock != null: rock.set_pressed_no_signal(action == CombatSystem.Action.ROCK)
	if chaos != null: chaos.set_pressed_no_signal(action == CombatSystem.Action.CHAOS)
	if heal != null: heal.set_pressed_no_signal(action == CombatSystem.Action.HEAL)
	_refresh_ultimate_ui(selected, data, can_act)
	%EndBout.disabled = busy
	%Retreat.disabled = busy
	%Help.disabled = busy
	%Settings.disabled = busy
	%SaveReturn.disabled = busy
	var friendly_total := 0
	var enemy_total := 0
	for idx in range(units.size()):
		var arms := int(units[idx].arms)
		if idx < int(info.attacker_count):
			friendly_total += arms
		else:
			enemy_total += arms
	UITheme.set_value(%FriendlyStrength, "我军  %d" % friendly_total, true)
	UITheme.set_value(%OppositionStrength, "敌军  %d" % enemy_total, true)
	has_opposition = gate_closed or enemy_total > 0
	%EndBout.text = "结束我方行动  →" if has_opposition else "结算胜利  →"
	if enemy_phase:
		guide(enemy_action + "中。")
	elif not can_act:
		guide("该部队已完成行动。切换武将，或结束我方行动。")
	elif action != CombatSystem.Action.ATTACK and fire.disabled:
		guide("该部队被禁咒。可切换普攻。")
	elif action == CombatSystem.Action.HOLD:
		guide("命中后，敌军在本回合无法移动，仍可攻击。" if has_targets else "定身范围 3 格，当前无目标。")
	elif action == CombatSystem.Action.CHAOS:
		guide("命中后，敌军本回合陷入混乱，无法移动与攻击。" if has_targets else "混乱范围 3 格，当前无目标。")
	elif action == CombatSystem.Action.HEAL:
		guide("点击带绿色角标的己方伤兵（可自疗）恢复兵力。" if has_targets else "治疗范围 3 格，当前无伤兵需要治疗。")
	elif action == CombatSystem.Action.WATER:
		guide("水淹对河道目标命中+20%、伤害1.5倍，点角标敌军施计。" if has_targets else "水淹范围 3 格，当前无目标。")
	elif action == CombatSystem.Action.ROCK:
		guide("落石对山地目标命中+20%、伤害1.5倍，点角标敌军施计。" if has_targets else "落石范围 3 格，当前无目标。")
	elif action == CombatSystem.Action.ULTIMATE:
		var ult_info := CombatSystem.ultimate_info(data)
		var ult_r := 4 if int(ult_info.get("id", 0)) == 22 else 3
		guide("★ 战法【%s】已锁定！点击带角标的敌军或城门即可释放。" % ult_info.name if has_targets or gate_closed else "战法范围 %d 格，请先接近敌军或城门再释放。" % ult_r)
	else:
		var distance := 3 if action == CombatSystem.Action.FIRE else reach
		var step := "点击青色格移动。 " if bool(data.can_move) else ""
		var attack := "点击带角标的敌军进攻。" if has_targets else "攻击范围 %d 格，当前无目标。" % distance
		guide(step + attack)

func _show_phase_notice(caption: String, opposing: bool) -> void:
	if phase_motion != null:
		phase_motion.kill()
	GameAudio.play_sfx(&"battle_drum", -5.0 if opposing else -7.0)
	var notice: PanelContainer = %PhaseNotice
	var accent := UITheme.RUST if opposing else UITheme.BRASS
	var surface := UITheme.surface(Color("#0d1717f6"), accent, 10, 8)
	surface.border_width_top = 2
	surface.border_width_bottom = 3
	surface.shadow_color = Color(accent, 0.25)
	surface.shadow_size = 12
	notice.add_theme_stylebox_override("panel", surface)
	%PhaseNoticeText.text = caption
	%PhaseNoticeText.add_theme_color_override("font_color", accent)
	notice.pivot_offset = notice.size * 0.5
	notice.modulate.a = 1.0 if SettingsManager.reduced_motion else 0.0
	notice.scale = Vector2.ONE if SettingsManager.reduced_motion else Vector2(0.84, 0.84)
	notice.show()
	phase_motion = create_tween()
	if SettingsManager.reduced_motion:
		phase_motion.tween_interval(0.75)
		phase_motion.tween_callback(notice.hide)
		return
	phase_motion.tween_property(notice, "modulate:a", 1.0, 0.16)
	phase_motion.parallel().tween_property(notice, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	phase_motion.parallel().tween_method(func(amount: float):
		opposing_light = amount
		scenery_material.set_shader_parameter(&"opposing_light", amount)
	, opposing_light, 1.0 if opposing else 0.0, 0.30)
	phase_motion.tween_interval(0.48)
	phase_motion.tween_property(notice, "modulate:a", 0.0, 0.32)
	phase_motion.tween_callback(notice.hide)

func set_weather(kind: int) -> void:
	var w_name: String = BattleMap.WEATHER_NAMES[clampi(kind, 0, BattleMap.WEATHER_NAMES.size() - 1)]
	var extra := "（火攻略受雨势影响）" if kind == BattleMap.Weather.RAIN else ""
	%TerrainProfile.text = "%s   ·   天气：%s%s" % [profile_caption, w_name, extra]

func _build_cutin() -> void:
	if cutin_panel != null:
		return
	cutin_panel = PanelContainer.new()
	cutin_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutin_panel.position = Vector2(54, 184)
	cutin_panel.custom_minimum_size = Vector2(310, 92)
	cutin_panel.hide()
	$Interface.add_child(cutin_panel)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	cutin_panel.add_child(row)
	cutin_portrait = TextureRect.new()
	cutin_portrait.custom_minimum_size = Vector2(74, 74)
	cutin_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cutin_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cutin_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(cutin_portrait)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	cutin_name = Label.new()
	cutin_name.add_theme_font_size_override("font_size", 15)
	cutin_name.add_theme_color_override("font_color", UITheme.PAPER)
	col.add_child(cutin_name)
	cutin_move = Label.new()
	cutin_move.theme_type_variation = &"DisplayLabel"
	cutin_move.add_theme_font_size_override("font_size", 25)
	col.add_child(cutin_move)

func play_cutin(unit: Dictionary, move_title: String, accent := UITheme.BRASS) -> void:
	if cutin_panel == null or SettingsManager.reduced_motion:
		return
	if cutin_motion != null:
		cutin_motion.kill()
	var style := UITheme.card_surface(accent, Color("#0b1313f2"), 10, 8)
	style.border_width_left = 4
	cutin_panel.add_theme_stylebox_override("panel", style)
	cutin_portrait.texture = BattlePiece.art_for(unit)
	cutin_name.text = "%s · %s" % [unit.get("name", ""), BattlePiece.troop_name(int(unit.get("arms_type", 0)))]
	cutin_move.text = move_title
	cutin_move.add_theme_color_override("font_color", accent)
	cutin_panel.position = Vector2(-280, 184)
	cutin_panel.modulate.a = 0.0
	cutin_panel.show()
	cutin_motion = create_tween()
	cutin_motion.tween_property(cutin_panel, "position:x", 54.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	cutin_motion.parallel().tween_property(cutin_panel, "modulate:a", 1.0, 0.14)
	cutin_motion.tween_interval(0.36)
	cutin_motion.tween_property(cutin_panel, "position:x", 94.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	cutin_motion.parallel().tween_property(cutin_panel, "modulate:a", 0.0, 0.20)
	cutin_motion.tween_callback(cutin_panel.hide)

func present_result(message: String, victory: bool) -> void:
	_show_phase_notice(message, not victory)
	phase.text = message
	phase.add_theme_color_override("font_color", UITheme.BRASS if victory else UITheme.RUST)
	UITheme.reveal(phase, 0.25, 0.40)

func show_next_unit(units: Array[Dictionary], next: int) -> void:
	%NextReady.visible = has_opposition and next >= 0
	if %NextReady.visible:
		%NextReady.text = "下一支可行动部队 · %s" % units[next].name

func _request_end_bout() -> void:
	var battle := get_parent() as BattleManager
	if battle.busy:
		return
	if not has_opposition or battle.ready_units.is_empty():
		battle.end_bout()
		return
	var names := PackedStringArray()
	for idx in battle.ready_units:
		names.append(GameManager.bridge.get_battle_unit(idx).name)
	end_bout_prompt.dialog_text = "%s还有可执行的指令。要结束我方行动吗？" % "、".join(names)
	UITheme.show_window(end_bout_prompt, Vector2i(460, 160))

func _refresh_card(unit: Dictionary) -> void:
	var name_of_unit: String = unit.get("name", "")
	var new_unit := name_of_unit != portrait_name
	if new_unit:
		portrait_name = name_of_unit
		portrait.texture = BattlePiece.art_for(unit) if not portrait_name.is_empty() else null
		UITheme.reveal(portrait)
	%UnitName.text = portrait_name if not portrait_name.is_empty() else "部队已退场"
	var equipment := "%s · %s" % [BattlePiece.troop_name(int(unit.arms_type)), unit.weapon_name] if not unit.is_empty() else ""
	if bool(unit.get("has_red_hare", false)):
		equipment += " · 赤兔马"
	if portrait_name == "刘备" and GameManager.period_id == 3:
		equipment += " · 的卢"
	%UnitEquipment.text = equipment
	%UnitCombat.text = "攻击 %d    防御 %d" % [unit.attack, unit.defense] if not unit.is_empty() else ""
	%UnitForce.visible = not unit.is_empty()
	if not unit.is_empty():
		%UnitForce.text = "基础武力 %d   武器 +%d" % [unit.base_force, unit.weapon_bonus]
	if not unit.is_empty():
		var person: Dictionary = GameManager.bridge.get_person_info(int(unit.person_id))
		%UnitName.tooltip_text = UITheme.person_attributes(person)
	var arms := int(unit.get("arms", 0))
	var opening := maxi(arms, int(unit.get("opening_arms", 0)))
	UITheme.set_value(%UnitArms, "兵力 %d / %d   行军 %d" % [arms, opening, unit.get("move", 0)], not new_unit)
	%UnitStrength.visible = not unit.is_empty()
	var ratio := float(arms) / maxf(1.0, float(opening))
	%UnitStrength.add_theme_stylebox_override("fill", friendly_fill if ratio > 0.55 else (warn_fill if ratio > 0.28 else enemy_fill))
	UITheme.set_meter(%UnitStrength, arms, opening, not new_unit)
	%UnitActions.text = "移动 %d/1    进攻 %d/1" % [int(unit.get("can_move", false)), int(unit.get("can_act", false))]

func lesson(title_text: String, hint: String, action := "") -> void:
	%LessonTitle.visible = not title_text.is_empty()
	%LessonTitle.text = title_text
	fire.theme_type_variation = &"PrimaryButton" if action == "fire" else &""
	%EndBout.theme_type_variation = &"PrimaryButton" if action == "end" or title_text.is_empty() else &""
	if not hint.is_empty():
		guide(hint)

func guide(message: String) -> void:
	%Guide.text = message

func restore_log(events: Array) -> void:
	entries.assign(events)
	%BattleLog.text = "\n".join(entries)

func log_event(event: String) -> void:
	entries.push_front(event)
	if entries.size() > 4:
		entries.pop_back()
	%BattleLog.text = "\n".join(entries)
	UITheme.reveal(%BattleLog, 0.65, 0.24)

func lock_commands() -> void:
	for button in roster_buttons:
		button.disabled = true
	melee.disabled = true
	fire.disabled = true
	hold.disabled = true
	for btn in [water, rock, chaos, heal]:
		if btn != null:
			btn.disabled = true
	if ultimate_button != null:
		ultimate_button.disabled = true
	%EndBout.disabled = true
	%NextReady.hide()
	%Retreat.disabled = true
	%Help.disabled = true
	%Settings.disabled = true
	%SaveReturn.disabled = true

func _on_pause_changed(paused: bool) -> void:
	if paused:
		notice_before_pause = %PhaseNotice.visible
	%PhaseNotice.visible = not paused and notice_before_pause
	%PauseShade.visible = paused
	%PauseBattle.text = "继续" if paused else "暂停"
	%PauseBattle.tooltip_text = "继续战斗（空格）" if paused else "暂停战斗（空格）"
	%PauseBattle.theme_type_variation = &"PrimaryButton" if paused else &"Button"
	phase.text = "战斗已暂停" if paused else turn_text

func show_terrain(kind: int, steps := 0) -> void:
	if kind >= 0:
		var route := "路线 %d 格" % steps if steps > 0 else "青色格可移动"
		%Legend.text = "%s      /      %s" % [TERRAIN_GUIDE[kind], route]
	else:
		var keys := "" if InputManager.touch_mode else "  ·  Tab 切换部队"
		%Legend.text = "%s    青色格可移动  ·  铜色角标可攻击%s" % [field_hint, keys]

func _save_and_return() -> void:
	if GameManager.training_battle:
		GameManager.leave_training_battle()
		return
	if get_parent().save_checkpoint(true):
		SceneManager.goto_scene("menu")
	else:
		guide("写入存档失败，仍在当前战斗。")

func _build_tactical_controls(battle: BattleManager) -> void:
	var header_row := %PauseBattle.get_parent()
	speed_button = Button.new()
	speed_button.name = "SpeedToggle"
	speed_button.custom_minimum_size = Vector2(68, 44)
	speed_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speed_button.text = "1×"
	speed_button.tooltip_text = "切换战斗动画倍速（1× / 2×）"
	speed_button.pressed.connect(func():
		var fast: bool = battle.toggle_battle_speed()
		speed_button.text = "2×" if fast else "1×"
		speed_button.theme_type_variation = &"PrimaryButton" if fast else &""
	)
	auto_button = Button.new()
	auto_button.name = "AutoBattle"
	auto_button.custom_minimum_size = Vector2(76, 44)
	auto_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	auto_button.toggle_mode = true
	auto_button.text = "托管"
	auto_button.tooltip_text = "开启/关闭自动战斗托管"
	auto_button.toggled.connect(func(on: bool):
		auto_button.text = "托管中" if on else "托管"
		auto_button.theme_type_variation = &"PrimaryButton" if on else &""
		battle.set_auto_battle(on)
	)
	var idx := %PauseBattle.get_index()
	header_row.add_child(speed_button)
	header_row.move_child(speed_button, idx)
	header_row.add_child(auto_button)
	header_row.move_child(auto_button, idx + 1)

	var details_box := %UnitStrength.get_parent()
	rage_label = Label.new()
	rage_label.add_theme_font_size_override("font_size", 12)
	rage_label.add_theme_color_override("font_color", UITheme.BRASS)
	rage_label.text = "战意 0%"
	details_box.add_child(rage_label)
	details_box.move_child(rage_label, %UnitStrength.get_index() + 1)
	rage_bar = ProgressBar.new()
	rage_bar.custom_minimum_size = Vector2(0, 6)
	rage_bar.max_value = 100
	rage_bar.show_percentage = false
	rage_bar.add_theme_stylebox_override("fill", warn_fill)
	details_box.add_child(rage_bar)
	details_box.move_child(rage_bar, %UnitStrength.get_index() + 2)

	var modes_row := melee.get_parent()
	var cmd_body := modes_row.get_parent()
	var extra_row := HBoxContainer.new()
	extra_row.name = "ExtraSkills"
	extra_row.add_theme_constant_override("separation", 6)
	var extra_defs := [
		["Water", "水淹", CombatSystem.Action.WATER, "水淹（4）· 3 格。对河道目标命中+20%、伤害1.5倍，雨天命中+10%。"],
		["Rock", "落石", CombatSystem.Action.ROCK, "落石（5）· 3 格。对山地目标命中+20%、伤害1.5倍。"],
		["Chaos", "混乱", CombatSystem.Action.CHAOS, "混乱（6）· 3 格。命中后敌军本回合无法移动与攻击，并大幅降士气。"],
		["Heal", "治疗", CombatSystem.Action.HEAL, "治疗（7）· 3 格。恢复己方伤兵兵力（可自疗）并小幅提升士气。"],
	]
	for def in extra_defs:
		var btn := Button.new()
		btn.name = def[0]
		btn.text = def[1]
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(0, 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.tooltip_text = def[3]
		btn.pressed.connect(battle.set_combat_action.bind(def[2]))
		extra_row.add_child(btn)
		match def[2]:
			CombatSystem.Action.WATER: water = btn
			CombatSystem.Action.ROCK: rock = btn
			CombatSystem.Action.CHAOS: chaos = btn
			CombatSystem.Action.HEAL: heal = btn
	cmd_body.add_child(extra_row)
	cmd_body.move_child(extra_row, modes_row.get_index() + 1)

	ultimate_button = Button.new()
	ultimate_button.name = "UltimateSkill"
	ultimate_button.toggle_mode = true
	ultimate_button.custom_minimum_size = Vector2(0, 42)
	ultimate_button.text = "战法蓄力 0%"
	ultimate_button.tooltip_text = "攻击、受击或撞门可积攒战意，满 100% 后点击选定敌军或城门释放名将专属战法！"
	ultimate_button.pressed.connect(battle.toggle_ultimate_mode)
	cmd_body.add_child(ultimate_button)
	cmd_body.move_child(ultimate_button, extra_row.get_index() + 1)

func _refresh_ultimate_ui(selected: int, data: Dictionary, can_act: bool) -> void:
	if ultimate_button == null:
		return
	var battle := get_parent() as BattleManager
	if battle == null or selected < 0 or data.is_empty():
		ultimate_button.disabled = true
		ultimate_button.text = "战法待命"
		return
	var rage := battle.combat.get_rage(selected)
	var ult := CombatSystem.ultimate_info(data)
	var silenced := bool(data.get("silenced", false))
	var chaotic := bool(data.get("chaos", false))
	var ready := rage >= 100 and can_act and not silenced and not chaotic
	rage_label.text = "战意 %d%%  ·  %s" % [rage, "已禁咒" if silenced else ("已就绪！" if rage >= 100 else str(ult.name))]
	rage_label.add_theme_color_override("font_color", UITheme.RUST if silenced else (UITheme.JADE if rage >= 100 else UITheme.BRASS))
	rage_bar.add_theme_stylebox_override("fill", friendly_fill if rage >= 100 else warn_fill)
	UITheme.set_meter(rage_bar, rage, 100.0, true)
	var is_ult_mode := battle.combat_action == CombatSystem.Action.ULTIMATE
	ultimate_button.disabled = not ready
	ultimate_button.set_pressed_no_signal(ready and is_ult_mode)
	ultimate_button.theme_type_variation = &"PrimaryButton" if ready else &""
	ultimate_button.text = ("已禁咒 · 无法施放" if silenced else ("★ 选择目标中 · %s" % ult.name if is_ult_mode else "★ 释放战法 · %s" % ult.name)) if rage >= 100 else "战法蓄力 %d%% · %s" % [rage, ult.name]
	ultimate_button.tooltip_text = "【%s】%s（攻击、受击或撞门积攒战意至 100%% 即可释放）" % [ult.name, str(ult.get("desc", ""))]

func sync_auto_button(on: bool) -> void:
	if auto_button != null:
		auto_button.set_pressed_no_signal(on)
		auto_button.text = "托管中" if on else "托管"
		auto_button.theme_type_variation = &"PrimaryButton" if on else &""

func show_gate(gate: Dictionary) -> void:
	%GateGroup.visible = not gate.is_empty()
	%GateProgress.visible = not gate.is_empty() and int(gate.get("hp", 0)) > 0
	gate_closed = int(gate.get("hp", 0)) > 0
	if not gate.is_empty():
		UITheme.set_meter(%GateProgress, gate.hp, gate.max_hp, true)
		UITheme.set_value(%GateStatus, "城门耐久 %d / %d" % [gate.hp, gate.max_hp] if gate_closed else "城门已破", true)
		%GateStatus.add_theme_color_override("font_color", UITheme.RUST if gate_closed else UITheme.JADE)
