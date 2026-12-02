extends RefCounted
class_name EnemyStrikePanel

var card: PanelContainer
var info_label: Label
var strike_btn: Button
var sabotage_morale_btn: Button
var sabotage_supply_btn: Button
var source_city := -1
var specialty_row: HBoxContainer
var specialty_picker: OptionButton

var _on_strike: Callable
var _on_report: Callable
var _on_refresh: Callable

func mount(launch_row: Control, on_strike: Callable, on_report: Callable, on_refresh: Callable) -> void:
	_on_strike = on_strike
	_on_report = on_report
	_on_refresh = on_refresh

	card = PanelContainer.new()
	card.name = "EnemyStrikeCard"
	card.visible = false
	var box_style := UITheme.card_surface(UITheme.RUST, UITheme.INK, 10, 3)
	box_style.border_width_left = 4
	card.add_theme_stylebox_override("panel", box_style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	card.add_child(stack)
	UITheme.make_section_heading(stack, "快捷攻城与计略", UITheme.RUST, 14)

	info_label = Label.new()
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.add_theme_font_size_override("font_size", 13)
	info_label.add_theme_color_override("font_color", UITheme.PAPER)
	stack.add_child(info_label)

	strike_btn = Button.new()
	strike_btn.name = "QuickStrike"
	strike_btn.custom_minimum_size = Vector2(0, 40)
	strike_btn.theme_type_variation = &"PrimaryButton"
	strike_btn.pressed.connect(_trigger_strike)
	stack.add_child(strike_btn)

	var strat_row := HBoxContainer.new()
	strat_row.add_theme_constant_override("separation", 6)
	stack.add_child(strat_row)

	sabotage_morale_btn = Button.new()
	sabotage_morale_btn.text = "计略 · 扰乱士气"
	sabotage_morale_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sabotage_morale_btn.custom_minimum_size.y = 34
	sabotage_morale_btn.tooltip_text = "每月一次，由邻城太守施计动摇守军；成功后攻城敌军士气 -20，我军士气 +15、战意 +35！"
	sabotage_morale_btn.pressed.connect(_run_stratagem.bind("军心涣散"))
	strat_row.add_child(sabotage_morale_btn)

	sabotage_supply_btn = Button.new()
	sabotage_supply_btn.text = "计略 · 袭扰粮道"
	sabotage_supply_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sabotage_supply_btn.custom_minimum_size.y = 34
	sabotage_supply_btn.tooltip_text = "每月一次，由邻城太守截断补给；成功后攻城敌方城门耐久直接 -35、敌军士气 -10，我军战意 +20！"
	sabotage_supply_btn.pressed.connect(_run_stratagem.bind("粮道受阻"))
	strat_row.add_child(sabotage_supply_btn)

	var body_parent := launch_row.get_parent()
	body_parent.add_child(card)
	body_parent.move_child(card, launch_row.get_index())

	specialty_row = HBoxContainer.new()
	specialty_row.name = "CitySpecialtyRow"
	specialty_row.add_theme_constant_override("separation", 8)
	var sp_lbl := Label.new()
	sp_lbl.text = "废土专精"
	sp_lbl.add_theme_font_size_override("font_size", 13)
	sp_lbl.add_theme_color_override("font_color", UITheme.JADE)
	specialty_row.add_child(sp_lbl)

	specialty_picker = OptionButton.new()
	specialty_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	specialty_picker.custom_minimum_size.y = 32
	specialty_picker.fit_to_longest_item = false
	for s_name in GameManager.SPECIALTY_NAMES:
		specialty_picker.add_item(s_name)
	specialty_picker.item_selected.connect(func(idx: int):
		GameManager.set_city_specialty(GameManager.selected_city, idx)
		GameAudio.play_ui(&"ui_confirm", -6.0)
		_on_report.call("已将本城专精调整为：%s" % GameManager.SPECIALTY_NAMES[idx], false)
	)
	specialty_row.add_child(specialty_picker)
	body_parent.add_child(specialty_row)
	body_parent.move_child(specialty_row, launch_row.get_index())

func refresh(city_id: int, is_ours: bool) -> void:
	if specialty_row != null:
		specialty_row.visible = is_ours
		if is_ours:
			specialty_picker.select(GameManager.city_specialty_for(city_id))
	if card == null:
		return
	source_city = -1
	if is_ours:
		card.hide()
		return
	var bridge := GameManager.bridge
	var best_source := -1
	var best_arms := -1
	for neighbor: int in bridge.get_city_neighbors(city_id):
		if GameManager.owns_city(neighbor) and CityManager.can_issue_order(neighbor, GameManager.actor_for_city(neighbor)):
			var garrison := CampaignOperations.garrison(bridge, neighbor)
			if garrison > best_arms:
				best_arms = garrison
				best_source = neighbor
	var enemy_garrison := CampaignOperations.garrison(bridge, city_id)
	var defenders: Array = bridge.get_city_commanders(city_id)
	var lead_name := str(bridge.get_person_info(int(defenders[0])).get("name", "无守将")) if not defenders.is_empty() else "无守将"
	var sab_tag := str(GameManager.sabotaged_cities.get(str(city_id), ""))
	var sab_note := "  ·  【%s】" % sab_tag if not sab_tag.is_empty() else ""
	if best_source < 0:
		info_label.text = "守军约 %d 人（主将：%s）%s\n未与己方城池直接接壤，暂无法直接出征。" % [enemy_garrison, lead_name, sab_note]
		strike_btn.visible = false
		sabotage_morale_btn.visible = false
		sabotage_supply_btn.visible = false
		card.show()
		return
	source_city = best_source
	var source_name := str(bridge.get_city_info(best_source).get("name", ""))
	var route_name := StrategicMarchSystem.route_name(bridge.get_route(best_source, city_id, -1))
	info_label.text = "守军约 %d 人（主将：%s）%s\n可由 %s（现役 %d 人 · %s）直击出征" % [enemy_garrison, lead_name, sab_note, source_name, best_arms, route_name]
	strike_btn.visible = true
	strike_btn.text = "从%s快速出征  →" % source_name
	var strat_used := GameManager.stratagem_used_month == GameManager._campaign_month()
	sabotage_morale_btn.visible = true
	sabotage_supply_btn.visible = true
	sabotage_morale_btn.disabled = strat_used or not sab_tag.is_empty()
	sabotage_supply_btn.disabled = strat_used or not sab_tag.is_empty()
	card.show()

func _trigger_strike() -> void:
	if source_city >= 0:
		_on_strike.call(source_city)

func _run_stratagem(tag: String) -> void:
	if source_city < 0:
		return
	var target_id := GameManager.selected_city
	var bridge := GameManager.bridge
	var actor_id := GameManager.actor_for_city(source_city)
	var actor: Dictionary = bridge.get_person_info(actor_id) if actor_id >= 0 else {}
	var strat := int(actor.get("strategy", 60))
	var chance := clampi(45 + strat / 2, 55, 95)
	var roll := absi(target_id * 37 + int(bridge.get_month()) * 19 + strat) % 100
	GameManager.stratagem_used_month = GameManager._campaign_month()
	if roll < chance:
		GameManager.apply_sabotage(target_id, tag)
		GameAudio.play_sfx(&"war_horn", -5.0)
		var effect_desc := "下次攻城敌军士气 -20，我军士气 +15、战意 +35" if tag == "军心涣散" else "下次攻城城门耐久直接 -35、敌军士气 -10，我军战意 +20"
		_on_report.call("计略成功！%s陷入【%s】（%s）。" % [bridge.get_city_info(target_id).name, tag, effect_desc], false)
	else:
		_on_report.call("计略被敌方识破（%s智谋 %d，成功率 %d%%），下月可再试。" % [actor.get("name", "太守"), strat, chance], true)
	_on_refresh.call()
