extends SceneTree

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	var saves := root.get_node("SaveManager")
	saves.campaign_path = "user://campaign/military-dock-test-%d.json" % OS.get_process_id()
	assert(game.start_new_game(1, 6, false))
	game.select_city(8)
	var world := (load("res://scenes/strategic_map/WorldMap.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	var hud := world.get_node("WorldHUD")
	var command := hud.get_node("Interface/Command") as Control
	var dock := hud.get_node("Interface/MilitaryDock") as Control
	hud.get_node("%Muster").pressed.emit()
	await process_frame
	var desk: Window = hud.docked_military
	assert(desk != null and not desk.visible and dock.visible and not command.visible)
	assert(desk.surface.get_parent() == dock)
	assert(desk.surface.get_global_rect() == command.get_global_rect())
	assert(not dock.get_global_rect().intersects(world.atlas.get_global_rect()))
	assert(desk.body.get_combined_minimum_size().x <= desk.body.size.x)

	var bridge: Node = game.bridge
	var reserve: int = bridge.get_city_info(8).mothball_arms
	desk.recruit_count.get_line_edit().text = "50"
	_button(dock, "征募预备兵").pressed.emit()
	assert(bridge.get_city_info(8).mothball_arms > reserve)
	assert(desk.stock_values[1].text == str(bridge.get_city_info(8).mothball_arms))
	var horses: int = bridge.get_city_info(8).horses
	desk.horse_count.get_line_edit().text = "5"
	desk.horse_button.pressed.emit()
	assert(bridge.get_city_info(8).horses == horses + 5)
	desk.troop.select(desk.troop.get_item_index(1))
	desk.strength.value = 110
	desk.strength.get_line_edit().text = "110"
	desk.muster.pressed.emit()
	assert(bridge.get_person_info(desk.actor.get_selected_id()).arms == 110)
	assert(bridge.get_person_info(desk.actor.get_selected_id()).arms_type == 1)

	_button(dock, "返回城池").pressed.emit()
	await process_frame
	assert(hud.docked_military == null and command.visible and not dock.visible)
	hud.get_node("%Muster").pressed.emit()
	game.select_city(3)
	await process_frame
	assert(hud.docked_military == null and command.visible and not dock.visible)
	assert(dock.get_child_count() == 0)

	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(saves.campaign_path + suffix)
	print("PASS: world military dock alignment, recruit, horses, formation, return and changing city")
	quit()

func _button(dock: Control, caption: String) -> Button:
	for child: Button in dock.find_children("*", "Button", true, false):
		if child.text == caption:
			return child
	return null
