extends Window
class_name CampaignDesk

signal open_management
signal locate_rival(city_id: int)
signal show_map_lens(mode: int)
signal open_assignment

func _ready() -> void:
	title = "战役目标"
	unresizable = true
	transient = true
	exclusive = true
	close_requested.connect(queue_free)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.command_surface(18))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UITheme.reveal(panel, 0.55, 0.24)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	panel.add_child(layout)
	var scroll := UITheme.scroll_body(layout)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)

	var status := GameManager.finale.progress(GameManager.bridge, GameManager.owned_cities())
	var result: Dictionary = status.result

	# Hero Banner Card
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.INK, 14, 8))
	body.add_child(hero)
	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation", 16)
	hero.add_child(identity)
	var portrait_frame := PanelContainer.new()
	portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_frame.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.GOLD_RIM, 3, 7))
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(72, 72)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = ArchiveArt.ruler(GameManager.faction_name())
	portrait_frame.add_child(portrait)
	identity.add_child(portrait_frame)

	var headline := VBoxContainer.new()
	headline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	headline.add_theme_constant_override("separation", 4)
	identity.add_child(headline)
	_label(headline, "%s   ·   %s   ·   %s" % [GameManager.campaign_name(), GameManager.faction_name(), CampaignFinale.PACE_NAMES[GameManager.finale.pace]], UITheme.MUTED, 13)
	if not result.is_empty():
		_label(headline, "战役胜利 · " + CampaignFinale.ROUTE_NAMES[result.route], UITheme.BRASS, 25)
		_label(headline, "%d 年 %02d 月达成  ·  当时领地 %d 城，安定 %d 城" % [
			result.year, result.month, result.cities, result.stable], UITheme.PAPER, 15)
	elif status.cities == 0:
		_label(headline, "战役失败", UITheme.RUST, 25)
		_label(headline, "最后一座城已失守。", UITheme.MUTED, 15)
	else:
		_label(headline, "决胜天下" if status.unlocked else "立足一方", UITheme.BRASS, 25)
		var foothold: Dictionary = GameManager.bridge.get_story_info()
		var description := "完成任意一条终局路线即可获胜。" if status.unlocked else \
			"完成前五章并控制 %d 城后，终局路线开始计入胜利结算。" % foothold.victory_goal
		_label(headline, description, UITheme.MUTED, 14)

	var assignment := GameManager.operations.opening_status(GameManager)
	if not assignment.is_empty() and status.cities > 0:
		_link(body, "开局任务 · %s%s  →" % [
			assignment.title, "（已完成）" if assignment.done else ""], _open_assignment)
	var benchmark: Dictionary = GameManager.operations.metrics.get("finale_entry", {})
	if not benchmark.is_empty():
		var bench_box := PanelContainer.new()
		bench_box.add_theme_stylebox_override("panel", UITheme.badge_surface(UITheme.BORDER, 10, 6))
		body.add_child(bench_box)
		_label(bench_box, "初入终局记录 · %d 次月结 / %d 次出征 / %d 次指令（同月重复 %d 次）" % [
			benchmark.months, benchmark.sieges, benchmark.orders, benchmark.repeated], UITheme.MUTED, 13)

	var routes := HBoxContainer.new()
	routes.add_theme_constant_override("separation", 14)
	body.add_child(routes)
	var military := _route(routes, CampaignFinale.MILITARY, UITheme.BRASS, result)
	_label(military, "扩张领地，达到下列城池数。", UITheme.MUTED, 14)
	_meter(military, "领地", status.cities, status.military_goal, UITheme.BRASS)
	if int(status.stronghold_goal) > 0:
		_meter(military, "核心城池", status.strongholds, status.stronghold_goal, UITheme.BRASS)
		_meter(military, "连续守住", status.front_months, status.military_month_goal, UITheme.BRASS)
		_label(military, "领地和核心城池须同时达标。", UITheme.MUTED, 13)
	if result.is_empty() and status.cities > 0:
		for faction in GameManager.faction_standings():
			if faction.id == GameManager.player_faction:
				continue
			var rival := Button.new()
			rival.text = "最大对手 · %s（%d 城） →" % [GameManager.ruler_name(faction.id), faction.cities]
			rival.tooltip_text = "在地图上查看该势力的一座城池"
			rival.alignment = HORIZONTAL_ALIGNMENT_LEFT
			rival.pressed.connect(_locate_rival.bind(int(faction.city)))
			military.add_child(rival)
			break

	var civic := _route(routes, CampaignFinale.CIVIC, UITheme.JADE, result)
	_label(civic, "无灾、民忠 ≥ %d、防灾 ≥ %d 的城池计为安定城。" % [
		CampaignFinale.STABLE_LOYALTY, CampaignFinale.STABLE_PREVENTION], UITheme.MUTED, 14)
	_meter(civic, "领地", status.cities, status.civic_goal, UITheme.JADE)
	_meter(civic, "安定城", status.stable, status.stable_goal, UITheme.JADE)
	_meter(civic, "连续达标月结", status.months, status.civic_month_goal, UITheme.JADE)
	_label(civic, "领地与安定城须同时达标；中途跌破任一条件，月结进度归零。", UITheme.MUTED, 13)

	layout.add_child(HSeparator.new())
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	layout.add_child(actions)
	_link(actions, "查看进军地图", _view_lens.bind(StrategyMapLens.Mode.MILITARY))
	_link(actions, "查看治理地图", _view_lens.bind(StrategyMapLens.Mode.CIVIC))
	var manage := Button.new()
	manage.text = "查看城池治理"
	manage.disabled = status.cities == 0
	manage.pressed.connect(func():
		hide()
		queue_free()
		open_management.emit()
	)
	actions.add_child(manage)
	var back := Button.new()
	back.text = "返回地图" if result.is_empty() or status.cities == 0 else "继续征战"
	back.theme_type_variation = &"PrimaryButton"
	back.pressed.connect(queue_free)
	actions.add_child(back)
	UITheme.polish_buttons(self)
	back.grab_focus.call_deferred()

func _link(parent: Control, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(action)
	parent.add_child(button)

func _view_lens(mode: int) -> void:
	hide()
	queue_free()
	show_map_lens.emit(mode)

func _open_assignment() -> void:
	hide()
	queue_free()
	open_assignment.emit()

func _locate_rival(city_id: int) -> void:
	hide()
	queue_free()
	locate_rival.emit(city_id)

func _route(parent: Control, route: String, accent: Color, result: Dictionary) -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	card.custom_minimum_size.x = 260
	var surface := UITheme.card_surface(accent, UITheme.INK, 15, 8)
	surface.border_width_top = 3
	card.add_theme_stylebox_override("panel", surface)
	parent.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	card.add_child(stack)
	var heading: String = CampaignFinale.ROUTE_NAMES[route]
	if result.get("route", "") == route:
		heading += "  ·  已达成"
	_label(stack, heading, accent, 20)
	return stack

func _label(parent: Control, value: String, color: Color, font_size := 15) -> void:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if font_size >= 24:
		label.theme_type_variation = &"DisplayLabel"
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)

func _meter(parent: Control, caption: String, value: int, goal: int, color: Color) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var cap := Label.new()
	cap.text = caption
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.add_theme_font_size_override("font_size", 14)
	cap.add_theme_color_override("font_color", UITheme.PAPER)
	row.add_child(cap)
	var val := Label.new()
	val.text = "%d / %d" % [value, goal]
	val.add_theme_font_size_override("font_size", 14)
	val.add_theme_color_override("font_color", color)
	row.add_child(val)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 7
	bar.add_theme_stylebox_override("fill", UITheme.surface(color, color.lightened(0.2), 0, 3))
	parent.add_child(bar)
	UITheme.set_meter(bar, value, goal, true)
