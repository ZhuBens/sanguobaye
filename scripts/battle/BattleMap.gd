extends Node2D
class_name BattleMap

signal terrain_hovered(kind: int, steps: int)

enum Weather { SUNNY, CLOUDY, RAIN, WIND }
const WEATHER_NAMES := ["晴朗", "阴云", "微雨", "劲风"]

const ISO_TW := 134.0
const ISO_TH := 67.0
const SLAB_DEPTH := 14.0
const MAP_W := 7
const MAP_H := 5
const HILL := 2
const WOODS := 3
const RIVER := 7
const WALL := 8
const CLOSED_GATE := 9
const OPEN_GATE := 5
const BOARD_POINTER_AREA := Rect2(24, 102, 966, 641)
const ISO_ORIGIN := Vector2(442.0, 315.0)
const TILE_ART := preload("res://assets/terrain/battle_tiles_cyber.png")
const FORT_ART := preload("res://assets/terrain/battle_fortifications.png")
const SPARK_TEX := preload("res://assets/vfx/kenney/spark_04.png")
enum Fort { WALL_SEGMENT, END_TOWER, CLOSED_GATE, OPEN_GATE }
const FORT_REGIONS := [
	Rect2(96, 250, 484, 328), Rect2(708, 124, 476, 435),
	Rect2(76, 733, 509, 435), Rect2(672, 733, 509, 435)
]
const TILE_REGIONS := [
	Rect2(42, 42, 179, 176), Rect2(265, 42, 180, 176), Rect2(488, 42, 179, 176), Rect2(711, 42, 178, 176),
	Rect2(932, 42, 178, 176), Rect2(1155, 42, 180, 176), Rect2(712, 266, 177, 176), Rect2(933, 266, 177, 176)
]
const TERRAIN_TINTS := [
	Color(0.95, 0.98, 0.94, 0.96), # 0: 草地
	Color(0.98, 0.96, 0.92, 0.96), # 1: 平原
	Color(0.92, 0.92, 0.90, 0.98), # 2: 山地
	Color(0.92, 0.97, 0.92, 0.98), # 3: 林地
	Color(0.98, 0.96, 0.92, 0.98), # 4: 村落
	Color(0.94, 0.95, 0.94, 0.96), # 5: 通道
	Color(0.98, 0.96, 0.92, 0.98), # 6: 营寨
	Color(0.92, 0.98, 0.98, 0.96), # 7: 河道
	Color(0.76, 0.78, 0.76, 0.96), # 8: 城墙
	Color(0.80, 0.76, 0.72, 0.96), # 9: 城门
]
const TERRAIN_SYMBOLS := ["", "", "山", "林", "村", "", "营", "河", "", ""]

@onready var camera: Camera2D = $Camera2D
@onready var ground_effects: Node2D = $GroundEffects
@onready var pieces_layer: Node2D = $Pieces

var attacker_count := 0
var units: Array[Dictionary] = []
var pieces: Array[BattlePiece] = []
var terrain: Array[int] = []
var routes: Dictionary = {}
var hovered := Vector2i(-1, -1)
var touch_preview := Vector2i(-1, -1)
var selected_grid := Vector2i(-1, -1)
var gate_tile := Vector2i(-1, -1)
var gate_targetable := false
var gate_integrity := 0.0
var gate_shake := 0.0
var breach_glow := 0.0
var camera_impulse: Tween
var recommended_grid := Vector2i(-1, -1)
var tile_uvs: Array[PackedVector2Array] = []
var fort_textures: Array[AtlasTexture] = []
var anim_time := 0.0
var weather := Weather.SUNNY
var ambient_embers: CPUParticles2D
var weather_overlay: Node2D

func field_profile() -> StringName:
	if terrain.count(RIVER) >= 4:
		return &"waterfront"
	return &"pass" if terrain.has(HILL) else &"plains"

func set_weather(kind: int) -> void:
	weather = clampi(kind, 0, Weather.WIND)
	if weather_overlay != null:
		weather_overlay.queue_redraw()
	queue_redraw()

func _ready() -> void:
	var texture_size := TILE_ART.get_size()
	for region: Rect2 in TILE_REGIONS:
		tile_uvs.append(PackedVector2Array([
			region.position / texture_size,
			Vector2(region.end.x, region.position.y) / texture_size,
			region.end / texture_size,
			Vector2(region.position.x, region.end.y) / texture_size,
		]))
	for region: Rect2 in FORT_REGIONS:
		var art := AtlasTexture.new()
		art.atlas = FORT_ART
		art.region = region
		art.filter_clip = true
		fort_textures.append(art)
	_spawn_ambient_embers()
	weather_overlay = Node2D.new()
	weather_overlay.z_index = 9
	weather_overlay.draw.connect(_draw_weather)
	add_child(weather_overlay)

func _spawn_ambient_embers() -> void:
	ambient_embers = CPUParticles2D.new()
	ambient_embers.texture = SPARK_TEX
	ambient_embers.position = Vector2(540, 480)
	ambient_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ambient_embers.emission_rect_extents = Vector2(420, 220)
	ambient_embers.amount = 20
	ambient_embers.lifetime = 3.8
	ambient_embers.preprocess = 1.5
	ambient_embers.direction = Vector2(-0.6, -1.0)
	ambient_embers.spread = 35.0
	ambient_embers.gravity = Vector2(-10, -14)
	ambient_embers.initial_velocity_min = 16.0
	ambient_embers.initial_velocity_max = 42.0
	ambient_embers.scale_amount_min = 0.025
	ambient_embers.scale_amount_max = 0.065
	ambient_embers.z_index = 6
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.8, 1.0])
	ramp.colors = PackedColorArray([
		Color("#ff9d3b00"), Color("#ffbe6ba8"), Color("#e8753480"), Color("#c0391500")
	])
	ambient_embers.color_ramp = ramp
	ambient_embers.emitting = not SettingsManager.reduced_motion
	add_child(ambient_embers)

func iso_to_screen(gx: int, gy: int) -> Vector2:
	return ISO_ORIGIN + Vector2((gx - gy) * ISO_TW * 0.5, (gx + gy + 1) * ISO_TH * 0.5)

func screen_to_iso(screen_pos: Vector2) -> Vector2i:
	var world_pos := get_global_transform_with_canvas().affine_inverse() * screen_pos
	var dx := (world_pos.x - ISO_ORIGIN.x) / (ISO_TW * 0.5)
	var dy := (world_pos.y - ISO_ORIGIN.y) / (ISO_TH * 0.5) - 1.0
	return Vector2i(roundi((dx + dy) * 0.5), roundi((dy - dx) * 0.5))

func command_tile(screen_pos: Vector2) -> Vector2i:
	var tile := screen_to_iso(screen_pos)
	if gate_integrity > 0.0:
		var map_pos := get_global_transform_with_canvas().affine_inverse() * screen_pos
		var center := iso_to_screen(gate_tile.x, gate_tile.y)
		var local := map_pos - center
		if absf(local.x) <= 25.0 and local.y + local.x * 0.5 >= -51.0 \
				and local.y + local.x * 0.5 <= 1.0:
			return gate_tile
	return tile

func pan_camera(delta: Vector2) -> void:
	camera.position = (camera.position - delta / camera.zoom).clamp(Vector2(580, 310), Vector2(820, 510))

func zoom_camera(delta: float, pivot := Vector2.INF) -> void:
	if pivot.is_finite() and not BOARD_POINTER_AREA.has_point(pivot):
		return
	var zoom := clampf(camera.zoom.x + delta, 0.8, 1.3)
	if is_equal_approx(camera.zoom.x, zoom):
		return
	var before := get_global_transform_with_canvas().affine_inverse() * pivot if pivot.is_finite() else Vector2.ZERO
	camera.zoom = Vector2.ONE * zoom
	if pivot.is_finite():
		camera.force_update_scroll()
		var after := get_global_transform_with_canvas().affine_inverse() * pivot
		camera.position = (camera.position + before - after).clamp(Vector2(580, 310), Vector2(820, 510))
		camera.force_update_scroll()

func refresh_board(data: Array[Dictionary], selected: int, reachable: Dictionary, targets: Array[int]) -> void:
	units = data
	routes = reachable
	selected_grid = units[selected].grid_pos if selected >= 0 else Vector2i(-1, -1)
	for idx in range(units.size()):
		var unit := units[idx]
		if idx == pieces.size():
			var piece := BattlePiece.new()
			piece.configure(unit, idx < attacker_count)
			pieces_layer.add_child(piece)
			pieces.append(piece)
		var grid: Vector2i = unit.grid_pos
		pieces[idx].position = iso_to_screen(grid.x, grid.y)
		pieces[idx].update_piece(unit, idx == selected, targets.has(idx))
	_emit_hover_details()
	queue_redraw()

func preview_touch(cell: Vector2i) -> void:
	touch_preview = cell
	queue_redraw()

func recommend_move(grid: Vector2i) -> void:
	recommended_grid = grid
	queue_redraw()

func walk_piece(index: int, path: Array) -> void:
	var steps := PackedVector2Array()
	var start: Vector2i = units[index].grid_pos
	var surfaces := PackedByteArray([_ground_surface(start)])
	for cell: Vector2i in path:
		steps.append(iso_to_screen(cell.x, cell.y))
		surfaces.append(_ground_surface(cell))
	await pieces[index].walk(steps, surfaces, ground_effects)

func _ground_surface(cell: Vector2i) -> int:
	match terrain[cell.y * MAP_W + cell.x]:
		RIVER: return CombatVfx.Surface.WATER
		WOODS: return CombatVfx.Surface.WOODS
		4, OPEN_GATE, 6: return CombatVfx.Surface.STONE
		_: return CombatVfx.Surface.DRY

func confirm_destination(cell: Vector2i) -> void:
	CombatVfx.mark_destination(ground_effects, iso_to_screen(cell.x, cell.y))

func shake_impact(direction: Vector2, force: float) -> void:
	if SettingsManager.reduced_motion:
		return
	if camera_impulse != null:
		camera_impulse.kill()
	var axis := direction.normalized()
	camera_impulse = camera.create_tween()
	camera_impulse.tween_method(func(progress: float):
		var falloff := pow(1.0 - progress, 2)
		camera.offset = axis * (cos(progress * TAU * 2.4) * force * falloff)
	, 0.0, 1.0, 0.20 + force * 0.014)
	camera_impulse.tween_callback(func(): camera.offset = Vector2.ZERO)

func animate_gate(impact: Vector2, damage: int, integrity: float) -> void:
	var opened := integrity <= 0.0
	CombatVfx.gate_impact(self, impact, damage, opened)
	var motion := create_tween()
	motion.tween_method(func(t: float):
		gate_shake = 0.0 if SettingsManager.reduced_motion else sin(t * TAU * 2.25) * (1.0 - t) * (13.0 if opened else 7.5)
		queue_redraw()
	, 0.0, 1.0, 0.16)
	motion.tween_callback(func():
		gate_integrity = integrity
		gate_shake = 0.0
		queue_redraw()
	)
	if opened:
		motion.tween_method(func(weight: float):
			breach_glow = weight
			queue_redraw()
		, 1.0, 0.0, 0.56)

func _process(delta: float) -> void:
	if ambient_embers != null:
		ambient_embers.emitting = not SettingsManager.reduced_motion and weather != Weather.RAIN
	var pointer := get_viewport().get_mouse_position()
	var tile := command_tile(pointer) if not InputManager.touch_mode and BOARD_POINTER_AREA.has_point(pointer) \
		else Vector2i(-1, -1)
	var changed := tile != hovered
	if changed:
		hovered = tile
		_emit_hover_details()
	if not SettingsManager.reduced_motion:
		anim_time += delta
		queue_redraw()
		if weather_overlay != null:
			weather_overlay.queue_redraw()
	elif changed:
		queue_redraw()

func _emit_hover_details() -> void:
	var valid := hovered.x >= 0 and hovered.x < MAP_W and hovered.y >= 0 and hovered.y < MAP_H
	var kind := terrain[hovered.y * MAP_W + hovered.x] if valid and not terrain.is_empty() else -1
	var steps: Array = routes.get(hovered, [])
	terrain_hovered.emit(kind, steps.size())

func _draw() -> void:
	if terrain.is_empty():
		return
	var half_w := ISO_TW * 0.5
	var half_h := ISO_TH * 0.5
	var corners := PackedVector2Array([
		Vector2(0, -half_h), Vector2(half_w, 0), Vector2(0, half_h), Vector2(-half_w, 0)
	])
	var breath := 0.5 + 0.5 * sin(anim_time * 3.0)

	# 1. Draw 3D extruded sand-table cliff slab on the front perimeter
	for y in range(MAP_H):
		for x in range(MAP_W):
			var center := iso_to_screen(x, y)
			var kind := terrain[y * MAP_W + x]
			var elev := 5.0 if kind == HILL else (0.0 if kind == RIVER else 2.0)
			var depth := SLAB_DEPTH + elev
			if y == MAP_H - 1:
				var left_face := PackedVector2Array([
					center + Vector2(-half_w, -elev),
					center + Vector2(0, half_h - elev),
					center + Vector2(0, half_h + depth - elev),
					center + Vector2(-half_w, depth - elev),
				])
				draw_colored_polygon(left_face, Color("#1e2632"))
				draw_polyline(left_face, Color("#0a0d12"), 1.5, true)
			if x == MAP_W - 1:
				var right_face := PackedVector2Array([
					center + Vector2(0, half_h - elev),
					center + Vector2(half_w, -elev),
					center + Vector2(half_w, depth - elev),
					center + Vector2(0, half_h + depth - elev),
				])
				draw_colored_polygon(right_face, Color("#11161f"))
				draw_polyline(right_face, Color("#06080c"), 1.5, true)

	# 2. Draw painterly ancient terrain tiles
	for y in range(MAP_H):
		for x in range(MAP_W):
			var grid := Vector2i(x, y)
			var center := iso_to_screen(x, y)
			var kind := terrain[y * MAP_W + x]
			var elev := 4.0 if kind == HILL else 0.0
			var draw_center := center - Vector2(0, elev)
			var tile := PackedVector2Array()
			for corner in corners:
				tile.append(draw_center + corner)
			var texture_index := OPEN_GATE if kind >= WALL else kind
			var tint: Color = TERRAIN_TINTS[clampi(kind, 0, TERRAIN_TINTS.size() - 1)]
			if weather == Weather.RAIN:
				tint = tint * Color(0.84, 0.90, 0.96, 1.0)
			elif weather == Weather.CLOUDY:
				tint = tint * Color(0.88, 0.90, 0.92, 1.0)
			elif weather == Weather.WIND:
				tint = tint * Color(1.04, 0.97, 0.88, 1.0)
			draw_polygon(tile, PackedColorArray([tint]), tile_uvs[texture_index], TILE_ART)

			if kind == RIVER:
				var shimmer := 0.12 + 0.10 * sin(anim_time * 2.6 + x * 1.1 + y * 0.9)
				draw_colored_polygon(tile, Color(0.16, 0.44, 0.48, shimmer))
				var wave_off := sin(anim_time * 2.2 + x + y) * 6.0
				draw_line(draw_center + Vector2(-18 + wave_off, -4), draw_center + Vector2(8 + wave_off, -4),
					Color("#9ef0ec55"), 1.6, true)
				draw_line(draw_center + Vector2(-8 - wave_off, 7), draw_center + Vector2(18 - wave_off, 7),
					Color("#9ef0ec44"), 1.4, true)
			elif kind == WALL or kind == CLOSED_GATE:
				draw_colored_polygon(tile, Color("#182020b8"))

			tile.append(tile[0])
			var edge := Color("#7e91a858")
			if routes.has(grid):
				var move_alpha := (0.22 + 0.09 * breath) if grid != hovered else 0.52
				draw_colored_polygon(tile, Color(0.27, 0.85, 1.0, move_alpha))
				edge = Color("#7ae8ff") if grid == hovered else Color("#45d8ff")
			var suggested := grid == recommended_grid or grid == touch_preview or (grid == gate_tile and gate_targetable)
			if grid == selected_grid or suggested:
				edge = UITheme.BRASS
			elif kind == CLOSED_GATE:
				edge = UITheme.RUST
			draw_polyline(tile, edge, 2.6 if grid == selected_grid or suggested else 1.15, true)

			if grid == recommended_grid:
				var pulse_r := 1.0 + breath * 0.18
				draw_colored_polygon(PackedVector2Array([
					draw_center + Vector2(0, -10 * pulse_r), draw_center + Vector2(14 * pulse_r, 0),
					draw_center + Vector2(0, 10 * pulse_r), draw_center + Vector2(-14 * pulse_r, 0)
				]), UITheme.BRASS)

			if not TERRAIN_SYMBOLS[kind].is_empty():
				var badge_pos := draw_center + Vector2(0, 18)
				var font := UITheme.BODY_FONT
				draw_circle(badge_pos + Vector2(0, -4), 9.5, Color("#0d1515cc"))
				draw_arc(badge_pos + Vector2(0, -4), 9.5, 0, TAU, 16, Color("#73877b88"), 1.0, true)
				draw_string(font, badge_pos + Vector2(-6.5, 1), TERRAIN_SYMBOLS[kind], HORIZONTAL_ALIGNMENT_LEFT,
					-1, 12, UITheme.PAPER)

	var route_cell := touch_preview if touch_preview.x >= 0 else hovered
	if routes.has(route_cell):
		_draw_movement_path(routes[route_cell])
	_draw_fortifications()

func _draw_weather() -> void:
	if SettingsManager.reduced_motion:
		return
	match weather:
		Weather.RAIN:
			# Slanted ancient-battlefield rain streaks + ground splash rings
			for i in range(52):
				var seed_x := fmod(i * 193.7 + anim_time * 180.0, 960.0)
				var seed_y := fmod(i * 127.3 + anim_time * 540.0, 660.0)
				var start := Vector2(80.0 + seed_x, 80.0 + seed_y)
				weather_overlay.draw_line(start, start + Vector2(-14.0, 32.0), Color("#b9e2ec52"), 1.3, true)
			for j in range(10):
				var phase := fmod(anim_time * 1.8 + j * 0.37, 1.0)
				var rx := 220.0 + fmod(j * 211.3, 620.0)
				var ry := 280.0 + fmod(j * 149.7, 360.0)
				weather_overlay.draw_arc(Vector2(rx, ry), 3.0 + phase * 12.0, 0.0, TAU, 14,
					Color("#b9e2ec", (1.0 - phase) * 0.42), 1.2, true)
		Weather.WIND:
			# Sweeping ochre sand/wind ribbons across the pass
			for i in range(14):
				var prog := fmod(anim_time * (0.45 + (i % 3) * 0.12) + i * 0.23, 1.0)
				var y := 160.0 + i * 38.0 + sin(anim_time * 2.5 + i) * 14.0
				var x := lerpf(1040.0, -60.0, prog)
				var alpha := sin(prog * PI) * 0.28
				weather_overlay.draw_line(Vector2(x, y), Vector2(x + 95.0, y - 10.0), Color("#e8c892", alpha), 2.2, true)
		Weather.SUNNY:
			# Subtle warm diagonal sunlight shafts
			for i in range(3):
				var drift := sin(anim_time * 0.55 + i * 1.9) * 24.0
				var bx := 260.0 + i * 240.0 + drift
				var beam := PackedVector2Array([
					Vector2(bx, 60.0), Vector2(bx + 110.0, 60.0),
					Vector2(bx - 40.0, 720.0), Vector2(bx - 160.0, 720.0)
				])
				weather_overlay.draw_colored_polygon(beam, Color(1.0, 0.88, 0.62, 0.032))
		Weather.CLOUDY:
			var drift := sin(anim_time * 0.35) * 40.0
			weather_overlay.draw_circle(Vector2(480.0 + drift, 420.0), 260.0, Color(0.05, 0.08, 0.10, 0.07))

func _draw_movement_path(path: Array) -> void:
	var points := PackedVector2Array([iso_to_screen(selected_grid.x, selected_grid.y)])
	for grid: Vector2i in path:
		points.append(iso_to_screen(grid.x, grid.y))
	draw_polyline(points, Color("#0b2220d8"), 9.0, true)
	draw_polyline(points, Color("#8ff2d4"), 3.2, true)
	for idx in range(1, points.size()):
		var direction := (points[idx] - points[idx - 1]).normalized()
		var middle := points[idx - 1].lerp(points[idx], 0.6)
		var side := direction.orthogonal()
		var arrow := PackedVector2Array([middle - direction * 6.0 + side * 6.5,
			middle + direction * 6.0, middle - direction * 6.0 - side * 6.5])
		draw_polyline(arrow, Color("#e0fff4"), 2.8, true)
	var finish := points[-1]
	var pulse := 1.0 + sin(anim_time * 5.0) * 0.06
	var border := PackedVector2Array([
		finish + Vector2(0, -18 * pulse), finish + Vector2(34 * pulse, 0),
		finish + Vector2(0, 18 * pulse), finish + Vector2(-34 * pulse, 0), finish + Vector2(0, -18 * pulse)
	])
	draw_polyline(border, Color("#e4fff2"), 2.4, true)

func _draw_fortifications() -> void:
	for y in range(MAP_H):
		for x in range(MAP_W):
			var tile := Vector2i(x, y)
			var kind := terrain[y * MAP_W + x]
			var center := iso_to_screen(x, y)
			if kind == WALL:
				var end := y == 0 or y == MAP_H - 1
				var bounds := Rect2(-48, -74, 101, 92) if end else Rect2(-42, -43, 89, 60)
				bounds.position += center
				draw_texture_rect(fort_textures[Fort.END_TOWER if end else Fort.WALL_SEGMENT],
					bounds, false)
				if end:
					var flicker := 0.55 + 0.35 * sin(anim_time * 8.5 + y * 2.1)
					var lamp := center + Vector2(4, -56)
					draw_circle(lamp, 13.0 * flicker, Color(1.0, 0.55, 0.16, 0.22 * flicker))
					draw_circle(lamp, 4.5, Color(1.0, 0.85, 0.45, 0.78 * flicker))
			elif tile == gate_tile:
				_draw_gate(center)

func _draw_gate(center: Vector2) -> void:
	var closed := gate_integrity > 0.0
	if breach_glow > 0.0:
		var footprint := PackedVector2Array([center - Vector2(0, 33), center + Vector2(65, 0),
			center + Vector2(0, 33), center - Vector2(65, 0), center - Vector2(0, 33)])
		draw_colored_polygon(footprint, Color(UITheme.JADE, breach_glow * 0.36))
		draw_polyline(footprint, Color(UITheme.JADE, breach_glow), 3.2, true)
	var gate_art := fort_textures[Fort.CLOSED_GATE if closed else Fort.OPEN_GATE]
	draw_texture_rect(gate_art, Rect2(center + Vector2(-68 + gate_shake, -90), Vector2(126, 108)), false)
	if not closed:
		return
	var origin := center + Vector2(-27, -86)
	var rim := UITheme.BRASS if gate_targetable else UITheme.RUST
	if hovered == gate_tile and gate_targetable:
		rim = Color("#ffe4a8")
	draw_rect(Rect2(origin - Vector2(2, 2), Vector2(58, 9)), Color("#0c1212"))
	draw_rect(Rect2(origin, Vector2(54, 5)), Color("#49433a"))
	draw_rect(Rect2(origin, Vector2(54 * gate_integrity, 5)), rim)
	if gate_targetable:
		var pulse := sin(anim_time * 6.0) * 3.0
		for side in [-1, 1]:
			var mark := center + Vector2((30 + pulse) * side, -25 - 15 * side)
			draw_polyline(PackedVector2Array([mark + Vector2(-6 * side, -6), mark,
				mark + Vector2(-6 * side, 6)]), rim, 2.8, true)

func find_unit(screen_pos: Vector2) -> int:
	var map_pos := get_global_transform_with_canvas().affine_inverse() * screen_pos
	var closest := -1
	var front_y := -INF
	for idx in range(pieces.size()):
		var piece := pieces[idx]
		if piece.position.y > front_y and piece.hit_test(map_pos):
			closest = idx
			front_y = piece.position.y
	return closest
