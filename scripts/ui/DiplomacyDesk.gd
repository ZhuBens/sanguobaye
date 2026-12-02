extends DetailWindow
class_name DiplomacyDesk

signal updated(message: String)

var faction_list: ItemList
var detail_stack: VBoxContainer
var status_banner: Label
var rivals: Array[Dictionary] = []
var selected_idx := 0

func _ready() -> void:
	build_page("外交司 · 合纵连横、停战同盟与劝降弱敌")

	status_banner = Label.new()
	status_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_banner.add_theme_font_size_override("font_size", 14)
	status_banner.add_theme_color_override("font_color", UITheme.BRASS)
	status_banner.visible = false
	content.add_child(status_banner)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	content.add_child(columns)

	faction_list = section_list()
	faction_list.custom_minimum_size.x = 240
	columns.add_child(faction_list)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)

	detail_stack = VBoxContainer.new()
	detail_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_stack.add_theme_constant_override("separation", 10)
	scroll.add_child(detail_stack)

	faction_list.item_selected.connect(func(idx: int):
		GameAudio.play_ui(&"ui_click", -7.0)
		selected_idx = idx
		_render_detail()
	)
	_reload_factions()
	UITheme.polish_buttons(self)

func _set_banner(msg: String, is_err := false) -> void:
	status_banner.text = msg
	status_banner.visible = not msg.is_empty()
	status_banner.add_theme_color_override("font_color", UITheme.RUST if is_err else UITheme.JADE)
	if not msg.is_empty():
		updated.emit(msg)

func _reload_factions() -> void:
	rivals.clear()
	faction_list.clear()
	for entry in GameManager.faction_standings():
		var fid := int(entry.id)
		if fid == GameManager.player_faction or int(entry.cities) <= 0:
			continue
		rivals.append(entry)
		var label := "%s（%d 城）· %s" % [
			GameManager.ruler_name(fid), int(entry.cities), CampaignDiplomacy.status_label(GameManager, fid)
		]
		faction_list.add_item(label)
		var idx := faction_list.item_count - 1
		faction_list.set_item_custom_fg_color(idx, CampaignDiplomacy.status_color(GameManager, fid))
	if rivals.is_empty():
		selected_idx = -1
	else:
		selected_idx = clampi(selected_idx, 0, rivals.size() - 1)
		faction_list.select(selected_idx)
	_render_detail()

func _clear_detail() -> void:
	for child in detail_stack.get_children():
		detail_stack.remove_child(child)
		child.queue_free()

func _render_detail() -> void:
	_clear_detail()
	if selected_idx < 0 or selected_idx >= rivals.size():
		var empty := Label.new()
		empty.text = "天下已无其他割据势力。"
		empty.add_theme_color_override("font_color", UITheme.MUTED)
		detail_stack.add_child(empty)
		return

	var bridge := GameManager.bridge
	var entry := rivals[selected_idx]
	var fid := int(entry.id)
	var ruler_name := GameManager.ruler_name(fid)
	var cities_cnt := int(entry.cities)
	var sample_city := int(entry.city)
	var rel := CampaignDiplomacy.get_relation(GameManager, fid)
	var treaty := CampaignDiplomacy.get_treaty(GameManager, fid)
	var is_allied := CampaignDiplomacy.is_allied(GameManager, fid)

	var my_city := -1
	if GameManager.owns_city(GameManager.selected_city):
		my_city = GameManager.selected_city
	elif not GameManager.owned_cities().is_empty():
		my_city = GameManager.owned_cities()[0]
	var my_actor := GameManager.actor_for_city(my_city) if my_city >= 0 else -1
	var my_city_info: Dictionary = bridge.get_city_info(my_city) if my_city >= 0 else {}
	var my_actor_info: Dictionary = bridge.get_person_info(my_actor) if my_actor >= 0 else {}
	var my_gold := int(my_city_info.get("money", 0))
	var my_thew := int(my_actor_info.get("thew", 0))

	# Header Card
	var head_card := PanelContainer.new()
	head_card.add_theme_stylebox_override("panel", UITheme.card_surface(CampaignDiplomacy.status_color(GameManager, fid), UITheme.INK, 14, 3))
	detail_stack.add_child(head_card)
	var h_stack := VBoxContainer.new()
	h_stack.add_theme_constant_override("separation", 6)
	head_card.add_child(h_stack)

	var title := Label.new()
	title.text = "%s势力  ·  %d 座城池" % [ruler_name, cities_cnt]
	title.theme_type_variation = &"DisplayLabel"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UITheme.BRASS)
	h_stack.add_child(title)

	var status_lbl := Label.new()
	status_lbl.text = "当前邦交：%s    |    好感度：%d / 100" % [CampaignDiplomacy.status_label(GameManager, fid), rel]
	status_lbl.add_theme_font_size_override("font_size", 14)
	status_lbl.add_theme_color_override("font_color", CampaignDiplomacy.status_color(GameManager, fid))
	h_stack.add_child(status_lbl)

	var envoy_lbl := Label.new()
	envoy_lbl.text = "派遣出发城：%s（府库 %d 金） · 使者：%s（智力 %d · 体力 %d）" % [
		my_city_info.get("name", "无"), my_gold, my_actor_info.get("name", "无"),
		int(my_actor_info.get("iq", 0)), my_thew
	]
	envoy_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	envoy_lbl.add_theme_font_size_override("font_size", 13)
	envoy_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	h_stack.add_child(envoy_lbl)

	var can_act := my_city >= 0 and my_actor >= 0 and my_thew >= 4

	# Action buttons
	var act_card := PanelContainer.new()
	act_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.INK, 12, 3))
	detail_stack.add_child(act_card)
	var a_stack := VBoxContainer.new()
	a_stack.add_theme_constant_override("separation", 8)
	act_card.add_child(a_stack)
	UITheme.make_section_heading(a_stack, "外交指令（每次消耗太守 4 点体力）", UITheme.BRASS, 15)

	var btn_gift := Button.new()
	btn_gift.text = "赠礼修好（消耗 %d 金 · 好感度 +22）" % CampaignDiplomacy.GIFT_COST
	btn_gift.custom_minimum_size.y = 38
	btn_gift.disabled = not can_act or my_gold < CampaignDiplomacy.GIFT_COST
	btn_gift.pressed.connect(func():
		var r := CampaignDiplomacy.send_gift(GameManager, my_city, my_actor, fid)
		GameAudio.play_sfx(&"coin_clink" if r.ok else &"ui_cancel", -4.0)
		_set_banner(r.msg, not r.ok)
		_reload_factions()
	)
	a_stack.add_child(btn_gift)

	var btn_truce := Button.new()
	btn_truce.text = "缔结停战协定（消耗 %d 金 · 6 个月互不侵犯，需好感 ≥ 0）" % CampaignDiplomacy.TRUCE_COST
	btn_truce.custom_minimum_size.y = 38
	btn_truce.disabled = not can_act or my_gold < CampaignDiplomacy.TRUCE_COST or rel < 0 or not treaty.is_empty()
	btn_truce.pressed.connect(func():
		var r := CampaignDiplomacy.sign_truce(GameManager, my_city, my_actor, fid)
		GameAudio.play_ui(&"ui_confirm" if r.ok else &"ui_cancel", -4.0)
		_set_banner(r.msg, not r.ok)
		_reload_factions()
	)
	a_stack.add_child(btn_truce)

	var btn_ally := Button.new()
	btn_ally.text = "缔结军事同盟（消耗 %d 金 · 12 个月，需好感 ≥ 35）" % CampaignDiplomacy.ALLIANCE_COST
	btn_ally.theme_type_variation = &"PrimaryButton"
	btn_ally.custom_minimum_size.y = 38
	btn_ally.disabled = not can_act or my_gold < CampaignDiplomacy.ALLIANCE_COST or rel < 35 or is_allied
	btn_ally.pressed.connect(func():
		var r := CampaignDiplomacy.sign_alliance(GameManager, my_city, my_actor, fid)
		GameAudio.play_sfx(&"war_horn" if r.ok else &"ui_cancel", -4.0)
		_set_banner(r.msg, not r.ok)
		_reload_factions()
	)
	a_stack.add_child(btn_ally)

	# Joint strike picker if allied
	if is_allied:
		var enemy_cities: Array[Dictionary] = []
		for cid in range(bridge.get_city_count()):
			var ci: Dictionary = bridge.get_city_info(cid)
			var owner := int(ci.get("belong", 0))
			if owner > 0 and owner != GameManager.player_faction and owner != fid:
				enemy_cities.append({"id": cid, "name": str(ci.name), "owner": owner})
		if not enemy_cities.is_empty():
			var js_row := HBoxContainer.new()
			js_row.add_theme_constant_override("separation", 8)
			a_stack.add_child(js_row)
			var picker := OptionButton.new()
			picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for ec in enemy_cities:
				picker.add_item("%s（%s）" % [ec.name, GameManager.ruler_name(ec.owner)], ec.id)
			js_row.add_child(picker)
			var btn_js := Button.new()
			btn_js.text = "联合夹击（%d 金）" % CampaignDiplomacy.JOINT_STRIKE_COST
			btn_js.theme_type_variation = &"PrimaryButton"
			btn_js.custom_minimum_size = Vector2(150, 38)
			btn_js.disabled = not can_act or my_gold < CampaignDiplomacy.JOINT_STRIKE_COST
			btn_js.pressed.connect(func():
				var target_cid := picker.get_selected_id()
				var r := CampaignDiplomacy.request_joint_strike(GameManager, my_city, my_actor, fid, target_cid)
				GameAudio.play_sfx(&"war_horn" if r.ok else &"ui_cancel", -4.0)
				_set_banner(r.msg, not r.ok)
				_reload_factions()
			)
			js_row.add_child(btn_js)

	var btn_induce := Button.new()
	btn_induce.text = "劝降归顺（消耗 60 金 · 仅限 ≤2 城弱小势力，成功直接和平兼并）"
	btn_induce.custom_minimum_size.y = 38
	btn_induce.disabled = not can_act or my_gold < 60 or cities_cnt > 2
	btn_induce.pressed.connect(func():
		var r := CampaignDiplomacy.induce_faction(GameManager, my_city, my_actor, fid, sample_city)
		GameAudio.play_sfx(&"victory" if r.ok else &"ui_cancel", -3.0)
		_set_banner(r.msg, not r.ok)
		_reload_factions()
	)
	a_stack.add_child(btn_induce)

	UITheme.polish_buttons(detail_stack)
