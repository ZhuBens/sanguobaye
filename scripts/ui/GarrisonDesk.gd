extends Window
class_name GarrisonDesk

signal applied(receipt: String)

var initial_scope := CityManager.BatchScope.FRONTLINE
var scope := OptionButton.new()
var target := SpinBox.new()
var rows := Tree.new()
var summary := Label.new()
var confirm := Button.new()
var plans: Array[Dictionary] = []

func _ready() -> void:
	title = "批量补充驻军"
	transient = true
	exclusive = true
	unresizable = true
	close_requested.connect(queue_free)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.command_surface(18))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UITheme.reveal(panel, 0.60, 0.22)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)

	var filter_card := PanelContainer.new()
	filter_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.INK, 12, 7))
	body.add_child(filter_card)
	var filter_stack := VBoxContainer.new()
	filter_stack.add_theme_constant_override("separation", 8)
	filter_card.add_child(filter_stack)

	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 12)
	filter_stack.add_child(filters)
	_label(filters, "补充范围", UITheme.BRASS)
	for caption in CityManager.BATCH_SCOPE_NAMES:
		scope.add_item(caption)
	scope.select(initial_scope)
	scope.custom_minimum_size.y = 36
	filters.add_child(scope)
	_label(filters, "每城驻军目标", UITheme.BRASS)
	target.min_value = 50
	target.max_value = 3000
	target.step = 10
	target.value = GarrisonOrders.DEFAULT_TARGET
	target.suffix = "人"
	target.custom_minimum_size = Vector2(124, 36)
	filters.add_child(target)
	_label(filter_stack, "每城选一名武将，用本城预备兵和马匹补员。已有编队保留兵种，空编武将编为步兵。",
		UITheme.MUTED, true, 13)

	var summary_box := PanelContainer.new()
	summary_box.add_theme_stylebox_override("panel", UITheme.badge_surface(UITheme.BRASS, 12, 6))
	body.add_child(summary_box)
	summary.add_theme_font_size_override("font_size", 14)
	summary_box.add_child(summary)

	var headers := ["城池", "武将与兵种", "驻军变化", "耗马", "结果预览"]
	rows.columns = headers.size()
	rows.hide_root = true
	rows.column_titles_visible = true
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.custom_minimum_size.y = 160
	rows.set_column_expand_ratio(1, 2)
	rows.set_column_expand_ratio(2, 2)
	rows.add_theme_constant_override("v_separation", 7)
	rows.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.BORDER, 6, 7))
	for column in range(headers.size()):
		rows.set_column_title(column, headers[column])
	body.add_child(rows)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	body.add_child(actions)
	var back := Button.new()
	back.text = "返回经营总览"
	back.custom_minimum_size.y = 40
	back.pressed.connect(queue_free)
	actions.add_child(back)
	confirm.text = "按预览补充"
	confirm.custom_minimum_size.y = 40
	confirm.theme_type_variation = &"PrimaryButton"
	confirm.pressed.connect(_apply)
	actions.add_child(confirm)
	scope.item_selected.connect(func(_index: int): _refresh())
	target.value_changed.connect(func(_value: float): _refresh())
	UITheme.polish_buttons(self)
	_refresh()

func _label(parent: Control, caption: String, color: Color, wrap := false, font_size := 14) -> void:
	var label := Label.new()
	label.text = caption
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)

func _refresh() -> void:
	plans = GarrisonOrders.preview(GameManager.bridge, CityManager.batch_cities(scope.selected), int(target.value))
	rows.clear()
	var root := rows.create_item()
	var total_added := 0
	var total_horses := 0
	var eligible := 0
	for plan: Dictionary in plans:
		var line := rows.create_item(root)
		var added := int(plan.added)
		line.set_text(0, plan.name)
		line.set_text(1, "%s · %s" % [plan.officer, BattlePiece.troop_name(plan.type)] if added > 0 else "—")
		line.set_text(2, "%d → %d" % [plan.before, int(plan.before) + added] if added > 0 else str(plan.before))
		line.set_text(3, str(plan.horses))
		line.set_text(4, plan.reason)
		line.set_custom_color(4, UITheme.JADE if added > 0 else UITheme.MUTED)
		total_added += added
		total_horses += int(plan.horses)
		eligible += int(added > 0)
	summary.text = "可补 %d / %d 城    ·    预备兵 −%d    ·    马匹 −%d" % [eligible, plans.size(), total_added, total_horses]
	summary.add_theme_color_override("font_color", UITheme.BRASS if eligible > 0 else UITheme.MUTED)
	confirm.disabled = eligible == 0

func _apply() -> void:
	var shown := plans
	target.apply()
	_refresh()
	if plans != shown:
		summary.text += "  ·  预览已更新，请核对。"
		return
	var cities := 0
	var troops := 0
	var failed := 0
	var bridge := GameManager.bridge
	for plan: Dictionary in plans:
		if int(plan.added) <= 0:
			continue
		if bridge.muster_squad(plan.city, plan.actor, plan.type, plan.strength) == 0:
			cities += 1
			troops += int(plan.added)
		else:
			failed += 1
	if cities > 0:
		GameManager.commit_strategy_action(false, "muster")
		EventBus.story_updated.emit(bridge.get_story_info())
	var receipt := "补充驻军 %d 城，共 %d 人。" % [cities, troops]
	if failed > 0:
		receipt += " %d 城未能按预览执行，已重新核对。" % failed
	_refresh()
	summary.text = receipt
	UITheme.reveal(summary)
	applied.emit(receipt)
