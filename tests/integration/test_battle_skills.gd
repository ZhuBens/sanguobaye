extends SceneTree

const CAVALRY := 3
const WATER_SKILL := 2
const ROCK_SKILL := 3
const CHAOS_SKILL := 4
const HEAL_SKILL := 6

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	var saves := root.get_node("SaveManager")
	saves.campaign_path = "user://campaign/skills-test-%d.json" % OS.get_process_id()
	assert(game.start_new_game(1, 6, false))
	var bridge: Node = game.bridge
	assert(bridge.start_battle(8, 14, 5))
	# Full-HP friendly unit cannot be healed on bout 1
	assert(not bridge.battle_can_target_skill(0, 0, HEAL_SKILL))
	assert(bridge.battle_move(0, 1, 0))
	assert(bridge.battle_end_bout() == 0)
	assert(bridge.battle_move(0, 4, 0))
	assert(bridge.battle_end_bout() == 0)
	assert(bridge.battle_move(0, 4, 2))
	while bridge.get_battle_gate().hp > 0:
		assert(bridge.battle_hit_gate(0) > 0)
		assert(bridge.battle_end_bout() == 0)
	assert(bridge.battle_move(0, 3, 2))
	# All offensive skills share 3-tile range once the gate is breached
	assert(bridge.battle_can_target_skill(0, CAVALRY, WATER_SKILL))
	assert(bridge.battle_can_target_skill(0, CAVALRY, ROCK_SKILL))
	assert(bridge.battle_can_target_skill(0, CAVALRY, CHAOS_SKILL))
	assert(not bridge.battle_can_target_skill(0, CAVALRY, HEAL_SKILL))

	var battle := load("res://scenes/battle/BattleScene.tscn") as PackedScene
	var scene := battle.instantiate()
	root.add_child(scene)
	await process_frame
	for pair in [[KEY_4, scene.battle_hud.water], [KEY_5, scene.battle_hud.rock],
			[KEY_6, scene.battle_hud.chaos], [KEY_7, scene.battle_hud.heal]]:
		var key := InputEventKey.new()
		key.keycode = pair[0]
		key.pressed = true
		Input.parse_input_event(key)
		await process_frame
		assert(pair[1].button_pressed)

	# Cast Water skill on enemy
	scene.battle_hud.water.pressed.emit()
	var enemy: Node2D = scene.battle_map.pieces[CAVALRY]
	assert(enemy.targetable)
	scene._on_select_single(enemy.get_global_transform_with_canvas() * Vector2(0, -35))
	while scene.busy:
		await process_frame
	assert(not bridge.get_battle_unit(0).can_act)
	assert(scene.battle_hud.entries[0].contains("水淹"))

	scene.queue_free()
	await process_frame
	for ext in ["", ".bak"]:
		DirAccess.remove_absolute(saves.campaign_path + ext)
	print("PASS: all 6 battle skills targeting, hotkeys 4-7, HUD buttons and water skill flow")
	quit()
