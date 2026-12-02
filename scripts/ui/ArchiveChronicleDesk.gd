extends DetailWindow
class_name ArchiveChronicleDesk

signal updated(message: String)
signal campaign_loaded(target_scene: String)

var initial_tab := 0
var tabs: ItemList
var body_stack: VBoxContainer
var status_banner: Label
var current_tab := 0

func _ready() -> void:
	build_page("档案司 · 多槽位存档、战役编年史与霸业勋章")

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
	tabs.add_item("多槽位存档")
	tabs.add_item("战役编年史")
	tabs.add_item("霸业勋章")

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

func _clear() -> void:
	for c in body_stack.get_children():
		body_stack.remove_child(c)
		c.queue_free()

func _render_tab(idx: int) -> void:
	current_tab = idx
	_clear()
	match idx:
		0: _build_slots_tab()
		1: _build_chronicle_tab()
		2: _build_achievements_tab()
	UITheme.polish_buttons(body_stack)

func _build_slots_tab() -> void:
	var slots := SaveManager.list_campaign_slots()
	var name_input := LineEdit.new()
	name_input.placeholder_text = "输入自定义存档名称（留空默认以君主+年月命名）"
	name_input.custom_minimum_size.y = 36
	body_stack.add_child(name_input)

	for s: Dictionary in slots:
		var idx := int(s.slot)
		var is_auto := bool(s.is_auto)
		var exists := bool(s.exists)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.card_surface(
			UITheme.JADE if is_auto else (UITheme.BRASS if exists else UITheme.BORDER), UITheme.INK, 12, 3))
		body_stack.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_theme_font_size_override("font_size", 14)
		if exists:
			var city_str := " · %d 城" % int(s.cities) if int(s.cities) > 0 else ""
			info.text = "[%s] %s\n%s势力 · %d 年 %02d 月%s   (%s)" % [
				"自动" if is_auto else "槽位 %d" % idx, s.label, s.faction, int(s.year), int(s.month), city_str, s.saved_at
			]
			info.add_theme_color_override("font_color", UITheme.PAPER)
		else:
			info.text = "[%s] 空存档槽位" % ("自动" if is_auto else "槽位 %d" % idx)
			info.add_theme_color_override("font_color", UITheme.MUTED)
		row.add_child(info)

		if not is_auto:
			var btn_save := Button.new()
			btn_save.text = "覆盖保存" if exists else "保存至此"
			btn_save.theme_type_variation = &"PrimaryButton"
			btn_save.custom_minimum_size = Vector2(92, 36)
			btn_save.pressed.connect(func():
				var custom := name_input.text.strip_edges()
				if custom.is_empty():
					custom = "%s %d年%02d月" % [GameManager.faction_name(), GameManager.bridge.get_year(), GameManager.bridge.get_month()]
				if GameManager.save_campaign_to_slot(idx, custom):
					GameAudio.play_ui(&"ui_confirm", -4.0)
					_set_banner("已保存至槽位 %d：【%s】。" % [idx, custom])
				else:
					_set_banner("写入槽位 %d 失败。" % idx, true)
				_render_tab(0)
			)
			row.add_child(btn_save)

		var btn_load := Button.new()
		btn_load.text = "读取"
		btn_load.custom_minimum_size = Vector2(72, 36)
		btn_load.disabled = not exists
		btn_load.pressed.connect(func():
			var scene: String = GameManager.resume_campaign_from_slot(idx)
			if not scene.is_empty():
				GameAudio.play_ui(&"ui_confirm", -3.0)
				_set_banner("已读取存档：%s。" % s.label)
				campaign_loaded.emit(scene)
				queue_free()
			else:
				_set_banner("读取槽位 %d 失败或存档已损坏。" % idx, true)
		)
		row.add_child(btn_load)

		if not is_auto and exists:
			var btn_del := Button.new()
			btn_del.text = "删除"
			btn_del.custom_minimum_size = Vector2(64, 36)
			btn_del.pressed.connect(func():
				SaveManager.delete_campaign_slot(idx)
				GameAudio.play_ui(&"ui_cancel", -5.0)
				_set_banner("已清空手动存档槽位 %d。" % idx)
				_render_tab(0)
			)
			row.add_child(btn_del)

func _build_chronicle_tab() -> void:
	# Trend summary card
	var trend_card := PanelContainer.new()
	trend_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.JADE, UITheme.INK, 12, 3))
	body_stack.add_child(trend_card)
	var t_stack := VBoxContainer.new()
	t_stack.add_theme_constant_override("separation", 6)
	trend_card.add_child(t_stack)
	UITheme.make_section_heading(t_stack, "势力兴衰走势（近 8 期月结快照）", UITheme.JADE, 15)

	var stats: Array = GameManager.history_stats
	if stats.is_empty():
		var empty := Label.new()
		empty.text = "尚无月结统计记录，结算本月后将自动生成领地与兵力走势。"
		empty.add_theme_color_override("font_color", UITheme.MUTED)
		t_stack.add_child(empty)
	else:
		var recent := stats.slice(maxi(0, stats.size() - 8))
		var max_cities := 1
		for st: Dictionary in recent:
			max_cities = maxi(max_cities, int(st.get("cities", 1)))
		for st: Dictionary in recent:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			t_stack.add_child(row)
			var dt := Label.new()
			dt.text = "%d年%02d月" % [int(st.year), int(st.month)]
			dt.custom_minimum_size.x = 84
			dt.add_theme_color_override("font_color", UITheme.MUTED)
			row.add_child(dt)
			var bar := ProgressBar.new()
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.custom_minimum_size.y = 18
			bar.max_value = max_cities
			bar.value = int(st.cities)
			bar.show_percentage = false
			row.add_child(bar)
			var val := Label.new()
			val.text = "%d 城 · %d 兵" % [int(st.cities), int(st.troops)]
			val.custom_minimum_size.x = 120
			val.add_theme_color_override("font_color", UITheme.BRASS)
			row.add_child(val)

	# Chronicle log
	var log_card := PanelContainer.new()
	log_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.INK, 12, 3))
	body_stack.add_child(log_card)
	var l_stack := VBoxContainer.new()
	l_stack.add_theme_constant_override("separation", 6)
	log_card.add_child(l_stack)
	UITheme.make_section_heading(l_stack, "战役编年大事记（共 %d 条）" % GameManager.chronicle.size(), UITheme.BRASS, 15)

	if GameManager.chronicle.is_empty():
		var none := Label.new()
		none.text = "暂无战史记录。攻城略地、缔结同盟或缴获神兵都将自动载入史册。"
		none.add_theme_color_override("font_color", UITheme.MUTED)
		l_stack.add_child(none)
	else:
		for i in range(GameManager.chronicle.size() - 1, -1, -1):
			var ev: Dictionary = GameManager.chronicle[i]
			var lbl := Label.new()
			lbl.text = "%d 年 %02d 月  [%s]  %s" % [int(ev.year), int(ev.month), str(ev.tag), str(ev.text)]
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.add_theme_font_size_override("font_size", 14)
			lbl.add_theme_color_override("font_color", UITheme.PAPER)
			l_stack.add_child(lbl)

func _build_achievements_tab() -> void:
	var owned := GameManager.owned_cities().size()
	var relics := GameManager.captured_relics.size()
	var treaties := CampaignDiplomacy.active_treaty_count(GameManager)
	var has_induce := false
	var has_capture := false
	var has_recruit_cap := false
	for ev: Dictionary in GameManager.chronicle:
		var t := str(ev.get("tag", ""))
		if t == "攻城":
			has_capture = true
		elif t == "招降":
			has_recruit_cap = true
		elif t == "劝降":
			has_induce = true
	var badges := [
		{"name": "首战告捷", "done": has_capture or owned >= 2, "desc": "攻克第一座敌方城池，在废土乱世站稳脚跟。"},
		{"name": "霸业初成", "done": owned >= 6, "desc": "势力版图扩张至 6 座城池以上，威震一方。"},
		{"name": "神兵收藏家", "done": relics >= 5, "desc": "缴获并收录至少 5 件传世神兵（当前 %d / 13）。" % relics},
		{"name": "合纵连横", "done": treaties >= 1, "desc": "与他国缔结停战协定或军事同盟。"},
		{"name": "礼贤下士", "done": has_recruit_cap, "desc": "成功劝降一名战俘敌将归顺麾下。"},
		{"name": "不战屈人之兵", "done": has_induce or not GameManager.finale.result.is_empty(), "desc": "通过外交劝降和平兼并敌方势力，或达成终局胜利。"},
	]
	for b: Dictionary in badges:
		var done := bool(b.done)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.BRASS if done else UITheme.BORDER, UITheme.INK, 12, 3))
		body_stack.add_child(card)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		card.add_child(col)
		var title := Label.new()
		title.text = ("★ 已达成 · " if done else "○ 未解锁 · ") + str(b.name)
		title.add_theme_font_size_override("font_size", 16)
		title.add_theme_color_override("font_color", UITheme.BRASS if done else UITheme.MUTED)
		col.add_child(title)
		var desc := Label.new()
		desc.text = str(b.desc)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 13)
		desc.add_theme_color_override("font_color", UITheme.PAPER if done else UITheme.MUTED)
		col.add_child(desc)
