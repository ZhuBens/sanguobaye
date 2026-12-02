extends RefCounted
class_name WorldDialogs

static func open_city_archive(host: Control, city: Dictionary, ownership_text: String) -> void:
	var profile := CityAtlas.profile_for(city.name)
	var dialog := AcceptDialog.new()
	dialog.title = city.name + " · 城池档案"
	dialog.ok_button_text = "返回地图"
	dialog.theme = host.theme
	dialog.transient = true
	dialog.exclusive = true
	dialog.get_ok_button().theme_type_variation = &"PrimaryButton"
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	dialog.add_child(content)
	var art_frame := PanelContainer.new()
	art_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art_frame.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.GOLD_RIM, 4, 8))
	art_frame.add_child(ArchiveArt.illustration(ArchiveArt.city(profile), Vector2(230, 214)))
	content.add_child(art_frame)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 300
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	content.add_child(right)
	var title_lbl := Label.new()
	title_lbl.text = city.name
	title_lbl.theme_type_variation = &"DisplayLabel"
	title_lbl.add_theme_font_size_override("font_size", 26)
	title_lbl.add_theme_color_override("font_color", UITheme.BRASS)
	right.add_child(title_lbl)
	var meta := Label.new()
	meta.text = "%s  ·  %s" % [CityAtlas.description(profile), ownership_text]
	meta.add_theme_font_size_override("font_size", 14)
	meta.add_theme_color_override("font_color", UITheme.MUTED)
	right.add_child(meta)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	right.add_child(grid)
	for kpi in [["存粮", city.food, UITheme.BRASS], ["预备兵", city.mothball_arms, UITheme.JADE], ["民忠", city.people_devotion, UITheme.PAPER], ["防灾", city.avoid_calamity, UITheme.PAPER]]:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.badge_surface(kpi[2], 10, 6))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		var c_lbl := Label.new()
		c_lbl.text = kpi[0]
		c_lbl.add_theme_font_size_override("font_size", 12)
		c_lbl.add_theme_color_override("font_color", UITheme.MUTED)
		var v_lbl := Label.new()
		v_lbl.text = str(kpi[1])
		v_lbl.add_theme_font_size_override("font_size", 18)
		v_lbl.add_theme_color_override("font_color", kpi[2])
		col.add_child(c_lbl)
		col.add_child(v_lbl)
		card.add_child(col)
		grid.add_child(card)
	var status_lbl := Label.new()
	status_lbl.text = "城池状态 · " + CityManager.civic_status(city)
	status_lbl.add_theme_font_size_override("font_size", 14)
	status_lbl.add_theme_color_override("font_color", UITheme.RUST if int(city.state) != CityManager.CivicState.NORMAL else UITheme.JADE)
	right.add_child(status_lbl)
	host.add_child(dialog)
	UITheme.polish_buttons(dialog)
	UITheme.show_window(dialog, Vector2i(620, 355))

static func open_march_orders(host: Control, on_select_city: Callable) -> void:
	var window := Window.new()
	window.title = "行军与路线"
	window.transient = true
	window.exclusive = true
	window.unresizable = true
	window.theme = host.theme
	window.close_requested.connect(window.queue_free)
	host.add_child(window)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.command_surface(16))
	window.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UITheme.reveal(panel, 0.55, 0.20)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	var rules_card := PanelContainer.new()
	rules_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.INK, 12, 7))
	body.add_child(rules_card)
	var rules_stack := VBoxContainer.new()
	rules_stack.add_theme_constant_override("separation", 6)
	rules_card.add_child(rules_stack)
	UITheme.make_section_heading(rules_stack, "地形通行规则（每队每月可移驻一段）", UITheme.BRASS, 15)
	for terrain in range(StrategicMarchSystem.ROUTE_NAMES.size()):
		var color: Color = StrategicMarchSystem.ROUTE_COLORS[terrain]
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", UITheme.badge_surface(Color(color, 1.0), 10, 4))
		var rule := Label.new()
		rule.text = "%s  ·  %s" % [StrategicMarchSystem.ROUTE_NAMES[terrain], StrategicMarchSystem.ROUTE_RULES[terrain]]
		rule.add_theme_font_size_override("font_size", 14)
		rule.add_theme_color_override("font_color", Color(color, 1.0).lightened(0.18))
		pill.add_child(rule)
		rules_stack.add_child(pill)
	UITheme.make_section_heading(body, "在途部队与备路进度", UITheme.JADE, 15)
	var list_card := PanelContainer.new()
	list_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_card.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.BORDER, 10, 7))
	body.add_child(list_card)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_card.add_child(scroll)
	var orders := VBoxContainer.new()
	orders.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	orders.add_theme_constant_override("separation", 6)
	scroll.add_child(orders)
	var current: Array = GameManager.bridge.get_travel_orders()
	if current.is_empty():
		var empty := Label.new()
		empty.text = "暂无在途部队或备路指令。"
		empty.add_theme_color_override("font_color", UITheme.MUTED)
		orders.add_child(empty)
	for order: Dictionary in current:
		_add_intel_link(orders, window, StrategicMarchSystem.order_text(GameManager.bridge, order), UITheme.PAPER, order.target, on_select_city)
	UITheme.polish_buttons(window)
	UITheme.show_window(window, Vector2i(670, 430))

static func open_standings(host: Control, on_select_city: Callable, rival_move_formatter: Callable) -> void:
	var window := Window.new()
	window.title = "天下势力榜"
	window.transient = true
	window.exclusive = true
	window.unresizable = true
	window.theme = host.theme
	window.close_requested.connect(window.queue_free)
	host.add_child(window)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.command_surface(16))
	window.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UITheme.reveal(panel, 0.55, 0.20)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	panel.add_child(columns)

	var left_card := PanelContainer.new()
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.INK, 12, 7))
	columns.add_child(left_card)
	var left_box := VBoxContainer.new()
	left_box.add_theme_constant_override("separation", 8)
	left_card.add_child(left_box)
	UITheme.make_section_heading(left_box, "领地排名 · 增减 · 接壤城池", UITheme.BRASS, 15)
	var rows := _intel_column(left_box)

	var right_card := PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.JADE.darkened(0.15), UITheme.INK, 12, 7))
	columns.add_child(right_card)
	var right_box := VBoxContainer.new()
	right_box.add_theme_constant_override("separation", 8)
	right_card.add_child(right_box)
	var history_title := "最近城池易主纪事" if not GameManager.rival_history.is_empty() else "暂无城池易主记录"
	UITheme.make_section_heading(right_box, history_title, UITheme.JADE, 15)
	var recent := _intel_column(right_box)

	for entry in GameManager.faction_standings():
		var owner := int(entry.id)
		var ours := owner == GameManager.player_faction
		var change := "  (%+d)" % entry.change if entry.change != 0 else ""
		var border := "   ·   接壤 %d 城" % entry.border if entry.border > 0 else ""
		_add_intel_link(rows, window, "%02d   %s%s   ·   %d 城%s%s" % [entry.rank,
			GameManager.ruler_name(owner), "（我方）" if ours else "", entry.cities, change, border],
			CampaignCatalogue.faction_color(owner, GameManager.player_faction), entry.city, on_select_city)
	for move: Dictionary in GameManager.rival_history:
		var date := int(move.month)
		_add_intel_link(recent, window, "%d 年 %02d 月   %s" % [(date - 1) / 12, (date - 1) % 12 + 1, str(rival_move_formatter.call(move))],
			CampaignCatalogue.faction_color(int(move.owner), GameManager.player_faction), move.city, on_select_city)
	UITheme.polish_buttons(window)
	UITheme.show_window(window, Vector2i(880, 560))

static func show_quarterly_event(host: Control, event: Dictionary, on_resolved: Callable) -> void:
	var window := Window.new()
	window.title = str(event.get("tag", "季度战局")) + " · " + str(event.get("title", "废土抉择"))
	window.transient = true
	window.exclusive = true
	window.unresizable = true
	window.theme = host.theme
	window.close_requested.connect(func():
		GameManager.pending_quarter_event.clear()
		window.queue_free()
	)
	host.add_child(window)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.command_surface(18))
	window.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UITheme.reveal(panel, 0.55, 0.22)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.INK, 12, 3))
	body.add_child(header)
	var h_stack := VBoxContainer.new()
	h_stack.add_theme_constant_override("separation", 4)
	header.add_child(h_stack)
	var tag_lbl := Label.new()
	tag_lbl.text = str(event.get("tag", "季度抉择"))
	tag_lbl.add_theme_font_size_override("font_size", 13)
	tag_lbl.add_theme_color_override("font_color", UITheme.BRASS)
	h_stack.add_child(tag_lbl)
	var title_lbl := Label.new()
	title_lbl.text = str(event.get("title", ""))
	title_lbl.theme_type_variation = &"DisplayLabel"
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", UITheme.PAPER)
	h_stack.add_child(title_lbl)
	var desc := Label.new()
	desc.text = str(event.get("body", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 15)
	desc.add_theme_color_override("font_color", UITheme.PAPER)
	desc.add_theme_constant_override("line_spacing", 5)
	body.add_child(desc)
	var choices: Array = event.get("choices", [])
	for i in range(choices.size()):
		var btn := Button.new()
		btn.text = str(choices[i].get("label", "确定"))
		btn.custom_minimum_size.y = 42
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if i == 0:
			btn.theme_type_variation = &"PrimaryButton"
		btn.pressed.connect(func():
			var receipt := WastelandEvents.resolve_event(GameManager, event, i)
			GameAudio.play_ui(&"ui_confirm", -4.0)
			window.queue_free()
			on_resolved.call(receipt)
		)
		body.add_child(btn)
	UITheme.polish_buttons(window)
	UITheme.show_window(window, Vector2i(580, 340))

static func _intel_column(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	scroll.add_child(rows)
	return rows

static func _add_intel_link(rows: VBoxContainer, window: Window, caption: String, color: Color, city_id: int, on_select_city: Callable) -> void:
	var link := Button.new()
	link.text = caption
	link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	link.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	link.add_theme_color_override("font_color", color)
	link.tooltip_text = caption + "\n点击在地图上查看"
	link.pressed.connect(func():
		window.queue_free()
		on_select_city.call(city_id)
	)
	rows.add_child(link)
