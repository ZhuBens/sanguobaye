extends SceneTree

const BATTLE := "res://scenes/battle/BattleScene.tscn"

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game := root.get_node("GameManager")
	assert(game.start_training_battle(0))
	assert(change_scene_to_file(BATTLE) == OK)
	for _frame in range(120):
		await process_frame
		if current_scene != null and current_scene.scene_file_path == BATTLE:
			break
	assert(current_scene != null and current_scene.scene_file_path == BATTLE)
	var battle := current_scene
	var board: Node = battle.battle_map
	var bridge: Node = game.bridge
	var gate_front := Vector2i(4, 2)
	assert(board.routes.has(gate_front))
	await battle._move_unit(gate_front)
	assert(bridge.get_battle_unit(0).grid_pos == gate_front)
	assert(board.pieces[0].position.is_equal_approx(board.iso_to_screen(gate_front.x, gate_front.y)))
	assert(board.pieces[0].sprite_pose == Vector2.ONE and not battle.busy)

	var old_gate := int(bridge.get_battle_gate().hp)
	await battle._hit_gate()
	assert(int(bridge.get_battle_gate().hp) < old_gate)
	assert(battle.battle_hud.get_node("%GateStatus").text.contains(str(bridge.get_battle_gate().hp)))
	assert(board.camera_impulse != null)
	if board.camera_impulse.is_running():
		await board.camera_impulse.finished
	assert(board.camera.offset.is_zero_approx())
	assert(not battle.busy)

	var effects: Script = load("res://scripts/battle/CombatVfx.gd")
	var target: Vector2 = board.pieces[2].position
	var archer: Vector2 = board.pieces[1].position
	var contact := [0]
	var arrow: Tween = effects.spawn_arrow(board, archer, target, 7, func(): contact[0] += 1)
	assert(contact[0] == 0)
	await arrow.finished
	assert(contact[0] == 1)
	var miss: Tween = effects.spawn_fireball(board, archer, target, 0, func(): contact[0] += 1)
	await miss.finished
	assert(contact[0] == 1)
	current_scene.queue_free()
	await process_frame
	print("PASS: march and strike settle on their native tiles, gate HUD follows impact, projectile callback fires at contact only")
	quit()
