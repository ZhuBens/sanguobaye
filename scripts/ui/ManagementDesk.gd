extends Window
class_name ManagementDesk

const BATCH_ACTIONS := {
	CityManager.OrderCode.ASSART: ["开垦", "农业", "每城消耗 10 金和武将 4 体力。"],
	CityManager.OrderCode.ATTRACT_BIZ: ["招商", "商业", "每城消耗 10 金和武将 4 体力。"],
	CityManager.OrderCode.CONSCRIPTION: ["征兵", "预备兵", "每城最多征募 300 名待编预备兵，按实招人数扣金。武将消耗 4 体力。"],
	CityManager.OrderCode.GOVERN: ["防灾", "防灾", "解除旱涝预警并提高防灾，减少当季粮食损失。每城消耗 10 金和武将 4 体力。"],
	CityManager.OrderCode.INSPECT: ["安民", "民忠", "提高民忠。低于 40 时月税减少两成，达到 70 时增加一成。每城消耗 10 金和武将 4 体力。"]
}
const BATCH_FAILURES := {1: "无可执行武将", 2: "体力不足", 3: "府库不足", 4: "已达上限或当前无可征人数"}

var city_id := -1
var roster := Tree.new()
var territory_total := Label.new()
var stability_total := Label.new()
var money_total := Label.new()
var food_total := Label.new()
var ruler_title := Label.new()
var ruler_portrait := TextureRect.new()
var ruler_stats := Label.new()
var ruler_posting := Label.new()
var notes := Label.new()
var batch_result := Label.new()
var batch_scope := OptionButton.new()
var scope_count := Label.new()
var batch_scroll: ScrollContainer
var batch_buttons: Array[Button] = []
var city_title := Label.new()
var city_art := TextureRect.new()
var city_status := Label.new()
var city_stats := Label.new()
var city_kpi_values: Array[Label] = []
var loyalty_bar := ProgressBar.new()
var prevent_bar := ProgressBar.new()
var policy_hint := Label.new()
var policy := OptionButton.new()
var close_button := Button.new()
var city_values: Dictionary = {}
var stock_motion: Tween

func _ready() -> void:
	title = "经营总览"
	unresizable = true
	transient = true
	exclusive = true
	borderless = true
	gui_snap_controls_to_pixels = true
	close_requested.connect(queue_free)
	window_input.connect(_handle_window_input)
	get_parent().get_viewport().size_changed.connect(_refit)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.command_surface(16))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UITheme.reveal(panel, 0.55, 0.20)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	panel.add_child(body)
	_add_overview(body)
	_add_batch_panel(body)
	_add_city_workspace(body)

	var owned := GameManager.owned_cities()
	if city_id not in owned:
		city_id = owned[0] if not owned.is_empty() else -1
	UITheme.polish_buttons(self)
	_refresh()

func _handle_window_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		set_input_as_handled()
		queue_free()

func _refit() -> void:
	if visible and get_parent() != null:
		UITheme.center_window(self, Vector2i(1180, 700))

func _add_overview(body: VBoxContainer) -> void:
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", UITheme.banner_surface(10))
	body.add_child(banner)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	banner.add_child(header)

	var portrait_frame := PanelContainer.new()
	portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_frame.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.GOLD_RIM, 2, 2))
	header.add_child(portrait_frame)
	ruler_portrait.custom_minimum_size = Vector2(56, 56)
	ruler_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ruler_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ruler_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait_frame.add_child(ruler_portrait)

	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.add_theme_constant_override("separation", 2)
	header.add_child(identity)
	ruler_title.theme_type_variation = &"DisplayLabel"
	ruler_title.add_theme_font_size_override("font_size", 22)
	ruler_title.add_theme_color_override("font_color", UITheme.BRASS)
	ruler_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	identity.add_child(ruler_title)
	ruler_stats.theme_type_variation = &"MutedLabel"
	ruler_stats.add_theme_font_size_override("font_size", 13)
	ruler_stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	identity.add_child(ruler_stats)
	ruler_posting.add_theme_font_size_override("font_size", 13)
	ruler_posting.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	identity.add_child(ruler_posting)

	_counter(header, "领地", territory_total, UITheme.BRASS, 88)
	var stability := _counter(header, "安定城", stability_total, UITheme.JADE, 96)
	stability.mouse_filter = Control.MOUSE_FILTER_PASS
	stability.tooltip_text = "状态正常，民忠 ≥ %d 且防灾 ≥ %d 的城池计为安定。" % [
		CampaignFinale.STABLE_LOYALTY, CampaignFinale.STABLE_PREVENTION]
	_counter(header, "全势力资金", money_total, UITheme.BRASS, 102)
	_counter(header, "全势力粮草", food_total, UITheme.PAPER, 102)

	close_button.name = "ReturnToGame"
	close_button.text = "返回游戏"
	close_button.theme_type_variation = &"PrimaryButton"
	close_button.custom_minimum_size = Vector2(124, 54)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.add_theme_font_size_override("font_size", 15)
	close_button.pressed.connect(queue_free)
	header.add_child(close_button)

func _counter(parent: Control, caption: String, value: Label, accent := UITheme.BRASS, min_w := 96) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size.x = min_w
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", UITheme.badge_surface(accent, 8, 5))
	parent.add_child(card)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 1)
	card.add_child(stack)
	var heading := _add_label(stack, caption, UITheme.MUTED, 12)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.add_theme_color_override("font_color", accent)
	value.add_theme_font_size_override("font_size", 19)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(value)
	return card

func _add_batch_panel(body: VBoxContainer) -> void:
	var dispatch := PanelContainer.new()
	dispatch.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.BORDER, UITheme.CARD, 10, 3))
	body.add_child(dispatch)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 7)
	dispatch.add_child(stack)
	var scope_row := HBoxContainer.new()
	scope_row.add_theme_constant_override("separation", 10)
	stack.add_child(scope_row)
	UITheme.make_section_heading(scope_row, "批量政令调度", UITheme.BRASS, 15)
	for text in CityManager.BATCH_SCOPE_NAMES:
		batch_scope.add_item(text)
	batch_scope.custom_minimum_size.y = 32
	batch_scope.item_selected.connect(_on_batch_scope_changed)
	batch_scope.tooltip_text = "与非己方城池相邻的城为前线，其余为后方。"
	scope_row.add_child(batch_scope)
	scope_count.theme_type_variation = &"MutedLabel"
	scope_count.add_theme_font_size_override("font_size", 13)
	scope_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scope_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scope_row.add_child(scope_count)

	var batch := HBoxContainer.new()
	batch.add_theme_constant_override("separation", 8)
	stack.add_child(batch)
	for kind: int in BATCH_ACTIONS:
		var action: Array = BATCH_ACTIONS[kind]
		var button := _add_button(batch, action[0], _run_batch.bind(kind), &"QuietButton")
		button.tooltip_text = "范围内每城由驻城武将执行一次。\n" + action[2]
		batch_buttons.append(button)
	var guard := _add_button(batch, "补充驻军…", _open_garrison_desk, &"PrimaryButton")
	guard.tooltip_text = "按当前范围预览各城补员，再统一执行。"
	batch_buttons.append(guard)

	batch_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	batch_result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	batch_result.add_theme_font_size_override("font_size", 13)
	batch_scroll = UITheme.scroll_body(stack)
	batch_scroll.size_flags_vertical = Control.SIZE_FILL
	batch_scroll.custom_minimum_size.y = 38
	batch_scroll.add_child(batch_result)
	batch_scroll.hide()

func _add_city_workspace(body: VBoxContainer) -> void:
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 12)
	body.add_child(columns)

	var ledger := VBoxContainer.new()
	ledger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger.add_theme_constant_override("separation", 6)
	columns.add_child(ledger)
	UITheme.make_section_heading(ledger, "全势力城池账册（点击行查看右侧详情）", UITheme.JADE, 15)
	var headers := ["城池", "位置", "府库", "存粮", "预备兵", "马匹", "民忠", "防灾", "状态", "月度方针"]
	var widths := [68, 56, 62, 66, 68, 54, 52, 52, 66, 98]
	roster.columns = headers.size()
	roster.select_mode = Tree.SELECT_ROW
	roster.column_titles_visible = true
	roster.hide_root = true
	roster.scroll_horizontal_enabled = true
	roster.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for column in range(headers.size()):
		roster.set_column_title(column, headers[column])
		roster.set_column_custom_minimum_width(column, widths[column])
		roster.set_column_title_alignment(column, _column_alignment(column))
	roster.item_selected.connect(_select_item)
	ledger.add_child(roster)
	notes.theme_type_variation = &"MutedLabel"
	notes.add_theme_font_size_override("font_size", 13)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ledger.add_child(notes)

	var detail := PanelContainer.new()
	detail.custom_minimum_size.x = 288
	detail.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.CARD, 12, 3))
	columns.add_child(detail)
	var sidebar := VBoxContainer.new()
	sidebar.add_theme_constant_override("separation", 8)
	detail.add_child(sidebar)
	var editor_scroll := UITheme.scroll_body(sidebar)
	var editor := VBoxContainer.new()
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.add_theme_constant_override("separation", 8)
	editor_scroll.add_child(editor)

	var city_header := HBoxContainer.new()
	city_header.add_theme_constant_override("separation", 10)
	editor.add_child(city_header)
	var art_frame := PanelContainer.new()
	art_frame.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.BORDER, 3, 2))
	city_art.custom_minimum_size = Vector2(62, 52)
	city_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	city_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	city_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art_frame.add_child(city_art)
	city_header.add_child(art_frame)
	var city_identity := VBoxContainer.new()
	city_identity.alignment = BoxContainer.ALIGNMENT_CENTER
	city_identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	city_header.add_child(city_identity)
	city_title.theme_type_variation = &"DisplayLabel"
	city_title.add_theme_font_size_override("font_size", 24)
	city_title.add_theme_color_override("font_color", UITheme.BRASS)
	city_identity.add_child(city_title)
	city_status.add_theme_font_size_override("font_size", 13)
	city_identity.add_child(city_status)

	var kpi_grid := GridContainer.new()
	kpi_grid.columns = 2
	kpi_grid.add_theme_constant_override("h_separation", 6)
	kpi_grid.add_theme_constant_override("v_separation", 6)
	editor.add_child(kpi_grid)
	for spec in [["府库", UITheme.BRASS], ["存粮", UITheme.PAPER], ["预备兵", UITheme.JADE], ["战马", UITheme.COL_ACCENT_GREEN]]:
		var k_card := PanelContainer.new()
		k_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k_card.add_theme_stylebox_override("panel", UITheme.badge_surface(spec[1], 8, 4))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		_add_label(col, spec[0], UITheme.MUTED, 11)
		var v := _add_label(col, "—", spec[1], 16)
		city_kpi_values.append(v)
		k_card.add_child(col)
		kpi_grid.add_child(k_card)

	var meters := VBoxContainer.new()
	meters.add_theme_constant_override("separation", 4)
	editor.add_child(meters)
	_add_label(meters, "民忠 / 安定阈值 70", UITheme.MUTED, 12)
	loyalty_bar.custom_minimum_size.y = 6
	loyalty_bar.max_value = 100
	loyalty_bar.show_percentage = false
	meters.add_child(loyalty_bar)
	_add_label(meters, "防灾 / 安定阈值 60", UITheme.MUTED, 12)
	prevent_bar.custom_minimum_size.y = 6
	prevent_bar.max_value = 100
	prevent_bar.show_percentage = false
	meters.add_child(prevent_bar)

	city_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	city_stats.add_theme_font_size_override("font_size", 13)
	city_stats.add_theme_constant_override("line_spacing", 3)
	editor.add_child(city_stats)

	editor.add_child(HSeparator.new())
	UITheme.make_section_heading(editor, "自动月度方针", UITheme.BRASS, 14)
	for i in range(InteriorSystem.POLICY_NAMES.size()):
		policy.add_item(InteriorSystem.POLICY_NAMES[i], i)
	policy.custom_minimum_size.y = 34
	policy.item_selected.connect(_set_policy)
	editor.add_child(policy)
	policy_hint.theme_type_variation = &"MutedLabel"
	policy_hint.add_theme_font_size_override("font_size", 13)
	policy_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	editor.add_child(policy_hint)

	var civic := HBoxContainer.new()
	civic.add_theme_constant_override("separation", 7)
	sidebar.add_child(civic)
	_add_button(civic, "治理防灾", _civic_order.bind(CityManager.OrderCode.GOVERN), &"QuietButton")
	_add_button(civic, "出巡安民", _civic_order.bind(CityManager.OrderCode.INSPECT), &"QuietButton")
	var shortcuts := HBoxContainer.new()
	shortcuts.add_theme_constant_override("separation", 7)
	sidebar.add_child(shortcuts)
	_add_button(shortcuts, "物资调拨", _open_transfer, &"PrimaryButton")
	_add_button(shortcuts, "地图定位", _view_city, &"QuietButton")

func _column_alignment(column: int) -> HorizontalAlignment:
	if column in [0, 9]:
		return HORIZONTAL_ALIGNMENT_LEFT
	return HORIZONTAL_ALIGNMENT_RIGHT if column >= 2 and column <= 7 else HORIZONTAL_ALIGNMENT_CENTER

func _add_label(parent: Control, label_text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = label_text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func _add_button(parent: Control, caption: String, action: Callable, variation: StringName) -> Button:
	var button := Button.new()
	button.text = caption
	button.theme_type_variation = variation
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 36
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _grouped_number(value: int) -> String:
	var digits := str(value)
	for offset in range(digits.length() - 3, 0, -3):
		digits = digits.insert(offset, ",")
	return digits

func _run_batch(kind: int) -> void:
	var summary := CityManager.exec_owned(kind, batch_scope.selected)
	var action: Array = BATCH_ACTIONS[kind]
	var skipped: Dictionary = summary.skipped
	var skipped_count := 0
	var details: PackedStringArray = []
	for reason: int in skipped:
		var cities: PackedStringArray = skipped[reason]
		skipped_count += cities.size()
		details.append("%s %d 城（%s）" % [BATCH_FAILURES.get(reason, "指令未完成"), cities.size(), "、".join(cities)])
	var result := "%s · %s完成 %d 城，跳过 %d 城" % [
		CityManager.BATCH_SCOPE_NAMES[batch_scope.selected], action[0], summary.completed, skipped_count]
	if kind == CityManager.OrderCode.CONSCRIPTION:
		result += " · 实招 %d 名待编预备兵，花费 %d 金" % [summary.recruited, summary.recruit_gold]
		var reward := int(summary.gain) - int(summary.recruited)
		if reward > 0:
			result += " · 章节奖励 %d 名" % reward
	else:
		result += " · %s合计 %+d" % [action[1], summary.gain]
		if int(summary.cleared) > 0:
			result += " · 已解除 %d 城预警或异常" % summary.cleared
		if int(summary.harvest_gain) > 0:
			result += " · 下季预计多收粮 %d" % summary.harvest_gain
		if int(summary.tax_gain) > 0:
			result += " · 每月预计增税 %d" % summary.tax_gain
	if summary.chapter_advanced:
		result += " · 已进入下一章"
	if skipped_count > 0:
		result += "\n" + " · ".join(details)
	batch_result.text = result
	batch_scroll.custom_minimum_size.y = 44 if result.contains("\n") else 24
	batch_scroll.show()
	batch_scroll.scroll_vertical = 0
	batch_result.add_theme_color_override("font_color", UITheme.JADE if summary.completed > 0 else UITheme.RUST)
	UITheme.reveal(batch_result)
	_refresh()

func _on_batch_scope_changed(_index: int) -> void:
	_refresh_scope()

func _refresh_scope() -> void:
	var count := CityManager.batch_cities(batch_scope.selected).size()
	scope_count.text = "%d 座城可接令 · 每城最多执行一次" % count
	for button in batch_buttons:
		button.disabled = count == 0

func _refresh(message := "") -> void:
	_refresh_scope()
	var bridge := GameManager.bridge
	var ruler: Dictionary = bridge.get_person_info(GameManager.player_faction - 1)
	var ruler_name := GameManager.faction_name()
	ruler_portrait.texture = ArchiveArt.ruler(ruler_name)
	ruler_title.text = "%s   ·   君主 %d 级" % [ruler_name, GameManager.ruler_level]
	ruler_stats.text = UITheme.person_attributes(ruler)
	var station: Dictionary = bridge.get_city_info(int(ruler.station)) if int(ruler.station) >= 0 else {}
	ruler_posting.text = "驻地 %s    带兵 %d / %d" % [station.get("name", "暂无驻地"), ruler.arms, ruler.max_arms]
	if int(ruler.inspect_bonus) > 0:
		ruler_posting.text += "    安民 +%d" % int(ruler.inspect_bonus)
	var owned := GameManager.owned_cities()
	var totals := GameManager.faction_resources()
	money_total.text = _grouped_number(int(totals.money))
	food_total.text = _grouped_number(int(totals.food))
	if stock_motion != null:
		stock_motion.kill()
	var changed_cells: Array = []
	roster.clear()
	var root_item := roster.create_item()
	var selected: TreeItem
	for id in owned:
		var city: Dictionary = bridge.get_city_info(id)
		var frontier := CityManager.has_frontier(id)
		var actor := GameManager.actor_for_city(id)
		var food_required: int = bridge.battle_supply(actor)
		var position := ("粮紧" if int(city.food) < food_required else "前线") if frontier else "后方"
		var stable := CampaignFinale.is_stable(city)
		var status := "安定" if stable else CityManager.civic_status(city)
		var row := roster.create_item(root_item)
		var cells := [city.name, position, city.money, city.food, city.mothball_arms, city.horses, city.people_devotion,
			city.avoid_calamity, status, InteriorSystem.POLICY_NAMES[GameManager.policy_for(id)]]
		row.set_custom_minimum_height(34)
		for column in range(cells.size()):
			var text := _grouped_number(int(cells[column])) if column >= 2 and column <= 5 else str(cells[column])
			row.set_text(column, text)
			row.set_text_alignment(column, _column_alignment(column))
		row.set_custom_color(1, UITheme.BRASS if frontier else UITheme.MUTED)
		row.set_custom_color(9, UITheme.MUTED)
		var previous: Array = city_values.get(id, [])
		if not previous.is_empty():
			for column in range(2, 8):
				if cells[column] != previous[column]:
					var accent := UITheme.JADE if int(cells[column]) > int(previous[column]) else UITheme.RUST
					row.set_custom_color(column, accent)
					changed_cells.append([row, column, accent])
		city_values[id] = cells
		if position == "粮紧":
			row.set_custom_color(1, UITheme.RUST)
		if stable:
			row.set_custom_color(8, UITheme.JADE)
		elif int(city.state) != CityManager.CivicState.NORMAL:
			row.set_custom_color(8, UITheme.RUST)
		row.set_metadata(0, id)
		if id == city_id:
			selected = row
	if selected != null:
		selected.select(0)
	if not changed_cells.is_empty():
		stock_motion = create_tween()
		stock_motion.tween_interval(0.5)
		stock_motion.tween_method(func(weight: float):
			for change: Array in changed_cells:
				change[0].set_custom_color(change[1], (change[2] as Color).lerp(UITheme.PAPER, weight))
		, 0.0, 1.0, 0.65)
	var progress := GameManager.finale.progress(bridge, owned)
	territory_total.text = "%d 城" % owned.size()
	stability_total.text = "%d / %d" % [progress.stable, progress.stable_goal]
	notes.text = message if not message.is_empty() else GameManager.latest_policy_report
	notes.visible = not notes.text.is_empty()
	if city_id >= 0:
		_refresh_city()

func _select_item() -> void:
	var item := roster.get_selected()
	if item != null:
		city_id = int(item.get_metadata(0))
		_refresh_city()

func _refresh_city() -> void:
	var bridge := GameManager.bridge
	var city: Dictionary = bridge.get_city_info(city_id)
	city_title.text = city.name
	var stable := CampaignFinale.is_stable(city)
	city_art.texture = CityAtlas.art_for(CityAtlas.profile_for(city.name))
	city_status.text = "★ 安定城池" if stable else CityManager.civic_status(city)
	city_status.add_theme_color_override("font_color", UITheme.JADE if stable else UITheme.MUTED)
	if city_kpi_values.size() == 4:
		city_kpi_values[0].text = _grouped_number(int(city.money))
		city_kpi_values[1].text = _grouped_number(int(city.food))
		city_kpi_values[2].text = _grouped_number(int(city.mothball_arms))
		city_kpi_values[3].text = _grouped_number(int(city.horses))
	UITheme.set_meter(loyalty_bar, float(city.people_devotion), 100.0, false)
	UITheme.set_meter(prevent_bar, float(city.avoid_calamity), 100.0, false)
	city_stats.text = "%s\n%s\n民忠 %d · 防灾 %d" % [
		CityManager.tax_text(city), CityManager.harvest_text(city), city.people_devotion, city.avoid_calamity]
	if int(city.state) != CityManager.CivicState.NORMAL:
		city_status.add_theme_color_override("font_color", UITheme.RUST)
	var last_loss := int(GameManager.latest_harvest_losses.get(str(city_id), 0))
	if last_loss > 0:
		city_stats.text += "\n上季灾情减收 %d 粮" % last_loss
	var picked := GameManager.policy_for(city_id)
	policy.select(picked)
	policy_hint.text = InteriorSystem.POLICY_HINTS[picked]
	if picked != InteriorSystem.AutoPolicy.MANUAL and bridge.get_city_commanders(city_id).is_empty():
		policy_hint.text += "\n当前无驻城武将，调入后可执行。"

func _set_policy(index: int) -> void:
	GameManager.set_policy(city_id, index)
	_refresh("已更新城池方针。")

func _civic_order(order: int) -> void:
	var result := CityManager.exec(order, city_id, GameManager.actor_for_city(city_id))
	var messages := {0: "命令已执行。", 1: "目标或武将不可用。", 2: "武将体力不足。", 3: "本城府库不足。", 4: "已达到上限。"}
	var message: String = messages.get(result, "命令未完成。")
	if result == 0:
		var city: Dictionary = GameManager.bridge.get_city_info(city_id)
		message = CityManager.harvest_text(city) if order == CityManager.OrderCode.GOVERN else CityManager.tax_text(city)
	_refresh(message)

func _open_garrison_desk() -> void:
	if not visible:
		return
	var desk := GarrisonDesk.new()
	desk.initial_scope = batch_scope.selected
	desk.theme = theme
	desk.applied.connect(_refresh)
	desk.tree_exited.connect(_return_from_child_window, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	hide()
	get_parent().add_child(desk)
	var count := CityManager.batch_cities(desk.initial_scope).size()
	UITheme.show_window(desk, Vector2i(850, clampi(240 + 25 * count, 365, 528)))

func _open_transfer() -> void:
	if not visible:
		return
	var desk := SupplyTransfer.new()
	desk.initial_city = city_id
	desk.theme = theme
	desk.transferred.connect(_refresh)
	desk.tree_exited.connect(_return_from_child_window, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	hide()
	get_parent().add_child(desk)
	UITheme.show_window(desk, Vector2i(600, 400))

func _return_from_child_window() -> void:
	if is_inside_tree() and not is_queued_for_deletion():
		show()

func _view_city() -> void:
	if GameManager.owns_city(city_id):
		GameManager.select_city(city_id)
	queue_free()
