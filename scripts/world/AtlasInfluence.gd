extends Node2D
class_name AtlasInfluence

var positions: Array[Vector2] = []
var owners := PackedInt32Array()
var edges: Array[Vector2i] = []
var colors: Dictionary = {}
var visible_layer := true
var halo := GradientTexture2D.new()

func _ready() -> void:
	halo.width = 96
	halo.height = 96
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1.0, 0.5)
	halo.gradient = Gradient.new()
	halo.gradient.offsets = PackedFloat32Array([0.0, 0.42, 0.76, 1.0])
	halo.gradient.colors = PackedColorArray([
		Color(1, 1, 1, 1), Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0),
	])
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func set_domains(new_owners: PackedInt32Array, palette: Dictionary, show_influence: bool) -> void:
	if owners == new_owners and colors == palette and visible_layer == show_influence:
		return
	owners = new_owners
	colors = palette
	visible_layer = show_influence
	queue_redraw()

func _draw() -> void:
	if not visible_layer or owners.size() != positions.size():
		return
	for index in range(positions.size()):
		var owner := owners[index]
		if owner <= 0:
			continue
		var col: Color = colors[owner]
		_draw_halo(positions[index], 144.0, Color(col, 0.26))
		# Crisp ink-wash outer domain contour ring
		var contour := PackedVector2Array()
		for s in range(25):
			var a := TAU * s / 24.0
			contour.append(positions[index] + Vector2(cos(a) * 52.0, sin(a) * 40.0))
		draw_polyline(contour, Color(col, 0.22), 1.4, true)
	for edge in edges:
		var a_owner := owners[edge.x]
		var b_owner := owners[edge.y]
		var pa := positions[edge.x]
		var pb := positions[edge.y]
		var midpoint := pa.lerp(pb, 0.5)
		if a_owner > 0 and a_owner == b_owner:
			_draw_halo(midpoint, 108.0, Color(colors[a_owner], 0.20))
		elif a_owner > 0 and b_owner > 0 and a_owner != b_owner:
			# Contested frontier marker perpendicular to the road between rival factions
			var perp := (pb - pa).normalized().orthogonal() * 14.0
			draw_line(midpoint - perp, midpoint + perp, Color("#0b1212cc"), 4.2, true)
			draw_line(midpoint - perp * 0.88, midpoint + perp * 0.88, Color("#ecc689aa"), 1.8, true)

func _draw_halo(center: Vector2, diameter: float, color: Color) -> void:
	var bounds := Vector2(diameter, diameter * 0.82)
	draw_texture_rect(halo, Rect2(center - bounds * 0.5, bounds), false, color)
