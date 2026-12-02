extends Node
class_name MovementSystem

## P4: 群体移动调度 (军团路径 + 小队阵型 + 局部避障 + 动态重算)

static func step_squad(units: Array[UnitBase], iso_map: IsoMapSystem, path_sys: PathfindingSystem,
					   formation: FormationSystem.FormationType, goal: Vector2i, dt: float) -> void:
	if units.is_empty():
		return
	var lead := units[0]
	var army_path := path_sys.get_army_path(lead.grid_pos, goal, false)
	if army_path.size() < 2:
		return

	var next_wp := army_path[1]
	if not iso_map.is_walkable(next_wp):
		army_path = path_sys.get_army_path(lead.grid_pos, goal, true)
		if army_path.size() < 2:
			return
		next_wp = army_path[1]

	var offsets := FormationSystem.get_offsets(formation, units.size())
	var positions: Array[Vector2] = []
	for u in units:
		positions.append(u.position)

	for i in range(units.size()):
		var u := units[i]
		var sq_grid := path_sys.get_squad_target(next_wp, offsets[i])
		var target_pos := iso_map.iso_to_screen(sq_grid)
		var sep := path_sys.compute_local_avoidance(u.position, positions, 34.0)
		var dir := (target_pos - u.position).normalized() + sep * 0.65
		if u.position.distance_to(target_pos) > 4.0:
			u.position += dir.normalized() * u.data.move_speed * dt
			u.z_index = int(u.position.y)
		else:
			iso_map.unregister_unit_from_zone(u, u.grid_pos)
			u.grid_pos = sq_grid
			iso_map.register_unit_in_zone(u, sq_grid)
