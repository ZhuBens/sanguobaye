extends Node
class_name UnitManager

## 单位管理器 (含对象池与区域分区同步)

var active_units: Array[UnitBase] = []
var _pool: Array[UnitBase] = []

func spawn_unit(parent: Node2D, iso_map: IsoMapSystem, data: UnitData, grid: Vector2i) -> UnitBase:
	var u: UnitBase
	if _pool.is_empty():
		u = UnitBase.new()
		parent.add_child(u)
	else:
		u = _pool.pop_back()
	u.setup(data, grid, iso_map.iso_to_screen(grid))
	iso_map.register_unit_in_zone(u, grid)
	active_units.append(u)
	return u

func recycle_unit(iso_map: IsoMapSystem, u: UnitBase) -> void:
	iso_map.unregister_unit_from_zone(u, u.grid_pos)
	active_units.erase(u)
	u.reset_for_pool()
	_pool.append(u)

func get_pool_size() -> int:
	return _pool.size()
