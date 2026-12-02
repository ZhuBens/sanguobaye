extends Node
class_name UnitSelection

var selected: Array[UnitBase] = []

func clear() -> void:
	for u in selected:
		u.set_selected(false)
	selected.clear()

func select_single(units: Array[UnitBase], world_pos: Vector2, radius: float = 28.0) -> Array[UnitBase]:
	clear()
	for u in units:
		if u.active_in_pool and u.position.distance_to(world_pos) <= radius:
			u.set_selected(true)
			selected.append(u)
			break
	return selected

func select_box(units: Array[UnitBase], rect: Rect2) -> Array[UnitBase]:
	clear()
	for u in units:
		if u.active_in_pool and rect.has_point(u.position):
			u.set_selected(true)
			selected.append(u)
	return selected
