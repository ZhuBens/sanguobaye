extends Node

signal pause_changed(paused: bool)

var is_paused: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputManager.action_toggle_pause.connect(toggle_pause)

func toggle_pause() -> void:
	if get_tree().current_scene == null or not get_tree().current_scene is BattleManager:
		return
	is_paused = not is_paused
	get_tree().paused = is_paused
	pause_changed.emit(is_paused)

func reset_pause() -> void:
	var was_paused := is_paused or get_tree().paused
	is_paused = false
	get_tree().paused = false
	if was_paused:
		pause_changed.emit(false)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE \
		and get_tree().current_scene is BattleManager:
		toggle_pause()
		get_viewport().set_input_as_handled()

func advance_month() -> void:
	if GameManager.bridge and not GameManager.invasion_due() and not GameManager.bridge.get_battle_info().active:
		var bridge := GameManager.bridge
		var month: int = bridge.get_month()
		var before := GameManager.city_owners()
		var journeys: Array = bridge.get_travel_orders()
		if month % 3 == 0:
			GameManager.latest_harvest_losses.clear()
		GameManager.run_monthly_policies()
		bridge.end_turn()
		if bridge.get_month() != month:
			GameManager.record_rival_moves(before)
			GameManager.record_monthly_snapshot()
			GameManager.update_invasion()
			for order: Dictionary in journeys:
				if not bool(order.preparation) and int(order.months) == 1 \
						and int(bridge.get_person_info(int(order.actor)).station) == int(order.target):
					EventBus.supplies_arrived.emit(int(order.source), int(order.target))
		GameManager.commit_strategy_action(bridge.get_month() != month)
		EventBus.story_updated.emit(bridge.get_story_info())
