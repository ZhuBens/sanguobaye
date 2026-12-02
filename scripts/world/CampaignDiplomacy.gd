extends RefCounted
class_name CampaignDiplomacy

const ORDER_DIPLO_SPEND := 204
const GIFT_COST := 80
const TRUCE_COST := 120
const ALLIANCE_COST := 180
const JOINT_STRIKE_COST := 100
const TRUCE_MONTHS := 6
const ALLIANCE_MONTHS := 12

static func ensure_state(game: Node) -> Dictionary:
	if not (game.diplomacy is Dictionary):
		game.diplomacy = {}
	if not game.diplomacy.has("relations"):
		game.diplomacy["relations"] = {}
	if not game.diplomacy.has("treaties"):
		game.diplomacy["treaties"] = {}
	return game.diplomacy

static func get_relation(game: Node, faction_id: int) -> int:
	var state := ensure_state(game)
	var rels: Dictionary = state["relations"]
	var key := str(faction_id)
	if rels.has(key):
		return int(rels[key])
	return -10

static func change_relation(game: Node, faction_id: int, delta: int) -> int:
	if faction_id <= 0 or faction_id == game.player_faction:
		return 0
	var state := ensure_state(game)
	var rels: Dictionary = state["relations"]
	var next := clampi(get_relation(game, faction_id) + delta, -100, 100)
	rels[str(faction_id)] = next
	return next

static func get_treaty(game: Node, faction_id: int) -> Dictionary:
	var state := ensure_state(game)
	var treaties: Dictionary = state["treaties"]
	var key := str(faction_id)
	if not treaties.has(key):
		return {}
	var t: Dictionary = treaties[key]
	var now: int = game._campaign_month()
	if now >= int(t.get("until", 0)):
		treaties.erase(key)
		return {}
	return t

static func treaty_remaining_months(game: Node, faction_id: int) -> int:
	var t := get_treaty(game, faction_id)
	if t.is_empty():
		return 0
	return maxi(0, int(t.get("until", 0)) - int(game._campaign_month()))

static func is_non_aggression(game: Node, faction_id: int) -> bool:
	return not get_treaty(game, faction_id).is_empty()

static func is_allied(game: Node, faction_id: int) -> bool:
	return str(get_treaty(game, faction_id).get("type", "")) == "alliance"

static func active_treaty_count(game: Node) -> int:
	var state := ensure_state(game)
	var treaties: Dictionary = state["treaties"]
	var now: int = game._campaign_month()
	var count := 0
	for key in treaties.keys():
		if now < int(treaties[key].get("until", 0)):
			count += 1
		else:
			treaties.erase(key)
	return count

static func status_label(game: Node, faction_id: int) -> String:
	var t := get_treaty(game, faction_id)
	if not t.is_empty():
		var left := treaty_remaining_months(game, faction_id)
		return ("军事同盟 · 余 %d 月" if str(t.type) == "alliance" else "停战协定 · 余 %d 月") % left
	var rel := get_relation(game, faction_id)
	if rel >= 40:
		return "友善 (%+d)" % rel
	if rel >= 0:
		return "中立 (%+d)" % rel
	if rel >= -40:
		return "戒备 (%d)" % rel
	return "死敌 (%d)" % rel

static func status_color(game: Node, faction_id: int) -> Color:
	var t := get_treaty(game, faction_id)
	if not t.is_empty():
		return UITheme.JADE if str(t.type) == "alliance" else UITheme.BRASS
	var rel := get_relation(game, faction_id)
	if rel >= 35:
		return UITheme.JADE
	if rel >= 0:
		return UITheme.PAPER
	return UITheme.RUST

static func send_gift(game: Node, city_id: int, actor_id: int, target_faction: int) -> Dictionary:
	var code: int = game.bridge.exec_order(ORDER_DIPLO_SPEND, city_id, actor_id, GIFT_COST)
	if code != 0:
		return {"ok": false, "code": code, "msg": "府库资金不足 %d 金或太守体力不足 4 点。" % GIFT_COST}
	var next_rel := change_relation(game, target_faction, 22)
	game.save_campaign()
	return {"ok": true, "code": 0, "msg": "已遣使向%s赠礼 %d 金，双方好感度提升至 %+d！" % [
		game.ruler_name(target_faction), GIFT_COST, next_rel
	]}

static func sign_truce(game: Node, city_id: int, actor_id: int, target_faction: int) -> Dictionary:
	if get_relation(game, target_faction) < 0:
		return {"ok": false, "code": 5, "msg": "对方敌意尚深（好感需 ≥ 0），请先赠礼修好。"}
	var code: int = game.bridge.exec_order(ORDER_DIPLO_SPEND, city_id, actor_id, TRUCE_COST)
	if code != 0:
		return {"ok": false, "code": code, "msg": "府库资金不足 %d 金或太守体力不足 4 点。" % TRUCE_COST}
	var state := ensure_state(game)
	state["treaties"][str(target_faction)] = {
		"type": "truce",
		"until": int(game._campaign_month()) + TRUCE_MONTHS
	}
	change_relation(game, target_faction, 12)
	if not game.pending_invasion.is_empty() and int(game.pending_invasion.get("owner", 0)) == target_faction:
		game.pending_invasion.clear()
	game.log_chronicle("停战", "与【%s】缔结 %d 个月停战协定。" % [game.ruler_name(target_faction), TRUCE_MONTHS])
	game.save_campaign()
	return {"ok": true, "code": 0, "msg": "已与%s缔结 %d 个月停战协定，期间互不侵犯！" % [
		game.ruler_name(target_faction), TRUCE_MONTHS
	]}

static func sign_alliance(game: Node, city_id: int, actor_id: int, target_faction: int) -> Dictionary:
	if get_relation(game, target_faction) < 35:
		return {"ok": false, "code": 5, "msg": "缔结同盟需要好感度 ≥ 35，请先赠礼或停战建立互信。"}
	var code: int = game.bridge.exec_order(ORDER_DIPLO_SPEND, city_id, actor_id, ALLIANCE_COST)
	if code != 0:
		return {"ok": false, "code": code, "msg": "府库资金不足 %d 金或太守体力不足 4 点。" % ALLIANCE_COST}
	var state := ensure_state(game)
	state["treaties"][str(target_faction)] = {
		"type": "alliance",
		"until": int(game._campaign_month()) + ALLIANCE_MONTHS
	}
	change_relation(game, target_faction, 18)
	if not game.pending_invasion.is_empty() and int(game.pending_invasion.get("owner", 0)) == target_faction:
		game.pending_invasion.clear()
	game.log_chronicle("同盟", "与【%s】缔结 %d 个月军事同盟。" % [game.ruler_name(target_faction), ALLIANCE_MONTHS])
	game.save_campaign()
	return {"ok": true, "code": 0, "msg": "★ 已与%s缔结 %d 个月军事同盟！可随时邀其「联合夹击」共同敌城。" % [
		game.ruler_name(target_faction), ALLIANCE_MONTHS
	]}

static func request_joint_strike(game: Node, city_id: int, actor_id: int, ally_faction: int, enemy_city_id: int) -> Dictionary:
	if not is_allied(game, ally_faction):
		return {"ok": false, "code": 5, "msg": "需先与该势力缔结军事同盟方可发起联合夹击。"}
	var code: int = game.bridge.exec_order(ORDER_DIPLO_SPEND, city_id, actor_id, JOINT_STRIKE_COST)
	if code != 0:
		return {"ok": false, "code": code, "msg": "府库资金不足 %d 金或太守体力不足 4 点。" % JOINT_STRIKE_COST}
	game.apply_sabotage(enemy_city_id, "盟军牵制")
	var cname := str(game.bridge.get_city_info(enemy_city_id).get("name", "敌城"))
	game.save_campaign()
	return {"ok": true, "code": 0, "msg": "★ 盟友%s已出兵牵制【%s】！我军下次攻打该城开局士气 +12、战意 +30。" % [
		game.ruler_name(ally_faction), cname
	]}

static func induce_faction(game: Node, city_id: int, actor_id: int, target_faction: int, target_city_id: int) -> Dictionary:
	var res: int = CityManager.exec(CityManager.OrderCode.INDUCE, city_id, actor_id, target_city_id)
	if res == 0:
		var state := ensure_state(game)
		state["treaties"].erase(str(target_faction))
		game.log_chronicle("劝降", "不战而屈人之兵，成功劝降【%s】举族归顺！" % game.ruler_name(target_faction))
		game.save_campaign()
		return {"ok": true, "code": 0, "msg": "★ 不战而屈人之兵！%s举族归降，其全部城池与武将已并入我方版图！" % game.ruler_name(target_faction)}
	if res == 3:
		return {"ok": false, "code": res, "msg": "府库资金不足 60 金，无法遣使劝降。"}
	if res == 2:
		return {"ok": false, "code": res, "msg": "太守体力不足 4 点，请月结后再试。"}
	change_relation(game, target_faction, -12)
	game.save_campaign()
	return {"ok": false, "code": res, "msg": "%s断然拒绝劝降（仅限 ≤2 城弱小势力，且受我方太守智力影响），好感 -12。" % game.ruler_name(target_faction)}

static func on_attack_faction(game: Node, target_faction: int) -> String:
	if target_faction <= 0 or target_faction == game.player_faction:
		return ""
	var t := get_treaty(game, target_faction)
	var notice := ""
	if not t.is_empty():
		ensure_state(game)["treaties"].erase(str(target_faction))
		change_relation(game, target_faction, -45)
		for entry in game.faction_standings():
			var fid := int(entry.id)
			if fid != game.player_faction and fid != target_faction:
				change_relation(game, fid, -15)
		notice = "【背盟惩罚】我方主动撕毁与%s的条约，天下诸侯好感骤降 -15！" % game.ruler_name(target_faction)
	else:
		change_relation(game, target_faction, -20)
	return notice
