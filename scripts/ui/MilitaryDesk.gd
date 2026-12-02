extends Window
class_name MilitaryDesk

signal muster_requested

const ERRORS := {
	1: "城池或武将已不可用。", 2: "体力不足，结算本月后再试。", 3: "本城府库不足。",
	4: "已达上限，或本城预备兵不足。", 6: "本城可用马匹不足。", 7: "本城粮草不足。",
	8: "本队本月已移驻，下次月结后可再移驻。"
}
const TRAINABLE := [1, 2, 0]

var city_id := -1
var target_id := -1
var defending := false
var needs_route_preparation := false
var preferred_actor := -1
var dock_host: Control
var surface: PanelContainer
var body := VBoxContainer.new()
var stock := Label.new()
var stock_values: Array[Label] = []
var status := Label.new()
var actor: OptionButton
var troop: OptionButton
var strength: SpinBox
var plan: Label
var troop_stats: Label
var muster: Button
var refill: Button
var recommend: Button
var recruit_count: SpinBox
var horse_count: SpinBox
var horse_button: Button
var relocation: OptionButton
var march_button: Button
var lead: OptionButton
var support: OptionButton
var goal: Label
var dispatch: Button
var open_muster: Button
var quick_refill: Button
var vs_ours_label: Label
var vs_enemy_label: Label
var vs_odds_badge: Label
var vs_bar: ProgressBar
var tactical_tags: HBoxContainer
var squad_cards: HBoxContainer
var swift_actor := -1

@onready var bridge := GameManager.bridge

func _ready() -> void:
	title = "赤兔奔袭" if swift_actor >= 0 else ("守城编队" if defending else ("整军" if target_id < 0 else "出征编队"))
	unresizable = true
	transient = dock_host == null
	exclusive = dock_host == null
	close_requested.connect(queue_free)

	surface = PanelContainer.new()
	surface.theme = theme
	surface.add_theme_stylebox_override("panel", UITheme.command_surface(13))
	var host: Node = self if dock_host == null else dock_host
	host.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UITheme.reveal(surface)
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 10)
	surface.add_child(shell)
	if target_id < 0:
		_build_muster_header(shell)
	body.add_theme_constant_override("separation", 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.scroll_body(shell).add_child(body)
	if target_id < 0:
		_build_muster()
	else:
		stock.add_theme_font_size_override("font_size", 19)
		stock.add_theme_color_override("font_color", UITheme.BRASS)
		stock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(stock)
		body.add_child(HSeparator.new())
		_build_dispatch()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.visible = false
	shell.add_child(status)
	UITheme.polish_buttons(surface)
	_refresh()

func _exit_tree() -> void:
	if is_instance_valid(dock_host) and is_instance_valid(surface):
		surface.queue_free()

func _row(parent: Control = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	if parent == null:
		body.add_child(row)
	else:
		parent.add_child(row)
	return row

func _caption(parent: Control, label: String, width := 62) -> void:
	var caption := Label.new()
	caption.text = label
	caption.custom_minimum_size.x = width
	parent.add_child(caption)

func _spin(parent: Control, input: SpinBox, minimum: int, initial: int) -> void:
	input.min_value = minimum
	input.max_value = 65535
	input.step = 1
	input.value = initial
	input.custom_minimum_size.x = 78
	parent.add_child(input)

func _button(parent: Control, button: Button, label: String, action: Callable) -> void:
	button.text = label
	button.custom_minimum_size.y = 36
	parent.add_child(button)
	button.pressed.connect(action)

func _option(parent: Control, option: OptionButton) -> void:
	option.fit_to_longest_item = false
	option.custom_minimum_size.y = 36
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(option)

func _build_muster_header(parent: VBoxContainer) -> void:
	var row := _row(parent)
	var art := TextureRect.new()
	var city: Dictionary = bridge.get_city_info(city_id)
	art.texture = CityAtlas.art_for(CityAtlas.profile_for(str(city.get("name", ""))))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(79, 58)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(titles)
	var caption := Label.new()
	caption.text = "整军"
	caption.add_theme_color_override("font_color", UITheme.BRASS)
	titles.add_child(caption)
	stock.add_theme_font_size_override("font_size", 29)
	titles.add_child(stock)
	if dock_host != null:
		var back := Button.new()
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_button(row, back, "返回城池", queue_free)

	var resources := _row(parent)
	for resource_title in ["府库", "预备兵", "可用马匹"]:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.surface(Color("#141b26"), UITheme.BORDER, 7, 3))
		resources.add_child(card)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 1)
		card.add_child(column)
		var label := Label.new()
		label.text = resource_title
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", UITheme.MUTED)
		column.add_child(label)
		var value := Label.new()
		value.add_theme_font_size_override("font_size", 21)
		column.add_child(value)
		stock_values.append(value)

func _section(heading: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM.darkened(0.28), UITheme.INK, 11, 7))
	body.add_child(card)
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 8)
	card.add_child(section)
	UITheme.make_section_heading(section, heading, UITheme.BRASS, 15)
	return section

func _build_muster() -> void:
	actor = OptionButton.new()
	troop = OptionButton.new()
	strength = SpinBox.new()
	plan = Label.new()
	troop_stats = Label.new()
	muster = Button.new()
	refill = Button.new()
	recommend = Button.new()
	recruit_count = SpinBox.new()
	horse_count = SpinBox.new()
	horse_button = Button.new()
	relocation = OptionButton.new()
	march_button = Button.new()
	var supplies_card := _section("募集与采购")
	var supplies := _row(supplies_card)
	_caption(supplies, "征募人数")
	_spin(supplies, recruit_count, 1, 300)
	var recruit := Button.new()
	recruit.tooltip_text = "新兵进入本城预备兵库，可在下方编入部队。"
	recruit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(supplies, recruit, "征募预备兵", _recruit)
	supplies = _row(supplies_card)
	_caption(supplies, "采购马匹")
	_spin(supplies, horse_count, 1, 30)
	horse_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(supplies, horse_button, "", _buy_horses)
	horse_count.value_changed.connect(func(_value): _update_horse_price())
	var formation := _section("武将编队")
	var selection := _row(formation)
	_caption(selection, "武将", 39)
	_option(selection, actor)
	actor.item_selected.connect(func(_index): _select_actor())
	selection = _row(formation)
	_caption(selection, "兵种", 39)
	_option(selection, troop)
	_caption(selection, "兵力", 39)
	_spin(selection, strength, 0, 100)
	strength.value_changed.connect(func(_value): _muster_preview())
	troop.item_selected.connect(func(_index): _muster_preview())
	troop_stats.add_theme_color_override("font_color", UITheme.BRASS)
	troop_stats.mouse_filter = Control.MOUSE_FILTER_PASS
	troop_stats.tooltip_text = "兵种攻防以 100% 为基准。平地走一格消耗 1 点移动力。"
	troop_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	troop_stats.add_theme_font_size_override("font_size", 13)
	formation.add_child(troop_stats)
	plan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	plan.custom_minimum_size.y = 32
	plan.add_theme_font_size_override("font_size", 14)
	formation.add_child(plan)

	var actions := _row(formation)
	for button in [muster, refill, recommend]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 14)
	_button(actions, muster, "应用编队", _apply_muster)
	muster.theme_type_variation = &"PrimaryButton"
	_button(actions, refill, "补到出战前", _refill)
	recommend.tooltip_text = "为两位本城武将配置推荐的步兵和弓兵编队。"
	_button(actions, recommend, "推荐步弓", _recommend)

	var move := _row(_section("部队移驻"))
	_option(move, relocation)
	relocation.item_selected.connect(func(_index): _march_preview())
	_button(move, march_button, "移驻相邻城", _march)

func _build_dispatch() -> void:
	lead = OptionButton.new()
	support = OptionButton.new()
	goal = Label.new()
	dispatch = Button.new()
	open_muster = Button.new()
	quick_refill = Button.new()

	var intel_card := PanelContainer.new()
	intel_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.INK, 10, 3))
	body.add_child(intel_card)
	var intel_box := VBoxContainer.new()
	intel_box.add_theme_constant_override("separation", 6)
	intel_card.add_child(intel_box)
	var vs_row := _row(intel_box)
	vs_ours_label = Label.new()
	vs_ours_label.add_theme_font_size_override("font_size", 15)
	vs_ours_label.add_theme_color_override("font_color", UITheme.JADE)
	vs_ours_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vs_row.add_child(vs_ours_label)
	vs_odds_badge = Label.new()
	vs_odds_badge.add_theme_font_size_override("font_size", 14)
	vs_odds_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs_row.add_child(vs_odds_badge)
	vs_enemy_label = Label.new()
	vs_enemy_label.add_theme_font_size_override("font_size", 15)
	vs_enemy_label.add_theme_color_override("font_color", UITheme.RUST)
	vs_enemy_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vs_enemy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vs_row.add_child(vs_enemy_label)
	vs_bar = ProgressBar.new()
	vs_bar.custom_minimum_size.y = 8
	vs_bar.show_percentage = false
	vs_bar.add_theme_stylebox_override("background", UITheme.surface(UITheme.RUST.darkened(0.25), UITheme.BORDER, 0, 2))
	vs_bar.add_theme_stylebox_override("fill", UITheme.surface(UITheme.JADE, UITheme.JADE.lightened(0.2), 0, 2))
	intel_box.add_child(vs_bar)
	tactical_tags = HBoxContainer.new()
	tactical_tags.add_theme_constant_override("separation", 6)
	intel_box.add_child(tactical_tags)

	squad_cards = HBoxContainer.new()
	squad_cards.add_theme_constant_override("separation", 8)
	body.add_child(squad_cards)

	var row := _row()
	_caption(row, "首发部队")
	_option(row, lead)
	lead.item_selected.connect(func(_index): _fill_support())
	row = _row()
	_caption(row, "第二部队")
	_option(row, support)
	support.item_selected.connect(func(_index): _dispatch_preview())
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal.custom_minimum_size.y = 54
	goal.add_theme_font_size_override("font_size", 14)
	body.add_child(goal)
	var actions := _row()
	quick_refill.tooltip_text = "使用本城预备兵与马匹，一键为出战武将补满兵力"
	_button(actions, quick_refill, "一键补满兵力", _quick_refill_dispatch)
	_button(actions, open_muster, "前往整军", func():
		hide()
		queue_free()
		muster_requested.emit()
	)
	dispatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(actions, dispatch, "迎战" if defending else "确认出征", _send)
	dispatch.theme_type_variation = &"PrimaryButton"

func _refresh() -> void:
	var city: Dictionary = bridge.get_city_info(city_id)
	var local: Array = bridge.get_city_commanders(city_id)
	if target_id >= 0:
		stock.text = "%s    府库 %d    待编预备兵 %d    可用马匹 %d" % [city.name, city.money, city.mothball_arms, city.horses]
		_fill_dispatch(local)
		return
	stock.text = city.name
	for i in range(stock_values.size()):
		UITheme.set_value(stock_values[i], str(city[["money", "mothball_arms", "horses"][i]]), not stock_values[i].text.is_empty())

	var previous := actor.get_selected_id() if actor.item_count else preferred_actor
	actor.clear()
	for id: int in local:
		var person: Dictionary = bridge.get_person_info(id)
		actor.add_item("%s    %s %d / %d" % [
			person.name, BattlePiece.troop_name(int(person.arms_type)), person.arms, person.max_arms
		], id)
	actor.disabled = local.is_empty()
	if local.is_empty():
		actor.add_item("本城暂无武将，可从相邻城移驻")
	else:
		actor.select(maxi(0, actor.get_item_index(previous)))
	relocation.clear()
	for id: int in bridge.get_city_neighbors(city_id):
		if GameManager.owns_city(id):
			relocation.add_item("%s · %s" % [bridge.get_city_info(id).name,
				StrategicMarchSystem.route_name(bridge.get_route(city_id, id, -1))], id)
	relocation.disabled = relocation.item_count == 0
	if relocation.disabled:
		relocation.add_item("无相邻己方城池")
	march_button.disabled = relocation.disabled or local.is_empty()
	recommend.disabled = local.size() < 2
	_update_horse_price()
	_select_actor()

func _select_actor() -> void:
	troop.clear()
	for type in TRAINABLE:
		troop.add_item(BattlePiece.troop_name(type), type)
	if bridge.can_train_naval(city_id):
		troop.add_item(BattlePiece.troop_name(3), 3)
	var person := _person()
	troop.disabled = person.is_empty()
	strength.editable = not person.is_empty()
	if not person.is_empty():
		var type := int(person.arms_type)
		if troop.get_item_index(type) < 0:
			troop.add_item(BattlePiece.troop_name(type), type)
		troop.select(troop.get_item_index(type))
		strength.set_value_no_signal(int(person.arms))
	else:
		strength.set_value_no_signal(0)
	_muster_preview()
	_march_preview()

func _person() -> Dictionary:
	return {} if actor.disabled else bridge.get_person_info(actor.get_selected_id())

func _update_horse_price() -> void:
	var cost := int(horse_count.value) * int(bridge.get_horse_price())
	horse_button.text = "买马 · %d 金" % cost
	horse_button.disabled = cost > int(bridge.get_city_info(city_id).money)

func _muster_preview() -> void:
	var person := _person()
	muster.disabled = person.is_empty()
	refill.disabled = true
	if person.is_empty():
		troop_stats.text = ""
		plan.text = "从相邻城移驻武将后，即可为本城编队。"
		return
	var city: Dictionary = bridge.get_city_info(city_id)
	troop_stats.text = _troop_profile(troop.get_selected_id())
	actor.tooltip_text = UITheme.person_attributes(person)
	var count := int(strength.value)
	var delta := count - int(person.arms)
	var horse_delta := (count if ArmyManager.uses_horses(troop.get_selected_id()) else 0) \
		- (int(person.arms) if ArmyManager.uses_horses(int(person.arms_type)) else 0)
	var shortages: PackedStringArray = []
	if delta > int(city.mothball_arms):
		shortages.append("缺预备兵 %d" % (delta - int(city.mothball_arms)))
	if horse_delta > int(city.horses):
		shortages.append("缺马 %d" % (horse_delta - int(city.horses)))
	if delta > 0 and count > int(person.max_arms):
		shortages.append("超出统兵上限")
	plan.text = "编成 %s %d 人    库存变化：预备兵 %+d，马匹 %+d" % [
		BattlePiece.troop_name(troop.get_selected_id()), count, -delta, -horse_delta
	]
	if not shortages.is_empty():
		plan.text += "\n" + " · ".join(shortages)
	muster.disabled = not shortages.is_empty() or (delta == 0 and troop.get_selected_id() == int(person.arms_type))
	var saved: Dictionary = ArmyManager.replenishment_targets.get(str(actor.get_selected_id()), {})
	refill.disabled = saved.is_empty() or int(saved.strength) <= int(person.arms) \
		or int(saved.type) != int(person.arms_type)
	if not refill.disabled:
		refill.tooltip_text = "按出战前的 %d 人补充，资源不足时补到本城能承担的上限。" % int(saved.strength)

func _recruit() -> void:
	recruit_count.apply()
	var requested := int(recruit_count.value)
	var receipt := CityManager.recruit(city_id, GameManager.actor_for_city(city_id), requested)
	var message := "实招 %d 名待编预备兵，花费 %d 金。" % [receipt.people, receipt.gold]
	if int(receipt.people) < requested:
		message += " 本次申请 %d 人。" % requested
	var city: Dictionary = bridge.get_city_info(city_id)
	message += "\n%s现有待编预备兵 %d 名" % [city.name, city.mothball_arms]
	if int(receipt.reserve_reward) > 0:
		message += "（含本次章节奖励 %d 名）" % int(receipt.reserve_reward)
	message += "。"
	if int(receipt.code) == 0:
		GameAudio.play_sfx(&"recruit_march", -5.0)
	_status(int(receipt.code), message, false)

func _buy_horses() -> void:
	horse_count.apply()
	var code: int = bridge.buy_horses(city_id, int(horse_count.value))
	if code == 0:
		GameAudio.play_sfx(&"coin_clink", -4.0)
	_status(code, "购入 %d 匹马。" % int(horse_count.value), true, "", "buy_horses")

func _apply_muster() -> void:
	strength.apply()
	var leader := actor.get_selected_id()
	var type := troop.get_selected_id()
	var count := int(strength.value)
	var person := _person()
	var message := "%s已编成%s %d 人。" % [person.get("name", ""), BattlePiece.troop_name(type), count] \
		if count > 0 else "%s的部队已解编，士兵回到预备兵库。" % person.get("name", "")
	_status(bridge.muster_squad(city_id, leader, type, count), message)

func _refill() -> void:
	var id := actor.get_selected_id()
	var person := _person()
	var saved: Dictionary = ArmyManager.replenishment_targets.get(str(id), {})
	if person.is_empty() or saved.is_empty() or int(saved.type) != int(person.arms_type):
		return
	var city: Dictionary = bridge.get_city_info(city_id)
	var can_add := mini(int(city.mothball_arms), int(person.max_arms) - int(person.arms))
	if ArmyManager.uses_horses(int(person.arms_type)):
		can_add = mini(can_add, int(city.horses))
	var added := mini(can_add, int(saved.strength) - int(person.arms))
	if added <= 0:
		var missing := "本城没有可用马匹。" if ArmyManager.uses_horses(int(person.arms_type)) and int(city.horses) == 0 \
			else "本城没有可用预备兵，或部队已达统兵上限。"
		_status(4, missing, false, missing)
		return
	var total := int(person.arms) + added
	var result: int = bridge.muster_squad(city_id, id, int(person.arms_type), total)
	_status(result, "%s补充%s %d 人 · 当前 %d / %d，需补 %d 人。" % [
		person.name, BattlePiece.troop_name(int(person.arms_type)), added, total, saved.strength, int(saved.strength) - total
	])

func _recommend() -> void:
	var local: Array = bridge.get_city_commanders(city_id)
	if local.size() < 2:
		return
	var first := GameManager.actor_for_city(city_id)
	if first not in local:
		first = int(local[0])
	var second := -1
	for id: int in local:
		if id != first and (second < 0 or int(bridge.get_person_info(id).arms_type) == 2):
			second = id
			if int(bridge.get_person_info(id).arms_type) == 2:
				break

	var first_result := _train_recommendation(first, 1, 350)
	if first_result != 0:
		_status(first_result, "")
		return
	var second_result := _train_recommendation(second, 2, 150)
	var infantry: Dictionary = bridge.get_person_info(first)
	var infantry_text := "%s带步兵 %d 人" % [infantry.name, infantry.arms]
	if second_result != 0:
		_status(0, infantry_text + "。弓兵编队未完成。" + ERRORS.get(second_result, ""))
		return
	var archers: Dictionary = bridge.get_person_info(second)
	_status(0, "%s，%s带弓兵 %d 人。" % [infantry_text, archers.name, archers.arms])

func _train_recommendation(id: int, type: int, aim: int) -> int:
	var person: Dictionary = bridge.get_person_info(id)
	var city: Dictionary = bridge.get_city_info(city_id)
	var current := int(person.arms)
	var reserve := int(city.mothball_arms)
	var total := current + mini(reserve, maxi(0, mini(aim, int(person.max_arms)) - current))
	if total == 0:
		return 4
	return bridge.muster_squad(city_id, id, type, total)

func _march() -> void:
	var destination := relocation.get_selected_id()
	var actor_id := actor.get_selected_id()
	var route: Dictionary = bridge.get_route(city_id, destination, actor_id)
	var message := "部队已出发，下次月结抵达。" if int(route.get("months", 0)) > 0 else "部队已移驻。"
	var result: int = bridge.march_squad(city_id, destination, actor_id)
	if result == 0:
		GameAudio.play_sfx(&"march_order", -4.0)
		if int(route.get("months", 0)) == 0:
			EventBus.supplies_arrived.emit(city_id, destination)
	_status(result, message, true, "", "march")

func _march_preview() -> void:
	march_button.disabled = relocation.disabled or actor.disabled
	if march_button.disabled:
		march_button.tooltip_text = ""
		return
	var route: Dictionary = bridge.get_route(city_id, relocation.get_selected_id(), actor.get_selected_id())
	march_button.tooltip_text = StrategicMarchSystem.move_hint(route)
	if bool(route.get("already_marched", false)):
		march_button.disabled = true
		march_button.text = "本月已移驻"
		return
	march_button.text = "安排移驻" if int(route.get("months", 0)) > 0 else "移驻相邻城"

func _status(result: int, message: String, persist := true, failure := "", activity := "muster") -> void:
	status.show()
	status.text = message if result == 0 else (failure if not failure.is_empty() else ERRORS.get(result, "指令未完成。"))
	status.add_theme_color_override("font_color", UITheme.JADE if result == 0 else UITheme.RUST)
	UITheme.reveal(status)
	if result == 0 and persist:
		GameManager.commit_strategy_action(false, activity)
		EventBus.story_updated.emit(bridge.get_story_info())
	_refresh()

func _fill_dispatch(local: Array) -> void:
	lead.clear()
	var first_melee := -1
	var first_ready_melee := -1
	for id: int in local:
		var person: Dictionary = bridge.get_person_info(id)
		if int(person.arms) == 0 or (swift_actor >= 0 and id != swift_actor):
			continue
		var label := "%s    %s %d 人" % [person.name, BattlePiece.troop_name(int(person.arms_type)), person.arms]
		if bool(person.has_red_hare):
			label += " · 赤兔马"
		var deployed := not defending and bool(bridge.get_sortie_status(id).deployed)
		if deployed:
			label += " · 本月已出征"
		lead.add_item(label, id)
		if first_melee < 0 and int(person.arms_type) != 2:
			first_melee = id
		if first_ready_melee < 0 and not deployed and int(person.arms_type) != 2:
			first_ready_melee = id
	lead.disabled = lead.item_count == 0
	if not lead.disabled:
		var preferred := maxi(0, lead.get_item_index(preferred_actor))
		var preferred_id := lead.get_item_id(preferred)
		if not defending and first_ready_melee >= 0 and (int(bridge.get_person_info(preferred_id).arms_type) == 2
				or bool(bridge.get_sortie_status(preferred_id).deployed)):
			preferred = lead.get_item_index(first_ready_melee)
		lead.select(preferred)
	open_muster.visible = lead.disabled if defending else first_melee < 0
	_fill_support(true)

func _fill_support(initial := false) -> void:
	var previous := support.get_selected_id() if support.selected > 0 else -1
	support.clear()
	support.add_item("不带第二队")
	var captain := lead.get_selected_id()
	var captain_is_archer := not lead.disabled and int(bridge.get_person_info(captain).arms_type) == 2
	var suggestion := 0
	var retained := 0
	for index in range(lead.item_count):
		var id := lead.get_item_id(index)
		if id == captain:
			continue
		support.add_item(lead.get_item_text(index), id)
		var option := support.item_count - 1
		var is_archer := int(bridge.get_person_info(id).arms_type) == 2
		if id == previous:
			retained = option
		if suggestion == 0 and (defending or not bool(bridge.get_sortie_status(id).deployed)) and (
				defending or (captain_is_archer and not is_archer) or
				(initial and GameManager.tutorial.enabled and is_archer)):
			suggestion = option
	support.select(retained if retained > 0 else suggestion)
	support.disabled = support.item_count == 1
	_dispatch_preview()

func _chosen() -> Array[int]:
	var roster: Array[int] = []
	if lead.selected >= 0:
		roster.append(lead.get_selected_id())
	if support.selected > 0:
		roster.append(support.get_selected_id())
	return roster

func _dispatch_preview() -> void:
	var roster := _chosen()
	var city: Dictionary = bridge.get_city_info(city_id)
	var target: Dictionary = bridge.get_city_info(target_id)
	var total := 0
	var can_breach := false
	var route: Dictionary = bridge.get_route(city_id, target_id, -1)
	var swift: Dictionary = bridge.get_red_hare_route(city_id, target_id, swift_actor) if swift_actor >= 0 else {}
	var needs_time := false
	var resting := PackedStringArray()
	var company_profiles: PackedStringArray = []
	for id in roster:
		needs_time = needs_time or int(bridge.get_route(city_id, target_id, id).get("months", 0)) > 0
		total += int(bridge.battle_supply(id))
		var person: Dictionary = bridge.get_person_info(id)
		if not defending and bool(bridge.get_sortie_status(id).deployed):
			resting.append(person.name)
		var type := int(person.arms_type)
		can_breach = can_breach or type != 2
		company_profiles.append("%s · %s    %s" % [person.name, BattlePiece.troop_name(type), _troop_profile(type)])
	if defending:
		var threat := GameManager.pending_invasion
		var troops := int(threat.get("troops", 0))
		goal.text = "%s来袭 · 预警兵力约 %d 人" % [target.name, troops]
		if roster.is_empty():
			goal.text += "\n本城目前没有已编部队。可以先整军，或确认失守。"
			dispatch.text = "确认失守"
		else:
			goal.text += "\n击退敌军，或撑到守城回合结束。\n" + "\n".join(company_profiles)
			dispatch.text = "确认迎战"
		dispatch.disabled = not GameManager.invasion_due()
		_update_dispatch_visuals(roster, city, target, true, false, false, 0, {})
		return
	var prepare := swift_actor < 0 and needs_time and not bool(route.get("ready", false))
	needs_route_preparation = prepare
	var preparing := prepare and bool(route.get("preparing", false))
	var prep_food := int(route.get("prep_food", 0))
	var sortie: Dictionary = bridge.get_sortie_status()
	var limited := int(sortie.limit) > 0
	var monthly_limit_reached := limited and int(sortie.remaining) == 0
	var swift_blocked := swift_actor >= 0 and (swift.is_empty() or bool(swift.get("used", false)))
	total += int(swift.get("extra_food", 0))
	var reason := ""
	if roster.is_empty():
		reason = "先到整军面板给本城武将配兵。"
	elif roster.size() == 2 and roster[0] == roster[1]:
		reason = "请选择两位不同的武将。"
	elif not can_breach:
		reason = "当前只选了弓兵。攻城需要一队步兵、骑兵或其他近战部队。"
	elif preparing:
		reason = "正在备路，下次月结后可出征。"
	elif prepare:
		reason = "此编队需准备一月。现在可用 %d 粮安排通行。" % prep_food
	elif monthly_limit_reached:
		reason = "本月名额已用完。下次月结后恢复出征。"
	elif swift_blocked:
		reason = "本月已发动奔袭，下次月结后恢复。" if bool(swift.get("used", false)) else "奔袭路线已不可用。"
	elif not resting.is_empty():
		reason = "%s本月已出征，请换一队或等到下月。" % "、".join(resting)
	elif total > int(city.food):
		reason = "缺粮 %d，请先补给。" % (total - int(city.food))
	else:
		reason = "战后按各队损失补员。"
	var route_label := StrategicMarchSystem.route_name(route)
	if not swift.is_empty():
		var city_names := PackedStringArray()
		for id: int in swift.path:
			city_names.append(bridge.get_city_info(id).name)
		route_label = "赤兔奔袭 · %s（额外耗粮 %d）" % [" → ".join(city_names), swift.extra_food]
	goal.text = "目标 %s · %s\n出征耗粮 %d / 存粮 %d\n" % [target.name, route_label, total, city.food]
	if limited:
		goal.text += "本月剩余出征 %d / %d    " % [sortie.remaining, sortie.limit]
	goal.text += reason
	if not company_profiles.is_empty():
		goal.text += "\n" + "\n".join(company_profiles)
	dispatch.text = "确认奔袭" if swift_actor >= 0 else ("备路中" if preparing else ("安排备路" if prepare else "确认出征"))
	dispatch.disabled = roster.is_empty() or not can_breach or preparing \
		or (prep_food if prepare else total) > int(city.food) \
		or swift_blocked or (not prepare and (monthly_limit_reached or not resting.is_empty())) \
		or (roster.size() == 2 and roster[0] == roster[1])
	_update_dispatch_visuals(roster, city, target, can_breach, prepare, preparing, total, swift)

func _update_dispatch_visuals(roster: Array[int], city: Dictionary, target: Dictionary, can_breach: bool, prepare: bool, preparing: bool, food_cost: int, swift: Dictionary) -> void:
	if vs_bar == null:
		return
	var our_arms := 0
	var can_refill := false
	var reserve := int(city.get("mothball_arms", 0))
	var horses := int(city.get("horses", 0))
	for id in roster:
		var p: Dictionary = bridge.get_person_info(id)
		our_arms += int(p.get("arms", 0))
		var need := int(p.get("max_arms", 0)) - int(p.get("arms", 0))
		var needs_horse := ArmyManager.uses_horses(int(p.get("arms_type", 1)))
		if need > 0 and reserve > 0 and (not needs_horse or horses > 0):
			can_refill = true
	if roster.is_empty() and reserve > 0 and not bridge.get_city_commanders(city_id).is_empty():
		can_refill = true
	quick_refill.disabled = not can_refill
	quick_refill.visible = not defending or can_refill

	var enemy_arms := int(GameManager.pending_invasion.get("troops", 0)) if defending else CampaignOperations.garrison(bridge, target_id)
	if not defending and enemy_arms == 0 and int(target.get("belong", 0)) > 0:
		enemy_arms = 200
	vs_ours_label.text = "我军 %d" % our_arms
	vs_enemy_label.text = "%s %d" % ["来袭" if defending else "守军", enemy_arms]
	var total_arms := maxi(1, our_arms + enemy_arms)
	vs_bar.max_value = total_arms
	vs_bar.value = our_arms
	var ratio := float(our_arms) / maxf(1.0, float(maxi(1, enemy_arms)))
	if our_arms == 0:
		vs_odds_badge.text = "未编队"
		vs_odds_badge.add_theme_color_override("font_color", UITheme.MUTED)
	elif enemy_arms == 0 or ratio >= 1.35:
		vs_odds_badge.text = "★ 稳操胜券"
		vs_odds_badge.add_theme_color_override("font_color", UITheme.JADE)
	elif ratio >= 0.95:
		vs_odds_badge.text = "▲ 势均力敌"
		vs_odds_badge.add_theme_color_override("font_color", UITheme.BRASS)
	else:
		vs_odds_badge.text = "! 攻坚苦战"
		vs_odds_badge.add_theme_color_override("font_color", UITheme.RUST)

	for child in tactical_tags.get_children():
		child.queue_free()
	var chips: Array = []
	if not defending:
		chips.append(["可破门" if can_breach else "缺近战破门", UITheme.JADE if can_breach else UITheme.RUST])
		chips.append(["粮草充足" if food_cost <= int(city.food) else "缺粮预警", UITheme.JADE if food_cost <= int(city.food) else UITheme.RUST])
		if not swift.is_empty():
			chips.append(["赤兔奔袭", UITheme.BRASS])
		elif preparing:
			chips.append(["备路中", UITheme.BRASS])
		elif prepare:
			chips.append(["需备路一月", UITheme.BRASS])
		else:
			chips.append(["路线畅通", UITheme.JADE])
	else:
		chips.append(["守城迎敌", UITheme.BRASS])
	for item in chips:
		var badge := PanelContainer.new()
		badge.add_theme_stylebox_override("panel", UITheme.badge_surface(item[1], 8, 2))
		var lbl := Label.new()
		lbl.text = item[0]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", item[1])
		badge.add_child(lbl)
		tactical_tags.add_child(badge)

	for child in squad_cards.get_children():
		child.queue_free()
	if roster.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_card.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.BORDER, 8, 3))
		var empty_lbl := Label.new()
		empty_lbl.text = "当前无已配兵部队 · 可点击下方「一键补满兵力」快速编组"
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_lbl.add_theme_color_override("font_color", UITheme.MUTED)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_card.add_child(empty_lbl)
		squad_cards.add_child(empty_card)
		return
	for idx in range(roster.size()):
		var p: Dictionary = bridge.get_person_info(roster[idx])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.JADE if idx == 0 else UITheme.BRASS, UITheme.INK, 8, 3))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		var avatar := TextureRect.new()
		avatar.custom_minimum_size = Vector2(46, 52)
		avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		avatar.texture = BattlePiece.art_for(p)
		row.add_child(avatar)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		var title_lbl := Label.new()
		title_lbl.text = "%s · %s" % [p.get("name", ""), BattlePiece.troop_name(int(p.get("arms_type", 1)))]
		title_lbl.add_theme_font_size_override("font_size", 14)
		title_lbl.add_theme_color_override("font_color", UITheme.PAPER)
		col.add_child(title_lbl)
		var sub_lbl := Label.new()
		sub_lbl.text = "兵力 %d / %d · 武 %d" % [int(p.get("arms", 0)), int(p.get("max_arms", 0)), int(p.get("force", 0))]
		sub_lbl.add_theme_font_size_override("font_size", 12)
		sub_lbl.add_theme_color_override("font_color", UITheme.MUTED)
		col.add_child(sub_lbl)
		var bar := ProgressBar.new()
		bar.custom_minimum_size.y = 5
		bar.show_percentage = false
		bar.max_value = maxi(1, int(p.get("max_arms", 1)))
		bar.value = int(p.get("arms", 0))
		col.add_child(bar)
		row.add_child(col)
		squad_cards.add_child(card)

func _quick_refill_dispatch() -> void:
	var city: Dictionary = bridge.get_city_info(city_id)
	var reserve := int(city.get("mothball_arms", 0))
	var horses := int(city.get("horses", 0))
	if reserve <= 0:
		_status(4, "", false, "本城暂无预备兵可补充。")
		return
	var roster := _chosen()
	if roster.is_empty():
		var local: Array = bridge.get_city_commanders(city_id)
		var added_any := 0
		for i in range(mini(2, local.size())):
			var id := int(local[i])
			var p: Dictionary = bridge.get_person_info(id)
			var type := 1 if i == 0 else 2
			var take := mini(reserve, int(p.get("max_arms", 0)))
			if take > 0 and bridge.muster_squad(city_id, id, type, take) == 0:
				reserve -= take
				added_any += take
		if added_any > 0:
			GameAudio.play_sfx(&"recruit_march", -5.0)
			_status(0, "已一键编组 %d 名士兵。" % added_any)
		else:
			_status(4, "", false, "未能自动编组，请前往整军面板调整。")
		return
	var total_added := 0
	for id in roster:
		var p: Dictionary = bridge.get_person_info(id)
		var type := int(p.get("arms_type", 1))
		var cur := int(p.get("arms", 0))
		var cap := int(p.get("max_arms", 0))
		var can_add := mini(reserve, maxi(0, cap - cur))
		if ArmyManager.uses_horses(type):
			can_add = mini(can_add, horses)
		if can_add > 0 and bridge.muster_squad(city_id, id, type, cur + can_add) == 0:
			reserve -= can_add
			if ArmyManager.uses_horses(type):
				horses -= can_add
			total_added += can_add
	if total_added > 0:
		GameAudio.play_sfx(&"recruit_march", -5.0)
		_status(0, "已一键为出战部队补充 %d 名士兵。" % total_added)
	else:
		_status(4, "", false, "出战部队已满编，或预备兵/马匹不足。")

func _troop_profile(type: int) -> String:
	var profile: Dictionary = bridge.get_troop_profile(type)
	if profile.is_empty():
		return ""
	return "基础攻 %d%%    基础防 %d%%    移动 %d 点    射程 %s" % [
		profile.attack_index, profile.defense_index, profile.move,
		"贴邻" if int(profile.attack_range) == 1 else "%d 格" % int(profile.attack_range)
	]

func _send() -> void:
	var roster := _chosen()
	if defending:
		if not dispatch.disabled and ArmyManager.respond_to_invasion(roster):
			queue_free()
		else:
			_status(1, "", false, "无法守城。请确认敌情和驻城部队。")
		return
	if not dispatch.disabled and needs_route_preparation:
		_status(bridge.prepare_route(city_id, target_id), "已安排备路，下次月结后可出征。", true, "", "prepare_route")
		return
	if not dispatch.disabled and CityManager.launch_attack(city_id, roster[0], target_id, roster):
		queue_free()
	else:
		_status(1, "", false, "无法出征，请检查队伍、粮草和出征目标。")
