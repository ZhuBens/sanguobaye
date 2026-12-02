extends Node
class_name UnitMovement

static func move_unit_to(u: UnitBase, iso_map: IsoMapSystem, dst_grid: Vector2i) -> bool:
	if not iso_map.is_walkable(dst_grid):
		return false
	iso_map.unregister_unit_from_zone(u, u.grid_pos)
	u.grid_pos = dst_grid
	var dst_pos := iso_map.iso_to_screen(dst_grid)
	iso_map.register_unit_in_zone(u, dst_grid)
	CombatVfx.animate_move(u, dst_pos, u.data.is_mounted)
	u.z_index = int(dst_pos.y)
	return true
