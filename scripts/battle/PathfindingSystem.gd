extends Node
class_name PathfindingSystem

## 分层寻路系统:
## 1. 军团级路径规划 (AStarGrid2D)
## 2. 小队级移动队形 (FormationSystem)
## 3. 单位级局部避障 (Separation Steering)
## 4. 动态路径重算

var astar := AStarGrid2D.new()
var grid_size: Vector2i = Vector2i(7, 5)
var _cached_army_path: Array[Vector2i] = []
var _last_goal: Vector2i = Vector2i(-1, -1)

func setup_grid(size: Vector2i, terrain_weights: Dictionary = {}) -> void:
	grid_size = size
	astar.region = Rect2i(Vector2i.ZERO, size)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()

	for y in range(size.y):
		for x in range(size.x):
			var pos := Vector2i(x, y)
			if terrain_weights.has(pos):
				var w: float = float(terrain_weights[pos])
				if w < 0.0:
					astar.set_point_solid(pos, true)
				else:
					astar.set_point_weight_scale(pos, w)

func get_army_path(start: Vector2i, goal: Vector2i, force_recalc: bool = false) -> Array[Vector2i]:
	if not force_recalc and goal == _last_goal and not _cached_army_path.is_empty():
		return _cached_army_path
	_last_goal = goal
	_cached_army_path.clear()
	if not astar.is_in_boundsv(start) or not astar.is_in_boundsv(goal):
		return _cached_army_path
	var raw := astar.get_id_path(start, goal)
	for p in raw:
		_cached_army_path.append(p)
	return _cached_army_path

func get_squad_target(army_waypoint: Vector2i, formation_offset: Vector2i) -> Vector2i:
	var target := army_waypoint + formation_offset
	target.x = clampi(target.x, 0, grid_size.x - 1)
	target.y = clampi(target.y, 0, grid_size.y - 1)
	return target

func compute_local_avoidance(unit_pos: Vector2, neighbor_positions: Array[Vector2], radius: float = 36.0) -> Vector2:
	var push := Vector2.ZERO
	for np in neighbor_positions:
		var diff := unit_pos - np
		var dist := diff.length()
		if dist > 0.001 and dist < radius:
			push += diff.normalized() * ((radius - dist) / radius)
	return push
