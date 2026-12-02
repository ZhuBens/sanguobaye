extends SceneTree

const CAVALRY := 3
const HOLD_SKILL := 5

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	var saves := root.get_node("SaveManager")
	saves.campaign_path = "user://campaign/hold-test-%d.json" % OS.get_process_id()
	assert(game.start_new_game(1, 6, false))
	var bridge: Node = game.bridge
	assert(bridge.start_battle(8, 14, 5))
	assert(bridge.battle_move(0, 1, 0))
	assert(bridge.battle_end_bout() == 0)
	assert(bridge.battle_move(0, 4, 0))
	assert(bridge.battle_end_bout() == 0)
	assert(bridge.battle_move(0, 4, 2))
	assert(not bridge.battle_can_target_skill(0, CAVALRY, HOLD_SKILL))
	while bridge.get_battle_gate().hp > 0:
		assert(bridge.battle_hit_gate(0) > 0)
		assert(bridge.battle_end_bout() == 0)
	assert(bridge.battle_move(0, 3, 2))
	assert(not bridge.battle_can_target(0, CAVALRY, false))
	assert(bridge.battle_can_target_skill(0, CAVALRY, HOLD_SKILL))
	var before: Dictionary = bridge.get_battle_unit(CAVALRY)

	game.battle_ui = {"fire": true}
	var battle := load("res://scenes/battle/BattleScene.tscn") as PackedScene
	var scene := battle.instantiate()
	root.add_child(scene)
	await process_frame
	assert(scene.battle_hud.fire.button_pressed)
	var key := InputEventKey.new()
	key.keycode = KEY_3
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	assert(scene.battle_hud.hold.button_pressed)
	scene.battle_hud.melee.pressed.emit()
	scene.battle_hud.hold.pressed.emit()
	assert(scene.battle_hud.hold.button_pressed)
	var enemy: Node2D = scene.battle_map.pieces[CAVALRY]
	assert(enemy.targetable)
	scene._on_select_single(enemy.get_global_transform_with_canvas() * Vector2(0, -35))
	assert(scene.busy)
	while scene.busy:
		await process_frame
	var held: Dictionary = bridge.get_battle_unit(CAVALRY)
	assert(held.held and not held.can_move and held.can_act and held.arms == before.arms)
	assert(not bridge.get_battle_unit(0).can_act)
	assert(scene.battle_hud.entries[0].contains("敌军本回合无法移动"))
	assert(scene.save_checkpoint(true))
	scene.queue_free()
	await process_frame

	assert(game.resume_campaign() == "battle")
	scene = battle.instantiate()
	root.add_child(scene)
	assert(scene.battle_hud.hold.button_pressed and bridge.get_battle_unit(CAVALRY).held)
	await scene.end_bout()
	var after: Dictionary = bridge.get_battle_unit(CAVALRY)
	assert(after.grid_pos == before.grid_pos and not after.held and after.can_move)

	for ext in ["", ".bak"]:
		DirAccess.remove_absolute(saves.campaign_path + ext)
	print("PASS: hold targeting, battle UI, action and status checkpoint, enemy movement and status reset")
	quit()
