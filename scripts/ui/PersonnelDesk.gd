extends DetailWindow
class_name PersonnelDesk

signal updated(message: String)

var initial_tab := 0
var tabs: ItemList
var body_stack: VBoxContainer
var status_banner: Label
var current_tab := 0

func _ready() -> void:
	build_page("人事司 · 在野寻访、俘虏处置与敌将策反")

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

	tabs = section_list()
	columns.add_child(tabs)
	tabs.add_item("在野寻访")
	tabs.add_item("俘虏处置 (%d)" % GameManager.captives.size())
	tabs.add_item("敌将策反")

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)

	body_stack = VBoxContainer.new()
	body_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_stack.add_theme_constant_override("separation", 10)
	scroll.add_child(body_stack)

	tabs.item_selected.connect(func(idx: int):
		GameAudio.play_ui(&"ui_click", -7.0)
		_render_tab(idx)
	)
	current_tab = clampi(initial_tab, 0, 2)
	tabs.select(current_tab)
	_render_tab(current_tab)
	UITheme.polish_buttons(self)

func _set_banner(msg: String, is_err := false) -> void:
	status_banner.text = msg
	status_banner.visible = not msg.is_empty()
	status_banner.add_theme_color_override("font_color", UITheme.RUST if is_err else UITheme.JADE)
	if not msg.is_empty():
		updated.emit(msg)

func _clear_body() -> void:
	for child in body_stack.get_children():
		body_stack.remove_child(child)
		child.queue_free()

func _refresh_tab_labels() -> void:
	tabs.set_item_text(1, "俘虏处置 (%d)" % GameManager.captives.size())

func _render_tab(idx: int) -> void:
	current_tab = idx
	_refresh_tab_labels()
	_clear_body()
	match idx:
		0: _build_search_tab()
		1: _build_captives_tab()
		2: _build_espionage_tab()
	UITheme.polish_buttons(body_stack)

func _build_search_tab() -> void:
	var bridge := GameManager.bridge
	var city_id := GameManager.selected_city
	var owns := GameManager.owns_city(city_id)
	var city: Dictionary = bridge.get_city_info(city_id) if owns else {}
	var actor_id := GameManager.actor_for_city(city_id) if owns else -1
	var actor: Dictionary = bridge.get_person_info(actor_id) if actor_id >= 0 else {}

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.JADE, UITheme.INK, 14, 3))
	body_stack.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	card.add_child(stack)
	UITheme.make_section_heading(stack, "在野人才寻访与物资搜寻", UITheme.JADE, 16)

	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", UITheme.PAPER)
	if not owns or actor_id < 0:
		desc.text = "请先在大地图选中一座己方城池（且有驻城武将）再执行寻访。"
		stack.add_child(desc)
		return
	desc.text = "当前城池：%s（府库 %d 金）\n执行武将：%s（智力 %d · 体力 %d）\n寻访消耗 4 点体力，有概率发掘隐藏军资（+20~79 金）或招揽在野贤才直接入城效力！" % [
		city.name, int(city.money), actor.name, int(actor.iq), int(actor.thew)
	]
	stack.add_child(desc)

	var btn := Button.new()
	btn.text = "执行在野寻访（消耗 4 体力）"
	btn.custom_minimum_size.y = 42
	btn.theme_type_variation = &"PrimaryButton"
	btn.disabled = int(actor.thew) < 4
	btn.pressed.connect(func(): _do_search(city_id, actor_id))
	stack.add_child(btn)

func _do_search(city_id: int, actor_id: int) -> void:
	var bridge := GameManager.bridge
	var found_talent := [-1]
	var found_gold := [0]
	var listener := func(tag: String, a: int, b: int):
		if tag == "order.search_talent" and a == city_id:
			found_talent[0] = b
		elif tag == "order.search" and a == city_id:
			found_gold[0] = b
	EventBus.c_event_received.connect(listener)
	var code := CityManager.exec(CityManager.OrderCode.SEARCH, city_id, actor_id, 0)
	EventBus.c_event_received.disconnect(listener)

	if found_talent[0] >= 0:
		var p: Dictionary = bridge.get_person_info(found_talent[0])
		GameAudio.play_ui(&"ui_confirm", -3.0)
		_set_banner("★ 寻访大喜！招揽在野武将【%s】（武力 %d / 智力 %d）加入本城驻军！" % [
			p.name, int(p.force), int(p.iq)
		])
	elif code == 0 and found_gold[0] > 0:
		GameAudio.play_sfx(&"coin_clink", -4.0)
		_set_banner("寻访完成：在民间搜得军资 +%d 金，已充入府库。" % found_gold[0])
	elif code == 2:
		_set_banner("武将体力不足 4 点，请月结后再试。", true)
	else:
		_set_banner("本次寻访暂未发现人才或军资，可换高智力武将再试。", true)
	_render_tab(0)

func _build_captives_tab() -> void:
	var bridge := GameManager.bridge
	if GameManager.captives.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.BORDER, UITheme.INK, 14, 3))
		body_stack.add_child(empty_card)
		var lbl := Label.new()
		lbl.text = "当前暂无在押俘虏。\n攻克敌方城池并击溃敌方守将后，有概率将敌将俘虏关押于城中，届时可在此劝降、释放换民忠或索取赎金。"
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_color_override("font_color", UITheme.MUTED)
		lbl.add_theme_font_size_override("font_size", 14)
		empty_card.add_child(lbl)
		return

	for cap: Dictionary in GameManager.captives.duplicate():
		var pid := int(cap.id)
		var cid := int(cap.city)
		if not GameManager.owns_city(cid):
			var owned := GameManager.owned_cities()
			cid = owned[0] if not owned.is_empty() else -1
		var cname := str(bridge.get_city_info(cid).get("name", "己方城池")) if cid >= 0 else "—"
		var actor_id := GameManager.actor_for_city(cid) if cid >= 0 else -1
		var actor_thew := int(bridge.get_person_info(actor_id).get("thew", 0)) if actor_id >= 0 else 0

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.BRASS, UITheme.INK, 12, 3))
		body_stack.add_child(card)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 8)
		card.add_child(stack)

		var header := Label.new()
		header.text = "%s  ·  武力 %d / 智力 %d  ·  关押于 %s" % [cap.name, int(cap.force), int(cap.iq), cname]
		header.add_theme_font_size_override("font_size", 16)
		header.add_theme_color_override("font_color", UITheme.BRASS)
		stack.add_child(header)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		stack.add_child(row)

		var btn_surrender := Button.new()
		btn_surrender.text = "劝降入伙（4 体力）"
		btn_surrender.theme_type_variation = &"PrimaryButton"
		btn_surrender.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_surrender.custom_minimum_size.y = 36
		btn_surrender.disabled = cid < 0 or actor_id < 0 or actor_thew < 4
		btn_surrender.pressed.connect(func():
			var res := GameManager.surrender_captive(cid, actor_id, pid)
			if res == 0:
				GameAudio.play_ui(&"ui_confirm", -3.0)
				_set_banner("★ 劝降成功！%s已归顺我方，入驻%s待命（可立即整军或赏赐神兵）！" % [cap.name, cname])
			elif res == 2:
				_set_banner("太守体力不足 4 点，无法劝降。", true)
			else:
				_set_banner("%s态度强硬，本次劝降未能成功，可下月再试或索取赎金。" % cap.name, true)
			_render_tab(1)
		)
		row.add_child(btn_surrender)

		var btn_release := Button.new()
		btn_release.text = "义释（民忠 +6）"
		btn_release.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_release.custom_minimum_size.y = 36
		btn_release.disabled = cid < 0
		btn_release.pressed.connect(func():
			if GameManager.release_captive(cid, pid):
				GameAudio.play_ui(&"ui_confirm", -5.0)
				_set_banner("已义释%s，仁德远播，%s民忠 +6！" % [cap.name, cname])
				_render_tab(1)
		)
		row.add_child(btn_release)

		var ransom_est := 60 + (int(cap.force) + int(cap.iq)) / 2
		var btn_ransom := Button.new()
		btn_ransom.text = "索赎金（+%d 金）" % ransom_est
		btn_ransom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_ransom.custom_minimum_size.y = 36
		btn_ransom.disabled = cid < 0
		btn_ransom.pressed.connect(func():
			var gained := GameManager.ransom_captive(cid, pid)
			if gained >= 0:
				GameAudio.play_sfx(&"coin_clink", -4.0)
				_set_banner("已向敌方索取%s赎金，%s府库 +%d 金%s！" % [
					cap.name, cname, gained, "（府库已达上限）" if gained == 0 else ""
				])
				_render_tab(1)
		)
		row.add_child(btn_ransom)

func _build_espionage_tab() -> void:
	var bridge := GameManager.bridge
	var city_id := GameManager.selected_city
	if not GameManager.owns_city(city_id):
		var lbl := Label.new()
		lbl.text = "请先在大地图选中一座己方前线城池，再对邻城敌将执行离间或招揽。"
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_color_override("font_color", UITheme.MUTED)
		body_stack.add_child(lbl)
		return

	var actor_id := GameManager.actor_for_city(city_id)
	var actor: Dictionary = bridge.get_person_info(actor_id) if actor_id >= 0 else {}
	var city: Dictionary = bridge.get_city_info(city_id)
	var can_pay := int(city.money) >= 30 and actor_id >= 0 and int(actor.thew) >= 4

	var info_lbl := Label.new()
	info_lbl.text = "出发城：%s（府库 %d 金） · 执行太守：%s（智力 %d · 体力 %d）\n每次离间或招揽消耗 30 金 + 4 体力；先离间降低敌将忠诚，再招揽成功率更高。" % [
		city.name, int(city.money), actor.get("name", "无"), int(actor.get("iq", 0)), int(actor.get("thew", 0))
	]
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_lbl.add_theme_font_size_override("font_size", 13)
	info_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	body_stack.add_child(info_lbl)

	var found_any := false
	for nb: int in bridge.get_city_neighbors(city_id):
		if GameManager.owns_city(nb):
			continue
		var nb_city: Dictionary = bridge.get_city_info(nb)
		var nb_owner := int(nb_city.belong)
		if nb_owner <= 0:
			continue
		for ep_id: int in bridge.get_city_commanders(nb):
			if ep_id + 1 == nb_owner:
				continue # Cannot alienate/canvass rival ruler
			found_any = true
			var ep: Dictionary = bridge.get_person_info(ep_id)
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.RUST, UITheme.INK, 10, 3))
			body_stack.add_child(card)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			card.add_child(row)

			var lbl := Label.new()
			lbl.text = "%s（%s · %s）\n武力 %d · 智力 %d · 兵力 %d" % [
				ep.name, GameManager.ruler_name(nb_owner), nb_city.name, int(ep.force), int(ep.iq), int(ep.arms)
			]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.add_theme_font_size_override("font_size", 14)
			lbl.add_theme_color_override("font_color", UITheme.PAPER)
			row.add_child(lbl)

			var btn_al := Button.new()
			btn_al.text = "离间"
			btn_al.custom_minimum_size = Vector2(78, 36)
			btn_al.disabled = not can_pay
			btn_al.pressed.connect(func():
				var res := CityManager.exec(CityManager.OrderCode.ALIENATE, city_id, actor_id, ep_id)
				if res == 0:
					GameAudio.play_sfx(&"war_horn", -5.0)
					_set_banner("离间成功！%s对旧主心生嫌隙，忠诚度已下降。" % ep.name)
				else:
					_set_banner("对%s的离间未能奏效。" % ep.name, true)
				_render_tab(2)
			)
			row.add_child(btn_al)

			var btn_cv := Button.new()
			btn_cv.text = "招揽"
			btn_cv.custom_minimum_size = Vector2(78, 36)
			btn_cv.theme_type_variation = &"PrimaryButton"
			btn_cv.disabled = not can_pay
			btn_cv.pressed.connect(func():
				var res := CityManager.exec(CityManager.OrderCode.CANVASS, city_id, actor_id, ep_id)
				if res == 0:
					GameAudio.play_ui(&"ui_confirm", -3.0)
					_set_banner("★ 策反成功！%s已弃暗投明，入驻%s效力！" % [ep.name, city.name])
				else:
					_set_banner("招揽%s遭到拒绝，可先多次离间降低其忠诚度。" % ep.name, true)
				_render_tab(2)
			)
			row.add_child(btn_cv)

	if not found_any:
		var empty := Label.new()
		empty.text = "当前城池周边暂无可策反的敌方非君主武将。请选中一座与敌对势力接壤的前线城池。"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_color_override("font_color", UITheme.MUTED)
		body_stack.add_child(empty)
