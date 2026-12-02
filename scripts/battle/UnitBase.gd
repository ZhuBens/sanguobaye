extends Node2D
class_name UnitBase

var data: UnitData = UnitData.new()
var grid_pos: Vector2i = Vector2i.ZERO
var is_selected: bool = false
var active_in_pool: bool = false

@onready var visual_rect := ColorRect.new()

func _ready() -> void:
	visual_rect.size = Vector2(28, 28)
	visual_rect.position = Vector2(-14, -22)
	add_child(visual_rect)
	refresh_visual()

func setup(p_data: UnitData, p_grid: Vector2i, p_screen: Vector2) -> void:
	data = p_data
	grid_pos = p_grid
	position = p_screen
	active_in_pool = true
	visible = true
	refresh_visual()

func reset_for_pool() -> void:
	active_in_pool = false
	is_selected = false
	visible = false

func set_selected(sel: bool) -> void:
	is_selected = sel
	refresh_visual()

func refresh_visual() -> void:
	if is_selected:
		visual_rect.color = Color(1.0, 0.86, 0.25)
	elif data.faction_id == 1:
		visual_rect.color = Color(0.28, 0.9, 0.52)
	else:
		visual_rect.color = Color(0.95, 0.32, 0.28)
	z_index = int(position.y)
