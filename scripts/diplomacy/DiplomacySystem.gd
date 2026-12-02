extends Node
class_name DiplomacySystem

## P7: 外交系统 (同盟/停战/宣战/贸易/劝降/离间 + 冷却期防反复宣战)

enum Treaty { NEUTRAL = 0, ALLY, TRUCE, WAR }

var treaties: Dictionary = {}  # "f1_f2" -> Treaty
var cooldowns: Dictionary = {} # "f1_f2" -> int (months)

func _pair_key(f1: int, f2: int) -> String:
	return "%d_%d" % [mini(f1, f2), maxi(f1, f2)]

func get_treaty(f1: int, f2: int) -> Treaty:
	return treaties.get(_pair_key(f1, f2), Treaty.NEUTRAL)

func declare_war(f1: int, f2: int, faction_mgr: FactionManager) -> Dictionary:
	var k := _pair_key(f1, f2)
	if int(cooldowns.get(k, 0)) > 0:
		return {"ok": false, "reason": "外交冷却中，无法反复宣战"}
	treaties[k] = Treaty.WAR
	cooldowns[k] = 6
	faction_mgr.set_relation(f1, f2, -90)
	return {"ok": true, "treaty": Treaty.WAR}

func form_alliance(f1: int, f2: int, money: int, faction_mgr: FactionManager) -> Dictionary:
	if money < 100:
		return {"ok": false, "reason": "金钱不足100，无法结盟"}
	if faction_mgr.get_relation(f1, f2) < -20:
		return {"ok": false, "reason": "敌对关系过深，需先停战或送礼"}
	var k := _pair_key(f1, f2)
	treaties[k] = Treaty.ALLY
	cooldowns[k] = 6
	faction_mgr.set_relation(f1, f2, 60)
	return {"ok": true, "cost": 100}

func propose_truce(f1: int, f2: int, money: int, faction_mgr: FactionManager) -> Dictionary:
	if money < 80:
		return {"ok": false, "reason": "停战需支付80金钱"}
	var k := _pair_key(f1, f2)
	treaties[k] = Treaty.TRUCE
	cooldowns[k] = 4
	faction_mgr.set_relation(f1, f2, 0)
	return {"ok": true, "cost": 80}

func tick_month() -> void:
	for k in cooldowns.keys():
		if int(cooldowns[k]) > 0:
			cooldowns[k] = int(cooldowns[k]) - 1
