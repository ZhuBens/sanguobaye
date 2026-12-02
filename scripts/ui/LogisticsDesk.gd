extends DetailWindow
class_name LogisticsDesk

signal updated(message: String)
signal launch_showdown(source_city: int, target_city: int)

var body_stack: VBoxContainer

func _ready() -> void:
	build_page("军务总署 · 后勤战区托管与终局会盟决战")
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	body_stack = VBoxContainer.new()
	body_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_stack.add_theme_constant_override("separation", 14)
	scroll.add_child(body_stack)

	_render()
	UITheme.polish_buttons(self)

func _clear() -> void:
	for c in body_stack.get_children():
		body_stack.remove_child(c)
		c.queue_free()

func _render() -> void:
	_clear()
	var bridge := GameManager.bridge
	var owned := GameManager.owned_cities()
	var rears := EndgameLogistics.rear_cities(GameManager)
	var fronts := EndgameLogistics.frontline_cities(GameManager)
	var enabled := EndgameLogistics.is_enabled(GameManager)
	var preferred_front := int(EndgameLogistics.ensure_state(GameManager).get("frontline_city", -1))

	# Section 1: Rear Logistics District
	var logi_card := PanelContainer.new()
	logi_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.JADE if enabled else UITheme.GOLD_RIM, UITheme.INK, 14, 3))
	body_stack.add_child(logi_card)
	var l_stack := VBoxContainer.new()
	l_stack.add_theme_constant_override("separation", 10)
	logi_card.add_child(l_stack)
	UITheme.make_section_heading(l_stack, "后勤战区自动委任（中后期减负）", UITheme.JADE if enabled else UITheme.BRASS, 16)

	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", UITheme.PAPER)
	desc.text = "当前领地：%d 座（后方城池 %d 座 · 前线重镇 %d 座）\n开启托管后，每月月结自动对所有未设方针的后方城池执行均衡内政，并将超出 320 存粮的余粮自动调拨至指定前线重镇（每城每月最多运送 180 粮）。" % [
		owned.size(), rears.size(), fronts.size()
	]
	l_stack.add_child(desc)

	var front_row := HBoxContainer.new()
	front_row.add_theme_constant_override("separation", 8)
	l_stack.add_child(front_row)
	var f_lbl := Label.new()
	f_lbl.text = "优先受粮前线："
	f_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	front_row.add_child(f_lbl)
	var picker := OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.add_item("自动选择存粮最少的前线城", -1)
	var sel_idx := 0
	for cid in fronts:
		var ci: Dictionary = bridge.get_city_info(cid)
		picker.add_item("%s（存粮 %d）" % [ci.name, int(ci.food)], cid)
		if cid == preferred_front:
			sel_idx = picker.item_count - 1
	picker.select(sel_idx)
	picker.item_selected.connect(func(idx: int):
		var chosen := picker.get_item_id(idx)
		EndgameLogistics.set_enabled(GameManager, EndgameLogistics.is_enabled(GameManager), chosen)
		GameAudio.play_ui(&"ui_click", -6.0)
	)
	front_row.add_child(picker)

	var logi_state := EndgameLogistics.ensure_state(GameManager)
	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 16)
	l_stack.add_child(opt_row)
	var cb_troops := CheckBox.new()
	cb_troops.text = "自动调拨富余预备兵（留存 250）"
	cb_troops.button_pressed = bool(logi_state.get("ship_troops", false))
	var cb_gold := CheckBox.new()
	cb_gold.text = "自动调拨富余资金（留存 300）"
	cb_gold.button_pressed = bool(logi_state.get("ship_gold", false))
	var save_opts := func(_on: bool):
		EndgameLogistics.set_cargo_options(GameManager, cb_troops.button_pressed, cb_gold.button_pressed)
		GameAudio.play_ui(&"ui_click", -6.0)
	cb_troops.toggled.connect(save_opts)
	cb_gold.toggled.connect(save_opts)
	opt_row.add_child(cb_troops)
	opt_row.add_child(cb_gold)

	var toggle_btn := Button.new()
	toggle_btn.text = "关闭后勤战区托管" if enabled else "开启后勤战区自动委任"
	toggle_btn.theme_type_variation = &"" if enabled else &"PrimaryButton"
	toggle_btn.custom_minimum_size.y = 40
	toggle_btn.disabled = rears.is_empty()
	toggle_btn.pressed.connect(func():
		var next_state := not EndgameLogistics.is_enabled(GameManager)
		var chosen := picker.get_selected_id()
		EndgameLogistics.set_enabled(GameManager, next_state, chosen)
		GameAudio.play_ui(&"ui_confirm", -4.0)
		updated.emit("已开启后勤战区自动委任（托管 %d 座后方城池）。" % rears.size() if next_state else "已关闭后勤战区托管。")
		_render()
	)
	l_stack.add_child(toggle_btn)

	# Section 2: Final Coalition Showdown
	var sd_card := PanelContainer.new()
	var can_sd := EndgameLogistics.can_trigger_showdown(GameManager)
	sd_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.RUST if can_sd else UITheme.BORDER, UITheme.INK, 14, 3))
	body_stack.add_child(sd_card)
	var s_stack := VBoxContainer.new()
	s_stack.add_theme_constant_override("separation", 10)
	sd_card.add_child(s_stack)
	UITheme.make_section_heading(s_stack, "终局决战 · 会盟荡平群雄", UITheme.RUST if can_sd else UITheme.MUTED, 16)

	var sd_desc := Label.new()
	sd_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sd_desc.add_theme_font_size_override("font_size", 14)
	sd_desc.add_theme_color_override("font_color", UITheme.PAPER if can_sd else UITheme.MUTED)
	if not GameManager.finale.result.is_empty():
		sd_desc.text = "当前战役已达成终局胜利（%s），可继续自由征战。" % CampaignFinale.ROUTE_NAMES.get(GameManager.finale.result.route, "胜利")
		s_stack.add_child(sd_desc)
	elif not can_sd:
		sd_desc.text = "解锁条件：进入终局阶段（第 5 章）或触发最高级「反霸联军」，且拥有可出征的接壤敌城。\n达成后可直击联军主城发起会盟决战，一战定鼎天下！"
		s_stack.add_child(sd_desc)
	else:
		var pair := EndgameLogistics.pick_showdown_pair(GameManager)
		sd_desc.text = "反霸联军主力云集于【%s】（%s势力 · 守军约 %d 人）。\n可立即由我方【%s】挥师直击联军主城：若此战一举攻克，将直接达成「会盟决战 · 荡平群雄」终局胜利！" % [
			pair.target_name, GameManager.ruler_name(int(pair.owner)), int(pair.enemy_arms), pair.source_name
		]
		s_stack.add_child(sd_desc)
		var sd_btn := Button.new()
		sd_btn.text = "★ 发起终局会盟决战（%s → %s）" % [pair.source_name, pair.target_name]
		sd_btn.theme_type_variation = &"PrimaryButton"
		sd_btn.custom_minimum_size.y = 44
		sd_btn.pressed.connect(func():
			GameManager.showdown_target_city = int(pair.target)
			GameAudio.play_sfx(&"war_horn", -2.0)
			var src := int(pair.source)
			var dst := int(pair.target)
			queue_free()
			launch_showdown.emit(src, dst)
		)
		s_stack.add_child(sd_btn)

	UITheme.polish_buttons(body_stack)
