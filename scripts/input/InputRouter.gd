extends Node

signal select_single(screen_pos: Vector2)
signal box_select(rect: Rect2)
signal command_at(screen_pos: Vector2)
signal camera_pan(delta: Vector2)
signal camera_zoom(delta: float, pivot: Vector2)
signal cast_skill(skill_idx: int)
signal toggle_pause()

@export var is_touch_mode: bool = false
@export var drag_threshold: float = 12.0

var has_selection: bool = false
var _dragging: bool = false
var _box_selecting: bool = false
var _drag_start: Vector2 = Vector2.ZERO

func _ready() -> void:
	if OS.has_feature("android") or OS.has_feature("ios"):
		is_touch_mode = true

func _process(delta: float) -> void:
	if is_touch_mode:
		return
	var pan := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): pan.y += 1.0
	if Input.is_key_pressed(KEY_S): pan.y -= 1.0
	if Input.is_key_pressed(KEY_A): pan.x += 1.0
	if Input.is_key_pressed(KEY_D): pan.x -= 1.0
	if pan != Vector2.ZERO:
		camera_pan.emit(pan * 360.0 * delta)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			toggle_pause.emit()
		elif event.keycode == KEY_1:
			cast_skill.emit(0)
		elif event.keycode == KEY_2:
			cast_skill.emit(1)

	elif event is InputEventMagnifyGesture:
		camera_zoom.emit((event.factor - 1.0) * 0.8, event.position)

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			camera_zoom.emit(0.12, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			camera_zoom.emit(-0.12, event.position)
		elif not is_touch_mode and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			command_at.emit(event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_dragging = true
				_box_selecting = false
				_drag_start = event.position
			elif _dragging:
				_dragging = false
				if _box_selecting:
					_box_selecting = false
					var r := Rect2(_drag_start, event.position - _drag_start).abs()
					box_select.emit(r)
				elif is_touch_mode and has_selection:
					command_at.emit(event.position)
				else:
					select_single.emit(event.position)

	elif event is InputEventMouseMotion and _dragging:
		if _drag_start.distance_to(event.position) >= drag_threshold:
			if is_touch_mode and not has_selection:
				camera_pan.emit(event.relative)
			else:
				_box_selecting = true
