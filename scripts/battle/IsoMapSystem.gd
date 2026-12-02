extends Node2D
class_name IsoMapSystem

## P2: 2D 等距地图系统 (TileMapLayer 兼容 + 坐标转换 + 地形识别 + 碰撞/边界 + 区域空间分区)

enum Terrain {
	PLAIN = 0,     ## 平原
	MOUNTAIN = 1,  ## 山地
	FOREST = 2,    ## 森林
	RIVER = 3,     ## 河流
	ROAD = 4,      ## 道路
	CITY = 5       ## 城池区域
}

const TILE_W := 112.0
const TILE_H := 56.0

@export var map_size: Vector2i = Vector2i(24, 18)
@export var origin: Vector2 = Vector2(700.0, 140.0)
@export var zone_size: int = 4

var terrain_grid: Dictionary = {} # Vector2i -> Terrain
var solid_tiles: Dictionary = {}  # Vector2i -> bool
var _zones: Dictionary = {}       # Vector2i -> Array[Node2D]

func iso_to_screen(grid_pos: Vector2i) -> Vector2:
	return origin + Vector2(
		(grid_pos.x - grid_pos.y) * (TILE_W * 0.5),
		(grid_pos.x + grid_pos.y) * (TILE_H * 0.5)
	)

func screen_to_iso(world_pos: Vector2) -> Vector2i:
	var dx := world_pos.x - origin.x
	var dy := world_pos.y - origin.y - TILE_H * 0.5
	var hw := TILE_W * 0.5
	var hh := TILE_H * 0.5
	var fx := (dx / hw + dy / hh) * 0.5
	var fy := (dy / hh - dx / hw) * 0.5
	return Vector2i(floori(fx + 0.5), floori(fy + 0.5))

func is_in_bounds(grid_pos: Vector2i) -> bool:
	return grid_pos.x >= 0 and grid_pos.x < map_size.x and grid_pos.y >= 0 and grid_pos.y < map_size.y

func is_walkable(grid_pos: Vector2i) -> bool:
	return is_in_bounds(grid_pos) and not bool(solid_tiles.get(grid_pos, false))

func get_terrain(grid_pos: Vector2i) -> Terrain:
	return terrain_grid.get(grid_pos, Terrain.PLAIN)

func get_move_cost(grid_pos: Vector2i) -> float:
	match get_terrain(grid_pos):
		Terrain.ROAD: return 0.75
		Terrain.PLAIN, Terrain.CITY: return 1.0
		Terrain.FOREST: return 1.5
		Terrain.MOUNTAIN: return 2.5
		Terrain.RIVER: return -1.0 # 不可直接涉渡
	return 1.0

func generate_test_map() -> void:
	terrain_grid.clear()
	solid_tiles.clear()
	for y in range(map_size.y):
		for x in range(map_size.x):
			var pos := Vector2i(x, y)
			var t := Terrain.PLAIN
			if y == map_size.y / 2:
				t = Terrain.ROAD
			elif x == 12 and y != map_size.y / 2:
				t = Terrain.RIVER
				solid_tiles[pos] = true
			elif (x + y) % 9 == 0:
				t = Terrain.MOUNTAIN
			elif (x * 3 + y) % 7 == 0:
				t = Terrain.FOREST
			elif (x == 3 and y == 4) or (x == 20 and y == 12):
				t = Terrain.CITY
			terrain_grid[pos] = t

func register_unit_in_zone(unit: Node2D, grid_pos: Vector2i) -> void:
	var z := Vector2i(grid_pos.x / zone_size, grid_pos.y / zone_size)
	if not _zones.has(z):
		_zones[z] = []
	if not (_zones[z] as Array).has(unit):
		(_zones[z] as Array).append(unit)

func unregister_unit_from_zone(unit: Node2D, grid_pos: Vector2i) -> void:
	var z := Vector2i(grid_pos.x / zone_size, grid_pos.y / zone_size)
	if _zones.has(z):
		(_zones[z] as Array).erase(unit)

func get_units_near_zone(grid_pos: Vector2i) -> Array:
	var out: Array = []
	var cz := Vector2i(grid_pos.x / zone_size, grid_pos.y / zone_size)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var nz := cz + Vector2i(dx, dy)
			if _zones.has(nz):
				out.append_array(_zones[nz])
	return out
