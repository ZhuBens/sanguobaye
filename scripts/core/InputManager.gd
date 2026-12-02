extends Node

## 跨平台统一输入管理器 (屏蔽鼠标 / 触屏 / 键盘设备差异)

signal action_select_single(screen_pos: Vector2)
signal action_box_select(rect: Rect2)
signal action_command_at(screen_pos: Vector2)
signal action_camera_pan(delta: Vector2)
signal action_camera_zoom(delta: float, pivot: Vector2)
signal action_cast_skill(skill_idx: int)
signal action_toggle_pause()

@export var touch_mode: bool = false
@export var drag_threshold: float = 12.0

var has_selection: bool = false
var _dragging: bool = false
var _box_selecting: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _touches: Dictionary = {}
var _primary_touch := -1
var _touch_start := Vector2.ZERO
var _touch_dragged := false
var _touch_pinched := false
var _last_pinch_dist: float = 0.0

func _ready() -> void:
	touch_mode = SettingsManager.force_touch_mode or OS.has_feature("android") or OS.has_feature("ios")

func set_touch_mode(enabled: bool) -> void:
	touch_mode = enabled

func _process(delta: float) -> void:
	if touch_mode:
		return
	var pan := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): pan.y += 1.0
	if Input.is_key_pressed(KEY_S): pan.y -= 1.0
	if Input.is_key_pressed(KEY_A): pan.x += 1.0
	if Input.is_key_pressed(KEY_D): pan.x -= 1.0
	if pan != Vector2.ZERO:
		action_camera_pan.emit(pan.normalized() * 380.0 * delta)

func _input(event: InputEvent) -> void:
	# Keep a gesture that began on the map even when the finger crosses the HUD.
	if event is InputEventScreenTouch and not event.pressed and _touches.has(event.index):
		_handle_touch(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_handle_touch_drag(event)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			action_toggle_pause.emit()
		elif event.keycode == KEY_1:
			action_cast_skill.emit(0)
		elif event.keycode == KEY_2:
			action_cast_skill.emit(1)
		elif event.keycode == KEY_3:
			action_cast_skill.emit(2)
		elif event.keycode == KEY_4:
			action_cast_skill.emit(3)
		elif event.keycode == KEY_5:
			action_cast_skill.emit(4)
		elif event.keycode == KEY_6:
			action_cast_skill.emit(5)
		elif event.keycode == KEY_7:
			action_cast_skill.emit(6)
	elif event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_touch_drag(event)
	elif event is InputEventMagnifyGesture:
		action_camera_zoom.emit((event.factor - 1.0) * 0.8, event.position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion and _dragging and event.device != InputEvent.DEVICE_ID_EMULATION:
		_handle_mouse_motion(event)

func _handle_touch(ev: InputEventScreenTouch) -> void:
	if ev.pressed:
		_touches[ev.index] = ev.position
		if _touches.size() == 1:
			_primary_touch = ev.index
			_touch_start = ev.position
			_touch_dragged = false
			_touch_pinched = false
		elif _touches.size() == 2:
			_touch_pinched = true
			var pts := _touches.values()
			_last_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		return
	if not _touches.erase(ev.index):
		return
	_last_pinch_dist = 0.0
	if ev.index != _primary_touch:
		return
	_primary_touch = -1
	if ev.canceled or _touch_pinched:
		return
	if _touch_dragged or _touch_start.distance_to(ev.position) >= drag_threshold:
		return
	elif has_selection:
		action_command_at.emit(ev.position)
	else:
		action_select_single.emit(ev.position)

func _handle_touch_drag(ev: InputEventScreenDrag) -> void:
	if not _touches.has(ev.index):
		return
	_touches[ev.index] = ev.position
	if _touches.size() >= 2:
		var pts := _touches.values()
		var dist := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		if _last_pinch_dist > 1.0:
			var center := ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
			action_camera_zoom.emit((dist - _last_pinch_dist) * 0.005, center)
		_last_pinch_dist = dist
		return
	if _touch_pinched or ev.index != _primary_touch:
		return
	_touch_dragged = _touch_dragged or _touch_start.distance_to(ev.position) >= drag_threshold
	if _touch_dragged:
		action_camera_pan.emit(ev.relative)

func _handle_mouse_button(ev: InputEventMouseButton) -> void:
	if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
		action_camera_zoom.emit(0.12, ev.position)
	elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
		action_camera_zoom.emit(-0.12, ev.position)
	elif not touch_mode and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
		action_command_at.emit(ev.position)
	elif ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_dragging = true
			_box_selecting = false
			_drag_start = ev.position
		elif _dragging:
			_dragging = false
			if _box_selecting:
				_box_selecting = false
				if not touch_mode:
					action_box_select.emit(Rect2(_drag_start, ev.position - _drag_start).abs())
			elif touch_mode and has_selection:
				action_command_at.emit(ev.position)
			else:
				action_select_single.emit(ev.position)

func _handle_mouse_motion(ev: InputEventMouseMotion) -> void:
	if _box_selecting or _drag_start.distance_to(ev.position) >= drag_threshold:
		_box_selecting = true
		if touch_mode:
			action_camera_pan.emit(ev.relative)
