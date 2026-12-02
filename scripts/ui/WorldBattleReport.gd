extends RefCounted
class_name WorldBattleReport

static func present(hud: WorldHUD, interface_root: Control) -> void:
	var report := ArmyManager.campaign_report
	if report.is_empty():
		return
	var victory := int(report.result) == 1
	var resupply_city := int(report.get("resupply_city", report.target if victory else GameManager.selected_city))
	var lines: PackedStringArray = ["%s → %s" % [report.source_name, report.target_name], ""]
	var first_loss := -1
	for squad: Dictionary in report.get("squads", []):
		var row := "%s · %s    出战 %d，剩余 %d，损失 %d" % [
			squad.name, BattlePiece.troop_name(int(squad.type)), squad.initial, squad.remaining, squad.loss
		]
		if int(squad.horses_lost) > 0:
			row += "，失马 %d" % int(squad.horses_lost)
		lines.append(row)
		if first_loss < 0 and int(squad.loss) > 0:
			first_loss = int(squad.id)
	if lines.size() == 2:
		lines.append("%s出战 %d 人，损失 %d 人，剩余 %d 人。" % [
			report.commander_name, report.initial_arms, report.casualties, report.remaining_arms
		])
	lines.append("")
	var can_resupply := GameManager.owns_city(resupply_city)
	var occupied := can_resupply and bool(report.get("occupied", false))
	var limited := int(GameManager.bridge.get_sortie_status().limit) > 0
	if occupied:
		GameManager.select_city(resupply_city)
		var city: Dictionary = GameManager.bridge.get_city_info(resupply_city)
		lines.append("接管%s · 民忠 %d · 驻军 %d · 存粮 %d · 预备兵 %d" % [
			city.name, city.people_devotion, CampaignOperations.garrison(GameManager.bridge, resupply_city), city.food, city.mothball_arms])
		var relic_name := str(report.get("captured_relic", ""))
		if not relic_name.is_empty():
			lines.append("战利品 · 缴获神兵【%s】（神兵库 %d / 13，全军士气 +%d）" % [relic_name, GameManager.captured_relics.size(), GameManager.relic_morale_bonus()])
		var captured_captives: Array = report.get("captured_captives", [])
		if not captured_captives.is_empty():
			lines.append("俘虏敌将 · %s（可前往人事窗口劝降、释放或索要赎金）" % "、".join(PackedStringArray(captured_captives)))
		if bool(report.get("showdown_won", false)):
			lines.append("会盟大捷 · 荡平反霸联军主城，天下归心。")
		var threat := GameManager.pending_invasion
		if int(threat.get("target", -1)) == resupply_city:
			lines.append("军情 · %s约 %d 人，下次月结抵达。" % [GameManager.ruler_name(int(threat.owner)), threat.troops])
		lines.append("参战部队下月恢复出征。可先整军、调粮或准备下一条行军路线。" if limited else
			"可留守补员、从连通城池调粮，或继续出征。")
	elif can_resupply:
		lines.append("到%s按各队损失补员。" % GameManager.bridge.get_city_info(resupply_city).name)
	elif bool(report.get("defending", false)):
		lines.append("我方领地已失守。")
	var can_continue := occupied and not CityManager.attack_targets(resupply_city).is_empty() \
		and CityManager.can_issue_order(resupply_city, GameManager.actor_for_city(resupply_city))
	var action := "返回地图"
	if can_continue:
		action = "筹备下一战" if limited else "继续出征"
	if can_resupply and not occupied:
		action = "前往整军"
	var dialog := TutorialGuideSystem.show_dialog(interface_root, "接管城池 · " + report.title if occupied else report.title,
		"\n".join(lines), action)
	if occupied:
		dialog.add_button("留守整军", true, "garrison")
		var supply := dialog.add_button("调拨粮草", true, "supply")
		supply.disabled = GameManager.bridge.get_supply_destinations(resupply_city).is_empty()
		var captured_list: Array = report.get("captured_captives", [])
		if not captured_list.is_empty():
			dialog.add_button("处置俘虏", true, "captives")
		dialog.custom_action.connect(func(custom_key: StringName):
			dialog.hide()
			dialog.queue_free()
			hud._acknowledge_report()
			if custom_key == &"garrison":
				hud._open_military.call_deferred(-1, first_loss)
			elif custom_key == &"supply":
				hud._open_food_to.call_deferred(resupply_city)
			elif custom_key == &"captives":
				hud._open_personnel.call_deferred(1)
		)
	dialog.confirmed.connect(func():
		dialog.hide()
		if can_resupply:
			GameManager.select_city(resupply_city)
		hud._acknowledge_report()
		if can_continue:
			hud._show_targets.call_deferred()
		elif can_resupply and not occupied:
			hud._open_military.call_deferred(-1, first_loss)
	)
	dialog.canceled.connect(hud._acknowledge_report)
