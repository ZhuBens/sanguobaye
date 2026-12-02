extends Node
class_name CombatSystem


signal morale_changed(unit_idx: int, new_morale: int)
signal rage_changed(unit_idx: int, new_rage: int)
signal unit_routed(unit_idx: int)

enum Action { ATTACK = 0, FIRE = 1, WATER = 2, ROCK = 3, CHAOS = 4, HOLD = 5, HEAL = 6, ULTIMATE = 7 }

const SKILL_NAMES := {
	Action.ATTACK: "普攻",
	Action.FIRE: "火攻",
	Action.WATER: "水淹",
	Action.ROCK: "落石",
	Action.CHAOS: "混乱",
	Action.HOLD: "定身",
	Action.HEAL: "治疗",
	Action.ULTIMATE: "战法",
}

const ORDER_BATTLE_ULTIMATE := 200
const ORDER_AI_ULT_MASK := 205
const ORDER_GATE_SABOTAGE := 206
const TARGET_GATE_SENTINEL := 65535

enum UltId {
	LVBU = 1,
	GUANYU = 2,
	ZHANGFEI = 3,
	ZHAOYUN = 4,
	MACHAO = 5,
	ZHUGELIANG = 6,
	ZHOUYU = 7,
	CAOCAO = 8,
	LIUBEI = 9,
	SUNQUAN = 10,
	CAVALRY_GENERIC = 11,
	INFANTRY_GENERIC = 12,
	ARCHER_GENERIC = 13,
	NAVY_GENERIC = 14,
	SIMAYI = 21,
	HUANGZHONG = 22,
	DIANWEI = 23,
	TAISHICI = 24,
	LUXUN = 25,
}

const ULTIMATE_SUMMARY_NOTES := {
	UltId.ZHUGELIANG: " 奇门改天转晴！",
	UltId.CAOCAO: " 全军鼓舞（回血/士气+15/战意+25%）！",
	UltId.SIMAYI: " 范围禁咒沉默生效！",
	UltId.HUANGZHONG: " 百步穿杨超远狙击！",
	UltId.DIANWEI: " 恶来狂戟破甲反扑！",
	UltId.TAISHICI: " 弦无虚发二段追射！",
	UltId.LUXUN: " 连营火海席卷敌阵！",
}

const HERO_ULTIMATES := {
	"吕布": {"id": 1, "name": "无双鬼神戟", "color": Color("#ff564a"), "vfx": "slash",
		"desc": "无视地形防御造成1.45×破甲斩击，并顺劈目标周围1格敌军。"},
	"关羽": {"id": 2, "name": "青龙斩月破", "color": Color("#45d8ff"), "vfx": "slash",
		"desc": "1.65×高爆发单体斩击；若一击击溃目标，立即刷新移动与行动机会！"},
	"张飞": {"id": 3, "name": "咆哮裂地矛", "color": Color("#ff942e"), "vfx": "slash",
		"desc": "1.35×猛击并震慑目标及周围1格敌军，使其陷入「定身」。"},
	"赵云": {"id": 4, "name": "七进龙胆枪", "color": Color("#45d8ff"), "vfx": "slash",
		"desc": "1.45×穿阵突刺（未移动时1.70×），并立即恢复自身18%损兵。"},
	"马超": {"id": 5, "name": "西凉铁骑踏", "color": Color("#ffaa44"), "vfx": "slash",
		"desc": "1.50×铁骑碾压（对步兵/弓兵1.75×），并使目标陷入「混乱」。"},
	"诸葛亮": {"id": 6, "name": "八阵天火焚", "color": Color("#45d8ff"), "vfx": "fire",
		"desc": "强制转晴消除雨势惩罚，对目标及十字相邻1格敌军降下1.35×天火。"},
	"周瑜": {"id": 7, "name": "赤壁连环焰", "color": Color("#ff7b24"), "vfx": "fire",
		"desc": "1.40×烈火轰击，并引燃2格内另一支敌军造成0.90×连环火伤。"},
	"曹操": {"id": 8, "name": "枭雄号令阵", "color": Color("#ff942e"), "vfx": "slash",
		"desc": "1.25×打击敌军，同时令全军存活友军回血15%、士气+15、战意+25%。"},
	"刘备": {"id": 9, "name": "仁德破军斩", "color": Color("#4dff91"), "vfx": "slash",
		"desc": "1.20×斩击，并为自身及3格内所有己方部队大幅恢复兵力。"},
	"孙权": {"id": 10, "name": "江东怒涛势", "color": Color("#45d8ff"), "vfx": "water",
		"desc": "1.45×怒涛水攻（河道或雨天1.85×），并使目标陷入「定身」。"},
	"司马懿": {"id": 21, "name": "狼顾鬼谋阵", "color": Color("#c084fc"), "vfx": "fire",
		"desc": "1.35×高智谋打击，并令目标及周围1格敌军陷入「禁咒沉默」，封锁计谋与大招。"},
	"黄忠": {"id": 22, "name": "百步穿杨箭", "color": Color("#facc15"), "vfx": "arrow",
		"desc": "4格超远无视地形狙击1.55×；对兵力低于50%的目标触发1.85×斩杀暴击！"},
	"典韦": {"id": 23, "name": "恶来狂戟阵", "color": Color("#ff564a"), "vfx": "slash",
		"desc": "1.60×无视地形重击；自身损兵越多伤害越高，最高可达1.95×狂暴反扑！"},
	"太史慈": {"id": 24, "name": "弦无虚发连", "color": Color("#38bdf8"), "vfx": "arrow",
		"desc": "1.30×精锐齐射；若目标存活，立即追加0.70×二段补射（总计2.00×爆发）。"},
	"陆逊": {"id": 25, "name": "火烧连营劫", "color": Color("#ff7b24"), "vfx": "fire",
		"desc": "1.30×烈焰轰击，并引燃目标周围2格内所有敌军造成0.85×连营火海！"},
}

const HERO_CALLOUTS := {
	"吕布": {"open": "谁敢与我一战！", "ult": "方天画戟，天下无双！", "crit": "鼠辈岂堪一击！", "low": "哼，休想伤我分毫！"},
	"关羽": {"open": "关某在此，插标卖首尔！", "ult": "青龙偃月，斩！", "crit": "酒尚温，敌将已破！", "low": "义薄云天，绝不退半步！"},
	"张飞": {"open": "燕人张翼德在此！", "ult": "喝退千军，裂地破阵！", "crit": "痛快！再来三百回合！", "low": "俺还能再战！"},
	"赵云": {"open": "常山赵子龙，枪出如龙！", "ult": "七进七出，龙胆破阵！", "crit": "敌阵已破，随我冲杀！", "low": "浑身是胆，何惧之有！"},
	"马超": {"open": "西凉铁骑，踏平此地！", "ult": "全军冲锋，碾碎敌阵！", "crit": "叫尔等见识凉州锋芒！", "low": "死战到底，绝不折戟！"},
	"诸葛亮": {"open": "运筹帷幄，胜负已定。", "ult": "借天时地利，八阵焚敌！", "crit": "一切尽在算中。", "low": "稳住阵脚，静待转机。"},
	"周瑜": {"open": "谈笑间，樯橹灰飞烟灭！", "ult": "东风已至，赤壁连环！", "crit": "火势已成，敌军必溃！", "low": "江东儿郎，随我反击！"},
	"曹操": {"open": "宁教我负天下人！", "ult": "三军听令，破敌就在今朝！", "crit": "天下英雄，唯操而已！", "low": "胜败兵家常事，稳住！"},
	"刘备": {"open": "以仁义之师，定乱世乾坤！", "ult": "三军同心，仁德破敌！", "crit": "众志成城，大局已定！", "low": "弟兄们，切莫气馁！"},
	"孙权": {"open": "江东六郡，岂容觊觎！", "ult": "怒涛裂岸，固我江东！", "crit": "水陆并进，大破敌军！", "low": "守住防线，决不退让！"},
	"司马懿": {"open": "静观其变，一击制敌。", "ult": "狼顾鬼谋，封汝生机！", "crit": "尔等计穷矣。", "low": "隐忍待发，自有胜算。"},
	"黄忠": {"open": "老夫宝刀未老！", "ult": "百步穿杨，箭无虚发！", "crit": "正中红心！", "low": "老当益壮，岂会畏敌！"},
	"典韦": {"open": "休想近主公半步！", "ult": "恶来在此，统统受死！", "crit": "双戟之下，片甲不留！", "low": "越战越勇，痛快！"},
	"太史慈": {"open": "大丈夫当带三尺剑！", "ult": "弦无虚发，连珠贯敌！", "crit": "再吃我一箭！", "low": "铁弓犹在，绝不轻退！"},
	"陆逊": {"open": "敌阵连营，正合我计。", "ult": "火烧连营，片甲不留！", "crit": "烈焰滔天，胜局已定！", "low": "沉着应战，反攻即至。"},
}

static func hero_callout(hero_name: String, kind: String) -> String:
	if HERO_CALLOUTS.has(hero_name):
		return str(HERO_CALLOUTS[hero_name].get(kind, ""))
	match kind:
		"open": return "列阵迎敌！"
		"ult": return "全军突击，战法全开！"
		"crit": return "敌阵动摇，乘胜追击！"
		"low": return "死守阵线，绝不溃退！"
	return ""

var unit_morale: Dictionary = {}
var unit_rage: Dictionary = {}

static func is_ally_skill(action: int) -> bool:
	return action == Action.HEAL

static func is_status_skill(action: int) -> bool:
	return action == Action.HOLD or action == Action.CHAOS

static func is_damage_skill(action: int) -> bool:
	return action in [Action.FIRE, Action.WATER, Action.ROCK]

static func is_valid_action(action: int) -> bool:
	return action in [Action.ATTACK, Action.FIRE, Action.WATER, Action.ROCK, Action.CHAOS, Action.HOLD, Action.HEAL, Action.ULTIMATE]

func init_morale(unit_count: int, initial_morale: int = 80, initial_rage: int = 40) -> void:
	unit_morale.clear()
	unit_rage.clear()
	for i in range(unit_count):
		unit_morale[i] = clampi(initial_morale, 0, 100)
		unit_rage[i] = clampi(initial_rage, 0, 100)

func get_morale(unit_idx: int) -> int:
	return int(unit_morale.get(unit_idx, 75))

func get_rage(unit_idx: int) -> int:
	return int(unit_rage.get(unit_idx, 0))

func add_rage(unit_idx: int, delta: int) -> void:
	var next := clampi(get_rage(unit_idx) + delta, 0, 100)
	unit_rage[unit_idx] = next
	rage_changed.emit(unit_idx, next)

func is_rage_ready(unit_idx: int) -> bool:
	return get_rage(unit_idx) >= 100

func consume_rage(unit_idx: int) -> void:
	unit_rage[unit_idx] = 0
	rage_changed.emit(unit_idx, 0)

static func ultimate_by_id(ult_id: int) -> Dictionary:
	for entry in HERO_ULTIMATES.values():
		if int(entry.get("id", 0)) == ult_id:
			return entry
	return {"id": ult_id, "name": "名将战法", "color": UITheme.BRASS, "vfx": "slash", "desc": ""}

static func ultimate_info(unit: Dictionary) -> Dictionary:
	var hero_name := str(unit.get("name", ""))
	if HERO_ULTIMATES.has(hero_name):
		return HERO_ULTIMATES[hero_name]
	match int(unit.get("arms_type", 1)):
		0, 4:
			return {"id": 11, "name": "铁骑穿阵突击", "color": UITheme.BRASS, "vfx": "slash",
				"desc": "1.40×骑兵破阵冲锋并震慑敌阵士气。"}
		2:
			return {"id": 13, "name": "箭雨覆压齐射", "color": UITheme.COL_ACCENT_GREEN, "vfx": "arrow",
				"desc": "对目标及周围1格敌军降下1.15×范围箭雨齐射。"}
		3:
			return {"id": 14, "name": "怒涛破浪斩", "color": UITheme.JADE, "vfx": "water",
				"desc": "1.35×水师重击（河道目标1.70×）。"}
		_:
			return {"id": 12, "name": "玄甲震击破阵", "color": UITheme.JADE, "vfx": "slash",
				"desc": "1.35×重甲破阵斩击，同时恢复自身15%兵力。"}

func execute_ultimate(caster_idx: int, target_idx: int, ult_id: int, hit_gate := false) -> int:
	if GameManager.bridge == null:
		return -1
	var target_param := TARGET_GATE_SENTINEL if hit_gate else target_idx
	return GameManager.bridge.exec_order(ORDER_BATTLE_ULTIMATE, caster_idx, target_param, ult_id)

func execute_attack(atk_idx: int, def_idx: int, action: int) -> Dictionary:
	var out := {"hit": true, "damage": 0, "healed": 0, "morale_delta": 0}
	if GameManager.bridge == null:
		return out

	var bridge := GameManager.bridge
	if action == Action.HEAL:
		var before_ally: Dictionary = bridge.get_battle_unit(def_idx)
		out["hit"] = bridge.battle_cast_skill(atk_idx, def_idx, action)
		var after_ally: Dictionary = bridge.get_battle_unit(def_idx)
		var healed := maxi(0, int(after_ally.arms) - int(before_ally.arms))
		out["healed"] = healed
		add_rage(atk_idx, 20)
		if out["hit"]:
			var next_ally_m := clampi(get_morale(def_idx) + 10, 0, 100)
			unit_morale[def_idx] = next_ally_m
			morale_changed.emit(def_idx, next_ally_m)
		return out

	if is_status_skill(action):
		out["hit"] = bridge.battle_cast_skill(atk_idx, def_idx, action)
		add_rage(atk_idx, 25 if out["hit"] else 15)
		if out["hit"] and action == Action.CHAOS:
			var next_def_m := clampi(get_morale(def_idx) - 18, 0, 100)
			unit_morale[def_idx] = next_def_m
			morale_changed.emit(def_idx, next_def_m)
			if next_def_m <= 15:
				unit_routed.emit(def_idx)
		return out

	var dmg: int
	if is_damage_skill(action):
		var before: Dictionary = bridge.get_battle_unit(def_idx)
		out["hit"] = bridge.battle_cast_skill(atk_idx, def_idx, action)
		var after: Dictionary = bridge.get_battle_unit(def_idx)
		dmg = maxi(0, int(before.arms) - int(after.arms))
	else:
		dmg = bridge.battle_attack(atk_idx, def_idx)

	out["damage"] = dmg
	add_rage(atk_idx, 35 if dmg > 0 else 20)
	if dmg > 0:
		add_rage(def_idx, 25)
		var morale_drop := 14 if is_damage_skill(action) else 8
		var next_def_m := clampi(get_morale(def_idx) - morale_drop, 0, 100)
		unit_morale[def_idx] = next_def_m
		morale_changed.emit(def_idx, next_def_m)
		if next_def_m <= 15:
			unit_routed.emit(def_idx)
	return out
