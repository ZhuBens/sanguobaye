extends Line2D

# Adapted from Arnklit's Trail2D (MIT, see LICENSE.txt).
# https://github.com/Arnklit/godot_trail_2d/blob/d89be4879d024485f908b3350c2802318eaf9bb4/addons/trail_2d/trail_2d.gd
# The animator supplies samples in the parent's space so the head stays attached
# to the moving object while earlier points stay where they were emitted.

var lifetime := 0.2
var _clock := 0.0
var _draining := false
var _samples := PackedVector2Array()
var _times := PackedFloat32Array()

func sample(point: Vector2) -> void:
	if _samples.is_empty() or _samples[-1].distance_squared_to(point) > 0.25:
		_samples.append(point)
		_times.append(_clock)
	_rebuild_line()

func finish() -> void:
	_draining = true

func _process(delta: float) -> void:
	_clock += delta
	if not _draining:
		return
	if _times.is_empty() or _clock - _times[-1] >= lifetime:
		queue_free()
		return
	modulate.a = 1.0 - (_clock - _times[-1]) / lifetime
	_rebuild_line()

func _rebuild_line() -> void:
	var cutoff := _clock - lifetime
	while _times.size() > 1 and _times[1] <= cutoff:
		_samples.remove_at(0)
		_times.remove_at(0)
	var vertices := PackedVector2Array()
	for index in range(_samples.size() - 1, 0, -1):
		vertices.append(_samples[index])
	var tail := _samples[0]
	if _times.size() > 1 and _times[0] < cutoff:
		var fraction := inverse_lerp(_times[0], _times[1], cutoff)
		tail = tail.lerp(_samples[1], fraction)
	vertices.append(tail)
	points = vertices
