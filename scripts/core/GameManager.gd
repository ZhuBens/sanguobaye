extends Node

const CAMPAIGN_DATA := "res://data/runtime/dat.lib.orig"

var bridge: Node = null
var selected_city: int = 0
var selected_actor: int = -1
var player_faction: int = 6
var tutorial := TutorialGuideSystem.new()
var period_id := 1
var city_policies: Dictionary = {}
var latest_policy_report := ""
var latest_harvest_losses: Dictionary = {}
var rival_history: Array[Dictionary] = []
var pending_invasion: Dictionary = {}
var autosave_enabled := false
var checkpoint_failed := false
var checkpoint_recovered := false
var battle_ui: Dictionary = {}
enum Difficulty { NORMAL, HARD, WASTELAND }
const DIFFICULTY_NAMES := ["标准难度", "铁血困难", "废土炼狱"]
enum CitySpecialty { NONE, ARMORY, GRANARY, FORTRESS }
const SPECIALTY_NAMES := ["未改造", "重甲工坊（出征战意+20）", "战备粮仓（季度防灾强化）", "前线堡垒（守城士气+15/战意+35）"]

var training_battle := false
var finale := CampaignFinale.new()
var operations := CampaignOperations.new()
var ruler_level := 1
var ruler_promotion_month := -1
var difficulty := Difficulty.NORMAL
var coalition_level := 0
const ORDER_ASSIGN_WEAPON := 201
const ORDER_RELEASE_CAPTIVE := 202
const ORDER_RANSOM_CAPTIVE := 203
const UNASSIGNED_PERSON := 65535

var captured_relics: Array[int] = []
var weapon_assignments: Dictionary = {}
var captives: Array[Dictionary] = []
var diplomacy: Dictionary = {}
var logistics: Dictionary = {"enabled": false, "frontline_city": -1}
var showdown_target_city := -1
var chronicle: Array[Dictionary] = []
var history_stats: Array[Dictionary] = []
var seen_events: Array[String] = []
var event_morale_bonus := 0
var city_specialties: Dictionary = {}
var sabotaged_cities: Dictionary = {}
var stratagem_used_month := -1
var pending_quarter_event: Dictionary = {}
var last_coalition_notice := ""

func _ready() -> void:
	if ClassDB.class_exists(&"BayeBridge"):
		bridge = ClassDB.instantiate(&"BayeBridge")
		add_child(bridge)
		bridge.connect("game_event", func(tag: String, a: int, b: int):
			if tag == "civic.harvest_loss":
				latest_harvest_losses[str(a)] = b
			EventBus.c_event_received.emit(tag, a, b)
		)

func start_new_game(period: int = 1, player_king: int = 6, guided := false, pace := CampaignFinale.Pace.STANDARD, diff := Difficulty.NORMAL) -> bool:
	if bridge == null:
		return false
	var ok: bool = bridge.load_period_bytes(FileAccess.get_file_as_bytes(CAMPAIGN_DATA), period, player_king)
	if ok:
		period_id = period
		difficulty = clampi(diff, Difficulty.NORMAL, Difficulty.WASTELAND)
		coalition_level = 0
		captured_relics.clear()
		weapon_assignments.clear()
		captives.clear()
		diplomacy.clear()
		logistics = {"enabled": false, "frontline_city": -1}
		showdown_target_city = -1
		chronicle.clear()
		history_stats.clear()
		seen_events.clear()
		event_morale_bonus = 0
		city_specialties.clear()
		sabotaged_cities.clear()
		stratagem_used_month = -1
		pending_quarter_event.clear()
		last_coalition_notice = ""
		training_battle = false
		autosave_enabled = false
		checkpoint_failed = false
		checkpoint_recovered = false
		city_policies.clear()
		latest_policy_report = ""
		latest_harvest_losses.clear()
		rival_history.clear()
		pending_invasion.clear()
		battle_ui.clear()
		finale = CampaignFinale.new()
		finale.pace = pace
		ruler_level = 1
		ruler_promotion_month = -1
		player_faction = player_king
		var opening_city := 0
		for city_id in range(bridge.get_city_count()):
			if owns_city(city_id):
				opening_city = city_id
				break
		var target := -1
		if guided:
			for city_id in range(bridge.get_city_count()):
				if not owns_city(city_id):
					continue
				for neighbor: int in bridge.get_city_neighbors(city_id):
					if not owns_city(neighbor):
						opening_city = city_id
						target = neighbor
						break
				if target >= 0:
					break
			if period == 1 and player_king == 6:
				for neighbor: int in bridge.get_city_neighbors(opening_city):
					if not owns_city(neighbor) and bridge.get_city_info(neighbor).get("name", "") == "汉中":
						target = neighbor
						break
		tutorial.reset(guided, opening_city, target)
		operations = CampaignOperations.new()
		operations.begin(self)
		ArmyManager.clear_campaign_report()
		select_city(opening_city)
		EventBus.story_updated.emit(bridge.get_story_info())
	return ok

func start_training_battle(front_type: int) -> bool:
	const HOME := 8
	const TARGET := 14
	const FRONT := 5
	const BOW := 58
	if not start_new_game(1, 6, true):
		return false
	if bridge.muster_squad(HOME, FRONT, front_type, 100) != 0 or bridge.muster_squad(HOME, BOW, 2, 100) != 0:
		return false
	if not bridge.start_battle_roster(HOME, TARGET, [FRONT, BOW]):
		return false
	for formation in [[Vector2i(1, 0), Vector2i(1, 1)], [Vector2i(3, 0), Vector2i(2, 2)]]:
		if not bridge.battle_move(0, formation[0].x, formation[0].y) \
				or not bridge.battle_move(1, formation[1].x, formation[1].y) \
				or bridge.battle_end_bout() != 0:
			return false
	training_battle = true
	return true

func leave_training_battle() -> void:
	training_battle = false
	battle_ui.clear()
	InputManager.has_selection = false
	SceneManager.goto_scene("menu")

func owns_city(city_id: int) -> bool:
	return bridge != null and city_id >= 0 and city_id < bridge.get_city_count() \
		and int(bridge.get_city_info(city_id).get("belong", 0)) == player_faction

func owned_cities() -> Array[int]:
	var result: Array[int] = []
	for city in range(bridge.get_city_count()):
		if owns_city(city):
			result.append(city)
	return result

func city_owners() -> PackedInt32Array:
	var owners := PackedInt32Array()
	for id in range(bridge.get_city_count()):
		owners.append(int(bridge.get_city_info(id).get("belong", 0)))
	return owners

func record_rival_moves(before: PackedInt32Array) -> void:
	var owners := city_owners()
	for city_id in range(owners.size()):
		if owners[city_id] <= 0 or owners[city_id] == player_faction or owners[city_id] == before[city_id]:
			continue
		rival_history.push_front({
			"city": city_id, "owner": owners[city_id], "previous": before[city_id],
			"month": _campaign_month()
		})
		if rival_history.size() > 12:
			rival_history.pop_back()

func latest_rival_moves() -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	for move: Dictionary in rival_history:
		if int(move.month) != _campaign_month():
			break
		moves.append(move)
	return moves

func faction_standings() -> Array[Dictionary]:
	var owners := city_owners()
	var factions := {}
	for city_id in range(owners.size()):
		var owner := owners[city_id]
		if owner <= 0:
			continue
		if not factions.has(owner):
			factions[owner] = {"id": owner, "cities": 0, "border": 0, "change": 0, "city": city_id}
		factions[owner].cities += 1
		if owner != player_faction:
			for neighbor: int in bridge.get_city_neighbors(city_id):
				if owners[neighbor] == player_faction:
					factions[owner].border += 1
					break
	for move in latest_rival_moves():
		var winner := int(move.owner)
		var loser := int(move.previous)
		if factions.has(winner):
			factions[winner].change += 1
		if factions.has(loser):
			factions[loser].change -= 1
	var standings: Array[Dictionary] = []
	standings.assign(factions.values())
	standings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.id < b.id if a.cities == b.cities else a.cities > b.cities)
	var rank := 0
	for i in range(standings.size()):
		if i == 0 or standings[i].cities != standings[i - 1].cities:
			rank = i + 1
		standings[i].rank = rank
	return standings

func faction_resources() -> Dictionary:
	var totals := {"cities": 0, "money": 0, "food": 0, "mothball_arms": 0, "horses": 0}
	for id in range(bridge.get_city_count()):
		var city: Dictionary = bridge.get_city_info(id)
		if int(city.belong) == player_faction:
			totals.cities += 1
			totals.money += int(city.money)
			totals.food += int(city.food)
			totals.mothball_arms += int(city.mothball_arms)
			totals.horses += int(city.horses)
	return totals

func ruler_resources() -> Dictionary:
	var totals := faction_resources()
	totals["troops"] = totals.mothball_arms
	for city_id in owned_cities():
		for actor_id: int in bridge.get_city_commanders(city_id):
			var actor: Dictionary = bridge.get_person_info(actor_id)
			var troops := int(actor.arms)
			totals.troops += troops
			if ArmyManager.uses_horses(int(actor.arms_type)):
				totals.horses += troops
	for order: Dictionary in bridge.get_travel_orders():
		if not bool(order.preparation):
			var traveling: Dictionary = bridge.get_person_info(int(order.actor))
			var troops := int(traveling.arms)
			totals.troops += troops
			if ArmyManager.uses_horses(int(traveling.arms_type)):
				totals.horses += troops
	return totals

func is_ruler_promotion_month() -> bool:
	return ruler_promotion_month == _campaign_month()

func _campaign_month() -> int:
	return int(bridge.get_year()) * 12 + int(bridge.get_month())

func invasion_due() -> bool:
	return not pending_invasion.is_empty() and _campaign_month() >= int(pending_invasion.due)

func update_invasion() -> void:
	if not pending_invasion.is_empty():
		_validate_invasion()
		return
	if tutorial.enabled and int(bridge.get_story_info().chapter) < 3:
		return
	queue_counterattack()
	if pending_invasion.is_empty():
		var cand: Dictionary = bridge.plan_invasion()
		if not cand.is_empty() and not CampaignDiplomacy.is_non_aggression(self, int(cand.get("owner", 0))):
			pending_invasion = cand
			pending_invasion["due"] = _campaign_month() + 1

func queue_counterattack() -> void:
	_validate_invasion()
	if not pending_invasion.is_empty():
		return
	var cand := operations.counterattack(self)
	if not cand.is_empty() and not CampaignDiplomacy.is_non_aggression(self, int(cand.get("owner", 0))):
		pending_invasion = cand
		pending_invasion["due"] = _campaign_month() + 1

func _validate_invasion() -> void:
	if pending_invasion.is_empty() or bridge.get_battle_info().active:
		return
	var source := int(pending_invasion.source)
	var target := int(pending_invasion.target)
	if not bridge.invasion_ready(source, target, int(pending_invasion.owner)):
		pending_invasion.clear()
	elif bool(pending_invasion.get("counterattack", false)) and not invasion_due():
		var strength := CampaignOperations.field_strength(bridge, source)
		if strength <= 70 + CampaignOperations.garrison(bridge, target, 2):
			pending_invasion.clear()
			EventBus.counterattack_withdrawn.emit(target)
		else:
			pending_invasion.troops = strength

func _update_ruler_level() -> void:
	if ruler_level >= RulerRank.max_level() or bridge.get_battle_info().get("active", false):
		return
	var reached := RulerRank.qualified_level(ruler_resources(), ruler_level)
	if reached > ruler_level:
		ruler_level = reached
		ruler_promotion_month = _campaign_month()
		log_chronicle("晋升", "威望日隆，君主晋升至第 %d 级！" % ruler_level)

func commit_strategy_action(settled_month := false, action := "") -> void:
	selected_actor = actor_for_city(selected_city)
	if tutorial.enabled and int(bridge.get_story_info().battles_won) > 0:
		tutorial.enabled = false
	_validate_invasion()
	_update_ruler_level()
	if not training_battle and not bridge.get_battle_info().active:
		if settled_month:
			operations.record_month()
		operations.record_order(action)
		operations.update(self)
		finale.update(bridge, owned_cities(), settled_month)
	save_campaign()

func actor_for_city(city_id: int) -> int:
	if not owns_city(city_id):
		return -1
	var city: Dictionary = bridge.get_city_info(city_id)
	var satrap_id := int(city.get("satrap_id", -1))
	if satrap_id >= 0 and int(bridge.get_person_info(satrap_id).get("station", -1)) == city_id:
		return satrap_id
	var local: Array = bridge.get_city_commanders(city_id)
	if not local.is_empty():
		return int(local[0])
	var ruler: Dictionary = bridge.get_person_info(player_faction - 1)
	return player_faction - 1 if int(ruler.get("station", -1)) >= 0 else -1

func select_city(city_id: int) -> void:
	selected_city = city_id
	selected_actor = actor_for_city(city_id)
	EventBus.city_selected.emit(city_id)

func set_policy(city_id: int, policy: int) -> void:
	if not owns_city(city_id):
		return
	if policy == InteriorSystem.AutoPolicy.MANUAL:
		city_policies.erase(str(city_id))
	else:
		city_policies[str(city_id)] = policy
	save_campaign()

func policy_for(city_id: int) -> int:
	return clampi(int(city_policies.get(str(city_id), 0)), 0, InteriorSystem.POLICY_NAMES.size() - 1)

func run_monthly_policies() -> void:
	var completed := 0
	var scheduled := 0
	var bought_horses := 0
	var granary_governed := 0
	var delayed := {}
	for id in owned_cities():
		if city_specialty_for(id) == CitySpecialty.GRANARY:
			var g_city: Dictionary = bridge.get_city_info(id)
			var g_actor := actor_for_city(id)
			if g_actor >= 0 and (int(g_city.get("avoid_calamity", 100)) < 90 or int(g_city.get("state", 0)) != CityManager.CivicState.NORMAL):
				if bridge.exec_order(CityManager.OrderCode.GOVERN, id, g_actor, 0) == 0:
					granary_governed += 1
		var policy := policy_for(id)
		if policy == InteriorSystem.AutoPolicy.MANUAL:
			continue
		scheduled += 1
		var action := InteriorSystem.run_auto_interior(id, actor_for_city(id), policy, false)
		if action == "buy_horses" or action in InteriorSystem.ACTION_NAMES.values():
			completed += 1
			bought_horses += int(action == "buy_horses")
		else:
			delayed[action] = int(delayed.get(action, 0)) + 1
	latest_policy_report = "方针已执行 %d 城，%d 城暂缓。" % [completed, scheduled - completed] \
		if scheduled > 0 else "暂无执行月度方针的城池。"
	var notes := PackedStringArray()
	if granary_governed > 0:
		notes.append("%d 座战备粮仓已自动强化防灾" % granary_governed)
	if bought_horses > 0:
		notes.append("%d 城已购马，待下月配兵" % bought_horses)
	var reasons := {
		"no_commander": "无驻城武将", "unfunded_horses": "缺马且购马资金不足",
		"insufficient_money": "府库不足", "idle": "本月无需调整或条件未满足"
	}
	for reason: String in reasons:
		if delayed.has(reason):
			notes.append("%d 城%s" % [delayed[reason], reasons[reason]])
	if not notes.is_empty():
		latest_policy_report += " " + "，".join(notes) + "。"
	var logi_msg := EndgameLogistics.run_monthly_logistics(self)
	if not logi_msg.is_empty():
		latest_policy_report = logi_msg if scheduled == 0 else (latest_policy_report + " " + logi_msg)

func campaign_name() -> String:
	return CampaignCatalogue.NAMES[period_id - 1]

func faction_name() -> String:
	return ruler_name(player_faction)

func ruler_name(owner: int) -> String:
	return CampaignCatalogue.ruler_display_name(bridge.get_person_info(owner - 1).get("name", "未知"))

func _campaign_metadata() -> Dictionary:
	return {
		"period": period_id, "faction": faction_name(), "year": bridge.get_year(), "month": bridge.get_month(),
		"cities_count": owned_cities().size(),
		"city": selected_city, "guided": tutorial.enabled, "training_city": tutorial.training_city,
		"training_target": tutorial.training_target, "policies": city_policies, "policy_report": latest_policy_report,
		"harvest_losses": latest_harvest_losses,
		"rival_history": rival_history,
		"pending_invasion": pending_invasion,
		"in_battle": bridge.get_battle_info().get("active", false), "army": ArmyManager.checkpoint_data(),
		"battle_ui": battle_ui, "finale": finale.checkpoint(), "operations": operations.checkpoint(), "ruler_level": ruler_level, "ruler_promotion_month": ruler_promotion_month,
		"difficulty": difficulty, "coalition_level": coalition_level, "captured_relics": captured_relics, "weapon_assignments": weapon_assignments, "captives": captives, "diplomacy": diplomacy, "logistics": logistics, "chronicle": chronicle, "history_stats": history_stats, "seen_events": seen_events, "event_morale_bonus": event_morale_bonus,
		"city_specialties": city_specialties, "sabotaged_cities": sabotaged_cities, "stratagem_used_month": stratagem_used_month
	}

func log_chronicle(tag: String, text: String) -> void:
	if bridge == null or text.is_empty():
		return
	chronicle.append({
		"year": bridge.get_year(), "month": bridge.get_month(), "tag": tag, "text": text
	})
	if chronicle.size() > 120:
		chronicle.pop_front()

func record_monthly_snapshot() -> void:
	if bridge == null:
		return
	var owned := owned_cities()
	var troops := 0
	for cid in owned:
		troops += CampaignOperations.garrison(bridge, cid)
	history_stats.append({
		"year": bridge.get_year(), "month": bridge.get_month(), "cities": owned.size(), "troops": troops
	})
	if history_stats.size() > 60:
		history_stats.pop_front()

func save_campaign(force := false) -> bool:
	if training_battle:
		return false
	if not autosave_enabled and not force:
		return true
	if bridge == null or bridge.get_city_count() == 0:
		return false
	autosave_enabled = true
	checkpoint_failed = not SaveManager.record_campaign(bridge, _campaign_metadata())
	return not checkpoint_failed

func save_campaign_to_slot(slot_idx: int, custom_label := "") -> bool:
	if training_battle or bridge == null or bridge.get_city_count() == 0:
		return false
	return SaveManager.record_campaign_slot(slot_idx, bridge, _campaign_metadata(), custom_label)

func grant_relic(relic_id: int) -> bool:
	if relic_id in captured_relics:
		return false
	captured_relics.append(relic_id)
	if relic_id >= 0 and bridge != null:
		var weapons: Array = bridge.get_weapons()
		for w: Dictionary in weapons:
			if int(w.id) == relic_id:
				var holder := int(w.holder)
				var holder_belong := int(bridge.get_person_info(holder).get("belong", 0)) if holder >= 0 else 0
				if holder_belong != player_faction:
					assign_weapon(relic_id, -1, false)
				break
	return true

func assign_weapon(weapon_id: int, person_id: int, persist := true) -> bool:
	if bridge == null or weapon_id < 0 or weapon_id >= 11:
		return false
	var target := UNASSIGNED_PERSON if person_id < 0 else person_id
	if bridge.exec_order(ORDER_ASSIGN_WEAPON, weapon_id, target, 0) != 0:
		return false
	if person_id >= 0:
		for k in weapon_assignments.keys():
			if int(weapon_assignments[k]) == person_id:
				weapon_assignments[k] = -1
	weapon_assignments[str(weapon_id)] = person_id
	if persist:
		save_campaign()
	return true

func can_manage_weapon(weapon_id: int) -> bool:
	if bridge == null or weapon_id < 0 or weapon_id >= 11:
		return false
	if weapon_id in captured_relics:
		return true
	for w: Dictionary in bridge.get_weapons():
		if int(w.id) == weapon_id:
			var holder := int(w.holder)
			return holder >= 0 and int(bridge.get_person_info(holder).get("belong", 0)) == player_faction
	return false

func player_generals() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if bridge == null:
		return list
	for cid in owned_cities():
		var cname := str(bridge.get_city_info(cid).get("name", ""))
		for pid: int in bridge.get_city_commanders(cid):
			var p: Dictionary = bridge.get_person_info(pid)
			list.append({"id": pid, "name": str(p.get("name", "")), "force": int(p.get("force", 0)), "city": cname})
	list.sort_custom(func(a: Dictionary, b: Dictionary): return a.force > b.force)
	return list

func add_captive(person_id: int, city_id: int, origin_owner: int) -> bool:
	if bridge == null or person_id < 0:
		return false
	for c in captives:
		if int(c.get("id", -1)) == person_id:
			return false
	var p: Dictionary = bridge.get_person_info(person_id)
	if p.is_empty():
		return false
	captives.append({
		"id": person_id, "name": str(p.get("name", "敌将")),
		"force": int(p.get("force", 0)), "iq": int(p.get("iq", 0)),
		"city": city_id, "origin_owner": origin_owner
	})
	return true

func remove_captive(person_id: int) -> void:
	for i in range(captives.size() - 1, -1, -1):
		if int(captives[i].get("id", -1)) == person_id:
			captives.remove_at(i)

func surrender_captive(city_id: int, actor_id: int, captive_id: int) -> int:
	if bridge == null or not owns_city(city_id) or actor_id < 0:
		return 1
	var cap_name := str(bridge.get_person_info(captive_id).get("name", "敌将"))
	var city_name := str(bridge.get_city_info(city_id).get("name", "本城"))
	var res: int = bridge.exec_order(CityManager.OrderCode.SURRENDER, city_id, actor_id, captive_id)
	if res == 0:
		remove_captive(captive_id)
		log_chronicle("招降", "劝降战俘【%s】归顺我方，入驻【%s】效力。" % [cap_name, city_name])
		commit_strategy_action(false, "surrender")
		EventBus.story_updated.emit(bridge.get_story_info())
	return res

func release_captive(city_id: int, captive_id: int) -> bool:
	if bridge == null or not owns_city(city_id):
		return false
	var orig_faction := int(bridge.get_person_info(captive_id).get("belong", 0))
	if bridge.exec_order(ORDER_RELEASE_CAPTIVE, city_id, 0, captive_id) != 0:
		return false
	if orig_faction > 0 and orig_faction != player_faction:
		CampaignDiplomacy.change_relation(self, orig_faction, 15)
	remove_captive(captive_id)
	commit_strategy_action(false, "release")
	EventBus.story_updated.emit(bridge.get_story_info())
	return true

func ransom_captive(city_id: int, captive_id: int) -> int:
	if bridge == null or not owns_city(city_id):
		return -1
	var before_gold := int(bridge.get_city_info(city_id).get("money", 0))
	if bridge.exec_order(ORDER_RANSOM_CAPTIVE, city_id, 0, captive_id) != 0:
		return -1
	var gained := int(bridge.get_city_info(city_id).get("money", 0)) - before_gold
	remove_captive(captive_id)
	commit_strategy_action(false, "ransom")
	EventBus.story_updated.emit(bridge.get_story_info())
	return gained

func relic_morale_bonus() -> int:
	return mini(30, captured_relics.size() * 3) + event_morale_bonus

func city_specialty_for(city_id: int) -> int:
	return clampi(int(city_specialties.get(str(city_id), 0)), 0, CitySpecialty.FORTRESS)

func set_city_specialty(city_id: int, spec: int) -> void:
	if not owns_city(city_id):
		return
	if spec <= 0:
		city_specialties.erase(str(city_id))
	else:
		city_specialties[str(city_id)] = clampi(spec, 0, CitySpecialty.FORTRESS)
	save_campaign()

func apply_sabotage(city_id: int, tag: String) -> void:
	sabotaged_cities[str(city_id)] = tag
	stratagem_used_month = _campaign_month()
	save_campaign()

func consume_sabotage(city_id: int) -> String:
	var key := str(city_id)
	if sabotaged_cities.has(key):
		var tag := str(sabotaged_cities[key])
		sabotaged_cities.erase(key)
		return tag
	return ""

func resume_campaign_from_slot(slot_idx: int) -> String:
	if bridge == null:
		return ""
	var data := SaveManager.restore_campaign_slot(slot_idx, bridge)
	if data.is_empty():
		return ""
	return _apply_restored_campaign(data)

func resume_campaign() -> String:
	if bridge == null:
		return ""
	var data := SaveManager.restore_campaign(bridge)
	if data.is_empty():
		return ""
	return _apply_restored_campaign(data)

func _apply_restored_campaign(data: Dictionary) -> String:
	training_battle = false
	period_id = bridge.get_period()
	player_faction = bridge.get_player_king()
	var guided := bool(data.get("guided", false)) and int(bridge.get_story_info().battles_won) == 0
	tutorial.reset(guided, int(data.get("training_city", -1)), int(data.get("training_target", -1)))
	city_policies = data.get("policies", {})
	battle_ui = data.get("battle_ui", {})
	ruler_level = clampi(int(data.get("ruler_level", 1)), 1, RulerRank.max_level())
	ruler_promotion_month = int(data.get("ruler_promotion_month", -1))
	difficulty = clampi(int(data.get("difficulty", Difficulty.NORMAL)), Difficulty.NORMAL, Difficulty.WASTELAND)
	coalition_level = clampi(int(data.get("coalition_level", 0)), 0, 2)
	event_morale_bonus = clampi(int(data.get("event_morale_bonus", 0)), 0, 25)
	captured_relics.clear()
	for rid in data.get("captured_relics", []):
		captured_relics.append(int(rid))
	weapon_assignments.clear()
	var saved_weapons: Dictionary = data.get("weapon_assignments", {})
	for wid_key in saved_weapons:
		var wid := int(wid_key)
		var pid := int(saved_weapons[wid_key])
		weapon_assignments[str(wid)] = pid
		bridge.exec_order(ORDER_ASSIGN_WEAPON, wid, UNASSIGNED_PERSON if pid < 0 else pid, 0)
	captives.clear()
	for c in data.get("captives", []):
		if c is Dictionary:
			captives.append(c)
	diplomacy = data.get("diplomacy", {}).duplicate(true) if data.get("diplomacy") is Dictionary else {}
	logistics = data.get("logistics", {"enabled": false, "frontline_city": -1}).duplicate(true) if data.get("logistics") is Dictionary else {"enabled": false, "frontline_city": -1}
	showdown_target_city = -1
	chronicle.clear()
	for ev in data.get("chronicle", []):
		if ev is Dictionary:
			chronicle.append(ev)
	history_stats.clear()
	for st in data.get("history_stats", []):
		if st is Dictionary:
			history_stats.append(st)
	seen_events.clear()
	for eid in data.get("seen_events", []):
		seen_events.append(str(eid))
	city_specialties = data.get("city_specialties", {})
	sabotaged_cities = data.get("sabotaged_cities", {})
	stratagem_used_month = int(data.get("stratagem_used_month", -1))
	pending_quarter_event.clear()
	last_coalition_notice = ""
	if not data.has("ruler_level"):
		_update_ruler_level()
	latest_policy_report = data.get("policy_report", "")
	latest_harvest_losses = data.get("harvest_losses", {})
	rival_history.clear()
	for move: Dictionary in data.get("rival_history", []):
		rival_history.append({
			"city": int(move.city), "owner": int(move.owner), "previous": int(move.previous),
			"month": int(move.month)
		})
	pending_invasion = data.get("pending_invasion", {})
	_validate_invasion()
	finale = CampaignFinale.new()
	finale.restore(data.get("finale", {}))
	operations = CampaignOperations.new()
	operations.restore(data.get("operations", {}))
	if not bridge.get_battle_info().active:
		finale.update(bridge, owned_cities(), false)
	ArmyManager.restore_checkpoint(data.get("army", {}))
	select_city(clampi(int(data.get("city", 0)), 0, bridge.get_city_count() - 1))
	autosave_enabled = true
	checkpoint_failed = false
	checkpoint_recovered = bool(data.get("used_backup", false))
	return "battle" if bridge.get_battle_info().get("active", false) else "world"
