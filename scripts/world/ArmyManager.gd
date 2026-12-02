extends Node

## 战略地图 <-> 战斗地图 数据交换桥梁 (ArmyDispatch <-> BattleResult)

class ArmyDispatch:
	var commander_id: int = 0
	var src_city: int = 0
	var dst_city: int = 0
	var initial_arms: int = 0
	var remaining_arms: int = 0
	var casualties: int = 0
	var morale: int = 80
	var has_red_hare: bool = false
	var defending: bool = false
	var previous_owner := -1

var active_dispatch: ArmyDispatch = null
var campaign_report: Dictionary = {}
var replenishment_targets: Dictionary = {}

func dispatch_army(commander_id: int, src_city: int, dst_city: int, roster: Array = []) -> bool:
	if GameManager.bridge == null:
		return false
	var p: Dictionary = GameManager.bridge.get_person_info(commander_id)
	var d := ArmyDispatch.new()
	d.commander_id = commander_id
	d.src_city = src_city
	d.previous_owner = int(GameManager.bridge.get_city_info(dst_city).belong)
	d.dst_city = dst_city
	d.initial_arms = int(p.get("arms", 500))
	d.remaining_arms = d.initial_arms
	d.morale = 85 if bool(p.get("has_red_hare", false)) else 75
	d.has_red_hare = bool(p.get("has_red_hare", false))
	var bridge := GameManager.bridge
	var started: bool = bridge.start_battle(src_city, dst_city, commander_id) if roster.is_empty() \
		else bridge.start_battle_roster(src_city, dst_city, roster)
	if started:
		var deployed: Dictionary = GameManager.bridge.get_person_info(commander_id)
		d.initial_arms = int(deployed.get("arms", d.initial_arms))
		d.remaining_arms = d.initial_arms
		active_dispatch = d
		if d.previous_owner > 0 and d.previous_owner != GameManager.player_faction:
			CampaignDiplomacy.on_attack_faction(GameManager, d.previous_owner)
		GameManager.operations.record_battle(false)
		GameManager.battle_ui.clear()
		GameManager.save_campaign()
		EventBus.battle_started.emit(src_city, dst_city)
		GameAudio.play_sfx(&"march_order", -3.0)
		SceneManager.goto_scene("battle")
		return true
	return false

func apply_battle_result(result: int, remaining_arms: int, final_morale: int, title := "") -> Dictionary:
	var summary := {
		"result": result,
		"casualties": 0,
		"remaining_arms": remaining_arms,
		"morale": clampi(final_morale, 0, 100)
	}
	if active_dispatch != null:
		var bridge := GameManager.bridge
		active_dispatch.remaining_arms = maxi(0, remaining_arms)
		active_dispatch.casualties = maxi(0, active_dispatch.initial_arms - active_dispatch.remaining_arms)
		active_dispatch.morale = summary["morale"]
		summary["casualties"] = active_dispatch.casualties
		var source: Dictionary = GameManager.bridge.get_city_info(active_dispatch.src_city)
		var target: Dictionary = GameManager.bridge.get_city_info(active_dispatch.dst_city)
		var commander: Dictionary = GameManager.bridge.get_person_info(active_dispatch.commander_id)
		var squads: Array[Dictionary] = []
		var initial := 0
		var survivors := 0
		for index in range(int(bridge.get_battle_info().attacker_count)):
			var unit: Dictionary = bridge.get_battle_unit(index)
			var opening := maxi(int(unit.arms), int(unit.opening_arms))
			if index == 0:
				opening = maxi(opening, active_dispatch.initial_arms)
			var loss := opening - int(unit.arms)
			var horses_lost := loss if uses_horses(int(unit.arms_type)) else 0
			var id := int(unit.person_id)
			squads.append({"name": unit.name, "id": id, "type": unit.arms_type, "initial": opening,
				"remaining": unit.arms, "loss": loss, "horses_lost": horses_lost})
			replenishment_targets[str(id)] = {"strength": opening, "type": unit.arms_type}
			initial += opening
			survivors += int(unit.arms)
		summary["remaining_arms"] = survivors
		summary["casualties"] = initial - survivors
		campaign_report = summary.duplicate()
		var defending := active_dispatch.defending
		var resupply_city := active_dispatch.dst_city if result == 1 else active_dispatch.src_city
		var occupied := not defending and result == 1 and GameManager.owns_city(active_dispatch.dst_city)
		var captured_relic := ""
		var captured_captives: Array[String] = []
		var showdown_won := false
		if occupied:
			GameManager.operations.record_capture(GameManager, active_dispatch.dst_city, active_dispatch.previous_owner)
			GameManager.log_chronicle("攻城", "攻克【%s】，收入版图。" % str(target.get("name", "敌城")))
			WastelandEvents.evaluate_coalition(GameManager)
			if GameManager.showdown_target_city == active_dispatch.dst_city:
				GameManager.showdown_target_city = -1
				GameManager.finale.claim_showdown_victory(bridge, GameManager.owned_cities())
				GameManager.log_chronicle("终局", "会盟决战大捷！攻克反霸联军主城【%s】，定鼎天下！" % str(target.get("name", "敌城")))
				showdown_won = true
			# Prioritize seizing a named weapon held by defeated defenders in this battle
			var seized_id := -99
			var binfo: Dictionary = bridge.get_battle_info()
			var defeated_ids: Array[int] = []
			for u_idx in range(int(binfo.attacker_count), int(binfo.unit_count)):
				var du: Dictionary = bridge.get_battle_unit(u_idx)
				var dpid := int(du.get("person_id", -1))
				defeated_ids.append(dpid)
				# Capture routed non-ruler enemy defenders (65% chance)
				if dpid >= 0 and dpid + 1 != active_dispatch.previous_owner and int(du.get("arms", 0)) == 0:
					var roll := absi(dpid * 31 + active_dispatch.dst_city * 17 + int(bridge.get_month()) * 13) % 100
					if roll < 65 and GameManager.add_captive(dpid, active_dispatch.dst_city, active_dispatch.previous_owner):
						captured_captives.append(str(du.get("name", "")))
			for w: Dictionary in bridge.get_weapons():
				var wid := int(w.id)
				if int(w.holder) in defeated_ids and not (wid in GameManager.captured_relics):
					seized_id = wid
					break
			if seized_id != -99 and GameManager.grant_relic(seized_id):
				captured_relic = WastelandEvents.relic_name(bridge, seized_id)
				GameManager.log_chronicle("神兵", "攻克【%s】缴获传世神兵【%s】！" % [str(target.get("name", "敌城")), captured_relic])
			else:
				var tier: int = int(CityAtlas.profile_for(str(target.get("name", ""))).y)
				if tier >= CityAtlas.Tier.HUB or active_dispatch.previous_owner > 0:
					var rid := WastelandEvents.pick_unclaimed_relic(GameManager, active_dispatch.dst_city + int(bridge.get_month()) * 7)
					if rid != -99 and GameManager.grant_relic(rid):
						captured_relic = WastelandEvents.relic_name(bridge, rid)
						GameManager.log_chronicle("神兵", "攻克【%s】缴获传世神兵【%s】！" % [str(target.get("name", "敌城")), captured_relic])
			GameManager.queue_counterattack()
		if defending:
			if result == 1:
				GameManager.log_chronicle("守城", "坚守【%s】击退敌军进犯，城池安然无恙！" % str(source.get("name", "本城")))
			resupply_city = active_dispatch.src_city if result == 1 else int(commander.get("station", -1))
		campaign_report.merge({
			"title": title, "source_name": target.get("name", "") if defending else source.get("name", ""),
			"target_name": source.get("name", "") if defending else target.get("name", ""),
			"target": active_dispatch.dst_city, "commander_name": commander.get("name", ""),
			"initial_arms": initial, "squads": squads, "defending": defending, "resupply_city": resupply_city,
			"occupied": occupied, "origin": active_dispatch.src_city, "captured_relic": captured_relic,
			"captured_captives": captured_captives, "showdown_won": showdown_won
		})
		active_dispatch = null

	EventBus.battle_finished.emit(result)
	return summary

func respond_to_invasion(roster: Array) -> bool:
	if not GameManager.invasion_due():
		return false
	var threat := GameManager.pending_invasion
	var enemy := int(threat.source)
	var city := int(threat.target)
	var before := GameManager.city_owners()
	var bridge := GameManager.bridge
	if not bridge.start_defense(enemy, city, int(threat.owner), roster):
		return false
	GameManager.pending_invasion = {}
	if roster.is_empty():
		GameManager.record_rival_moves(before)
		GameManager.select_city(city)
		GameManager.commit_strategy_action()
		EventBus.story_updated.emit(bridge.get_story_info())
		return true

	var d := ArmyDispatch.new()
	d.commander_id = int(roster[0])
	d.src_city = city
	d.dst_city = enemy
	d.initial_arms = int(bridge.get_person_info(d.commander_id).arms)
	d.remaining_arms = d.initial_arms
	d.defending = true
	GameManager.operations.record_battle(true)
	active_dispatch = d
	GameManager.battle_ui.clear()
	GameManager.save_campaign()
	EventBus.battle_started.emit(enemy, city)
	SceneManager.goto_scene("battle")
	return true

func uses_horses(arms_type: int) -> bool:
	return arms_type == 0 or arms_type == 4


func clear_campaign_report() -> void:
	active_dispatch = null
	campaign_report = {}
	replenishment_targets = {}


func checkpoint_data() -> Dictionary:
	var data := {"report": campaign_report, "replenishment_targets": replenishment_targets}
	if active_dispatch != null:
		data["dispatch"] = {
			"commander": active_dispatch.commander_id, "source": active_dispatch.src_city,
			"target": active_dispatch.dst_city, "initial_arms": active_dispatch.initial_arms,
			"morale": active_dispatch.morale, "defending": active_dispatch.defending, "previous_owner": active_dispatch.previous_owner
		}
	return data

func restore_checkpoint(data: Dictionary) -> void:
	clear_campaign_report()
	campaign_report = data.get("report", {})
	replenishment_targets = data.get("replenishment_targets", {})
	var dispatch: Dictionary = data.get("dispatch", {})
	if not dispatch.is_empty() and GameManager.bridge.get_battle_info().get("active", false):
		active_dispatch = ArmyDispatch.new()
		active_dispatch.commander_id = int(dispatch.commander)
		var commander: Dictionary = GameManager.bridge.get_person_info(active_dispatch.commander_id)
		active_dispatch.has_red_hare = bool(commander.get("has_red_hare", false))
		active_dispatch.src_city = int(dispatch.source)
		active_dispatch.dst_city = int(dispatch.target)
		active_dispatch.initial_arms = int(dispatch.initial_arms)
		active_dispatch.morale = int(dispatch.morale)
		active_dispatch.defending = bool(dispatch.get("defending", false))
		active_dispatch.previous_owner = int(dispatch.get("previous_owner",
			GameManager.bridge.get_city_info(active_dispatch.dst_city).get("belong", -1)))
