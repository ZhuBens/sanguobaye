extends DetailWindow
class_name RulerRankDesk

func _ready() -> void:
	build_page("君主档案")
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.scroll_body(content).add_child(body)

	var level := GameManager.ruler_level
	var name_of_ruler := GameManager.faction_name()

	# Hero Dossier Card
	var hero_card := PanelContainer.new()
	hero_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.CARD, 16, 8))
	body.add_child(hero_card)
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation", 18)
	hero_card.add_child(hero)

	var portrait_frame := PanelContainer.new()
	portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_frame.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.GOLD_RIM, 4, 8))
	portrait_frame.add_child(ArchiveArt.illustration(ArchiveArt.ruler(name_of_ruler), Vector2(158, 158)))
	hero.add_child(portrait_frame)

	var dossier := VBoxContainer.new()
	dossier.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dossier.add_theme_constant_override("separation", 8)
	hero.add_child(dossier)

	var officer: Dictionary = GameManager.bridge.get_person_info(GameManager.player_faction - 1)
	var station := int(officer.get("station", -1))
	var current_city: Dictionary = GameManager.bridge.get_city_info(station) if station >= 0 else {}

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	dossier.add_child(title_row)
	var name_lbl := Label.new()
	name_lbl.text = name_of_ruler
	name_lbl.theme_type_variation = &"DisplayLabel"
	name_lbl.add_theme_font_size_override("font_size", 28)
	name_lbl.add_theme_color_override("font_color", UITheme.BRASS)
	title_row.add_child(name_lbl)

	var rank_pill := PanelContainer.new()
	rank_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rank_pill.add_theme_stylebox_override("panel", UITheme.badge_surface(UITheme.JADE, 10, 4))
	var rank_lbl := Label.new()
	rank_lbl.text = "君主 %d 级" % level
	rank_lbl.add_theme_font_size_override("font_size", 14)
	rank_lbl.add_theme_color_override("font_color", UITheme.JADE)
	rank_pill.add_child(rank_lbl)
	title_row.add_child(rank_pill)

	_label(dossier, "%s   ·   驻地：%s" % [GameManager.campaign_name(), current_city.get("name", "暂无")], UITheme.MUTED, 14)
	if not officer.is_empty():
		UITheme.make_stat_pills(dossier, officer)

	var quote_box := PanelContainer.new()
	quote_box.add_theme_stylebox_override("panel", UITheme.badge_surface(UITheme.GOLD_RIM.darkened(0.15), 12, 8))
	dossier.add_child(quote_box)
	var advice := Label.new()
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	advice.text = ArchiveArt.RULER_GUIDES.get(name_of_ruler, "打开战役目标查看当前路线。临近敌境的城池优先安排驻军和补给。")
	advice.add_theme_color_override("font_color", UITheme.PAPER)
	advice.add_theme_font_size_override("font_size", 15)
	advice.add_theme_constant_override("line_spacing", 6)
	quote_box.add_child(advice)

	if level < RulerRank.max_level():
		_add_progress(body, level + 1, GameManager.ruler_resources())
	else:
		_label(body, "已达到最高君主等级", UITheme.JADE, 18)

	var note_card := PanelContainer.new()
	note_card.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.BORDER.darkened(0.15), 11, 6))
	body.add_child(note_card)
	_label(note_card, "规则说明 · 兵力含预备兵与已编部队，马匹含库存与骑兵配马；四项同时达标即自动晋升，不消耗物资且等级永久保留。", UITheme.MUTED, 14)

	_add_requirements(body, level)

func _add_progress(parent: VBoxContainer, next_level: int, resources: Dictionary) -> void:
	var met := RulerRank.requirements_met(resources, next_level)
	UITheme.make_section_heading(parent, "晋升 %d 级进度（已达标 %d / %d 项）" % [next_level, met, RulerRank.METRICS.size()], UITheme.BRASS, 17)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var requirements: Array = RulerRank.REQUIREMENTS[next_level - 1]
	for index in range(RulerRank.METRICS.size()):
		var current := int(resources[RulerRank.METRICS[index]])
		var goal := int(requirements[index])
		var done := current >= goal
		var accent := UITheme.JADE if done else UITheme.BRASS
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.card_surface(accent, UITheme.INK, 12, 7))
		row.add_child(card)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		card.add_child(column)
		_label(column, RulerRank.LABELS[index], UITheme.MUTED, 14)
		_label(column, "%d / %d" % [current, goal], UITheme.PAPER, 20)
		var bar := ProgressBar.new()
		bar.custom_minimum_size.y = 6
		bar.show_percentage = false
		bar.max_value = goal
		bar.value = current
		bar.add_theme_stylebox_override("fill", UITheme.surface(accent, accent.lightened(0.2), 0, 3))
		column.add_child(bar)
		_label(column, "已达标" if done else "还差 %d %s" % [goal - current, RulerRank.UNITS[index]], accent, 13)

func _add_requirements(parent: VBoxContainer, level: int) -> void:
	UITheme.make_section_heading(parent, "历级晋升标准", UITheme.GOLD_RIM, 17)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.BORDER, 10, 8))
	parent.add_child(frame)
	var table := GridContainer.new()
	table.columns = RulerRank.METRICS.size() + 1
	table.add_theme_constant_override("v_separation", 4)
	table.add_theme_constant_override("h_separation", 4)
	frame.add_child(table)
	for heading: String in ["等级"] + RulerRank.LABELS:
		_cell(table, heading, UITheme.BRASS, Color("#1a2724"), 14, heading == "等级")
	for rank in range(1, RulerRank.max_level() + 1):
		var color := UITheme.PAPER
		var bg := Color("#131d1c") if rank % 2 == 0 else Color("#0e1616")
		var caption := "%d 级" % rank
		if rank == level:
			color = UITheme.JADE
			bg = Color("#16312a")
			caption += " · 当前"
		elif rank == level + 1:
			color = UITheme.BRASS
			bg = Color("#282319")
			caption += " · 下一级"
		_cell(table, caption, color, bg, 14, true)
		for goal: int in RulerRank.REQUIREMENTS[rank - 1]:
			_cell(table, "—" if goal == 0 else str(goal), color, bg, 14, false)

func _cell(parent: GridContainer, caption: String, color: Color, bg: Color, font_size: int, left: bool) -> void:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(3)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", style)
	var lbl := Label.new()
	lbl.text = caption
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", font_size)
	box.add_child(lbl)
	parent.add_child(box)

func _label(parent: Control, caption: String, color: Color, font_size := TEXT_SIZE) -> void:
	var label := Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", color)
	if font_size >= 25:
		label.theme_type_variation = &"DisplayLabel"
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
