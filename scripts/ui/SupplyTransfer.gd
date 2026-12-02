extends Window
class_name SupplyTransfer

signal transferred(receipt: String)

const CARGO_NAMES := ["金钱", "粮草", "预备兵", "马匹"]
const CARGO_FIELDS := ["money", "food", "mothball_arms", "horses"]

var initial_city := -1
var initial_destination := -1
var initial_cargo := 0
var initial_amount := 1
var return_text := "返回经营总览"
var cargo := OptionButton.new()
var source := OptionButton.new()
var destination := OptionButton.new()
var amount := SpinBox.new()
var squad := OptionButton.new()
var quantity_row: HBoxContainer
var squad_row: HBoxContainer
var send := Button.new()
var preview := Label.new()
var receipt := Label.new()

@onready var bridge := GameManager.bridge

func _ready() -> void:
	title = "物资调拨"
	unresizable = true
	transient = true
	exclusive = true
	close_requested.connect(queue_free)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.command_surface(18))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UITheme.reveal(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.scroll_body(panel).add_child(body)

	var intro_card := PanelContainer.new()
	intro_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.INK, 12, 7))
	body.add_child(intro_card)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 14)
	intro_card.add_child(heading)
	var cart := ArchiveArt.illustration(CityAtlas.model(2), Vector2(68, 56))
	cart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heading.add_child(cart)
	var intro := Label.new()
	intro.text = "物资可沿连通的己方城池即时调拨；已编成部队可移驻相邻己方城池。"
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	intro.add_theme_font_size_override("font_size", 14)
	intro.add_theme_color_override("font_color", UITheme.MUTED)
	heading.add_child(intro)

	var form_card := PanelContainer.new()
	form_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.BORDER, UITheme.CARD, 14, 7))
	body.add_child(form_card)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 10)
	form_card.add_child(form)

	for name_of_cargo in CARGO_NAMES:
		cargo.add_item(name_of_cargo)
	cargo.add_item("已编成部队")
	cargo.select(initial_cargo)
	_add_field(form, "调拨内容", cargo)
	var route := HBoxContainer.new()
	route.add_theme_constant_override("separation", 12)
	form.add_child(route)
	_add_field(route, "出发城", source)
	_add_field(route, "接收城", destination)
	amount.min_value = 1
	amount.max_value = 65535
	amount.step = 1
	quantity_row = _add_field(form, "调拨数量", amount)
	squad_row = _add_field(form, "移驻部队", squad)

	var preview_box := PanelContainer.new()
	preview_box.add_theme_stylebox_override("panel", UITheme.badge_surface(UITheme.JADE, 12, 8))
	body.add_child(preview_box)
	preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview.add_theme_font_size_override("font_size", 14)
	preview.add_theme_color_override("font_color", UITheme.PAPER)
	preview_box.add_child(preview)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	body.add_child(actions)
	var back := Button.new()
	back.text = return_text
	back.custom_minimum_size.y = 40
	back.pressed.connect(queue_free)
	actions.add_child(back)
	send.text = "确认调拨"
	send.custom_minimum_size.y = 40
	send.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	send.theme_type_variation = &"PrimaryButton"
	send.pressed.connect(_transfer)
	actions.add_child(send)
	receipt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	receipt.custom_minimum_size.y = 22
	receipt.add_theme_font_size_override("font_size", 14)
	body.add_child(receipt)

	for city in GameManager.owned_cities():
		source.add_item(bridge.get_city_info(city).name, city)
	if source.item_count > 0:
		source.select(maxi(0, source.get_item_index(initial_city)))
	else:
		source.disabled = true
	source.item_selected.connect(func(_index): _update_destinations())
	destination.item_selected.connect(func(_index): _update_preview())
	cargo.item_selected.connect(func(_index): _update_destinations())
	squad.item_selected.connect(func(_index): _update_preview())
	_update_destinations()
	var index := destination.get_item_index(initial_destination)
	if index >= 0:
		destination.select(index)
		_update_preview()
	amount.value = initial_amount
	UITheme.polish_buttons(self)

func _add_field(parent: Container, caption: String, control: Control) -> HBoxContainer:
	var field := HBoxContainer.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 68
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", UITheme.BRASS)
	field.add_child(label)
	control.custom_minimum_size.y = 38
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_child(control)
	parent.add_child(field)
	return field

func _update_destinations() -> void:
	var moving_squad := cargo.selected == CARGO_FIELDS.size()
	quantity_row.visible = not moving_squad
	squad_row.visible = moving_squad
	var previous := destination.get_selected_id()
	destination.clear()
	if source.selected >= 0:
		var from := source.get_selected_id()
		var destinations: Array = bridge.get_city_neighbors(from) if moving_squad else bridge.get_supply_destinations(from)
		for city: int in destinations:
			if GameManager.owns_city(city):
				var city_name: String = bridge.get_city_info(city).name
				if moving_squad:
					city_name += " · " + StrategicMarchSystem.route_name(bridge.get_route(from, city, -1))
				destination.add_item(city_name, city)
		if moving_squad:
			_update_squads(from)
	destination.disabled = destination.item_count == 0
	if destination.disabled:
		destination.add_item("无连通城池", -1)
	destination.select(maxi(0, destination.get_item_index(previous)))
	_update_preview()

func _update_squads(from: int) -> void:
	var previous := squad.get_selected_id()
	var had_choice := squad.selected >= 0 and not squad.disabled
	squad.clear()
	for id: int in bridge.get_city_commanders(from):
		var person: Dictionary = bridge.get_person_info(id)
		if int(person.arms) > 0:
			squad.add_item("%s · %s %d 人" % [person.name, BattlePiece.troop_name(int(person.arms_type)), person.arms], id)
	squad.disabled = squad.item_count == 0
	if squad.disabled:
		squad.add_item("本城暂无已编成部队")
	squad.select(maxi(0, squad.get_item_index(previous)) if had_choice else 0)

func _update_preview() -> void:
	send.disabled = true
	var moving_squad := cargo.selected == CARGO_FIELDS.size()
	send.text = "确认移驻" if moving_squad else "确认调拨"
	if destination.disabled:
		amount.editable = false
		preview.text = "部队可移驻相邻己方城池。" if moving_squad else "选择能经己方城池连通的两座城。"
		return
	if moving_squad:
		send.disabled = squad.disabled
		if squad.disabled:
			preview.text = "可在出发城整军编队，或选择另一座城。"
		else:
			var route: Dictionary = bridge.get_route(source.get_selected_id(), destination.get_selected_id(), squad.get_selected_id())
			preview.text = StrategicMarchSystem.move_hint(route)
			send.disabled = bool(route.get("already_marched", false))
		return
	var field: String = CARGO_FIELDS[cargo.selected]
	var available := int(bridge.get_city_info(source.get_selected_id())[field])
	var stock := int(bridge.get_city_info(destination.get_selected_id())[field])
	var limit := mini(available, 65535 - stock)
	amount.max_value = maxi(1, limit)
	amount.editable = limit > 0
	send.disabled = limit <= 0
	preview.text = "%s可用 %d    ·    %s库存 %d    ·    最多可调 %d" % [
		source.text, available, destination.text, stock, limit
	]

func _transfer() -> void:
	if send.disabled:
		return
	var from := source.get_selected_id()
	var to := destination.get_selected_id()
	var moving_squad := cargo.selected == CARGO_FIELDS.size()
	var delayed := false
	var result: int
	var delivered: String
	if moving_squad:
		delivered = squad.text
		delayed = int(bridge.get_route(from, to, squad.get_selected_id()).get("months", 0)) > 0
		result = bridge.march_squad(from, to, squad.get_selected_id())
	else:
		amount.apply()
		delivered = "%s %d" % [CARGO_NAMES[cargo.selected], int(amount.value)]
		result = bridge.transfer_supplies(from, to, cargo.selected, int(amount.value))
	if result != 0:
		var errors := {1: "两城之间已无己方路线。", 3: "来源城库存不足。", 4: "接收城库存已达上限。"}
		receipt.text = "这支部队或移驻路线已不可用。" if moving_squad else errors.get(result, "调拨未完成。")
		receipt.add_theme_color_override("font_color", UITheme.RUST)
		_update_destinations()
		return
	if not moving_squad and cargo.selected == CARGO_FIELDS.find("food"):
		GameManager.operations.record_supply(from, to, int(amount.value))
	if moving_squad:
		GameAudio.play_sfx(&"march_order", -4.0)
	if not delayed:
		EventBus.supplies_arrived.emit(from, to)
	GameManager.commit_strategy_action(false, "transfer_%d" % cargo.selected)
	var saved := not GameManager.checkpoint_failed
	EventBus.story_updated.emit(bridge.get_story_info())
	var from_name: String = bridge.get_city_info(from).name
	var to_name: String = bridge.get_city_info(to).name
	if delayed:
		receipt.text = "%s已从%s出发，下次月结抵达%s。" % [delivered, from_name, to_name]
	else:
		receipt.text = "%s已从%s%s到%s。" % [delivered, from_name, "移驻" if moving_squad else "调拨", to_name]
	if not saved:
		receipt.text += " 存档未写入，请用「保存返回」重试。"
	receipt.add_theme_color_override("font_color", UITheme.JADE if saved else UITheme.RUST)
	UITheme.reveal(receipt)
	transferred.emit(receipt.text)
	_update_destinations()
	UITheme.reveal(preview, 0.4, 0.35)
