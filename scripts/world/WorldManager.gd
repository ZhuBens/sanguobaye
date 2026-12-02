extends Node2D
class_name WorldManager

const ATLAS_SIZE := Vector2(966, 640)
@onready var hud: WorldHUD = $WorldHUD
@onready var atlas: Control = $WorldHUD/Interface/Atlas
@onready var graph: Node2D = $WorldHUD/Interface/Atlas/Graph
@onready var influence: AtlasInfluence = $WorldHUD/Interface/Atlas/Graph/Influence
@onready var roads: Node2D = $WorldHUD/Interface/Atlas/Graph/Roads
@onready var cities: Node2D = $WorldHUD/Interface/Atlas/Graph/Cities

var city_buttons: Array[CityMarker] = []
var city_positions: Array[Vector2] = []
var road_lines: Dictionary = {}
var road_casings: Dictionary = {}
var road_terrain: Dictionary = {}
var target_city := -1
var map_zoom := 1.0
var target_zoom := 1.0
var target_graph_pos := Vector2.ZERO
var middle_drag := false
var route_sweep: Line2D
var sweep_motion: Tween
var map_lens := StrategyMapLens.Mode.POLITICAL
var shown_threat := Vector2i(-1, -1)
var observed_occupations: Dictionary = {}

func _ready() -> void:
	GameAudio.play_bgm(&"frontier")
	GameAudio.play_ambience(&"world")
	InputManager.action_camera_pan.connect(_pan)
	InputManager.action_camera_zoom.connect(_zoom_at)
	InputManager.action_select_single.connect(_on_select_single)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	EventBus.city_selected.connect(_on_city_selected)
	EventBus.supplies_arrived.connect(_show_arrival)
	EventBus.story_updated.connect(_on_story_updated)
	hud.target_changed.connect(_on_target_changed)
	hud.map_lens_changed.connect(_set_map_lens)
	%Home.pressed.connect(_reset_view)
	%MapZoom.add_theme_stylebox_override("panel", UITheme.surface(Color("#0e1717f0"), UITheme.GOLD_RIM.darkened(0.30), 4, 6))
	%ZoomIn.pressed.connect(_zoom_from_toolbar.bind(0.25))
	%ZoomOut.pressed.connect(_zoom_from_toolbar.bind(-0.25))
	%ZoomLevel.pressed.connect(_reset_view)
	_update_zoom_controls()
	if GameManager.bridge == null:
		return
	if GameManager.bridge.get_city_count() == 0 and not GameManager.start_new_game():
		return
	_build_city_graph()
	influence.positions = city_positions
	influence.edges.assign(road_lines.keys())
	route_sweep = Line2D.new()
	route_sweep.antialiased = true
	route_sweep.width = 4.5
	route_sweep.default_color = UITheme.BRASS.lightened(0.55)
	route_sweep.hide()
	roads.add_child(route_sweep)
	GameManager.select_city(GameManager.selected_city)

func _process(delta: float) -> void:
	if graph == null:
		return
	if SettingsManager.reduced_motion:
		if not is_equal_approx(graph.scale.x, target_zoom) or graph.position != target_graph_pos:
			graph.scale = Vector2.ONE * target_zoom
			graph.position = target_graph_pos
		return
	var blend := 1.0 - exp(-delta * 14.0)
	if absf(graph.scale.x - target_zoom) > 0.001:
		var z := lerpf(graph.scale.x, target_zoom, blend)
		graph.scale = Vector2.ONE * z
	elif graph.scale.x != target_zoom:
		graph.scale = Vector2.ONE * target_zoom
	if graph.position.distance_squared_to(target_graph_pos) > 0.04:
		graph.position = graph.position.lerp(target_graph_pos, blend)
	elif graph.position != target_graph_pos:
		graph.position = target_graph_pos

func _build_city_graph() -> void:
	var bridge := GameManager.bridge
	for city_id in range(bridge.get_city_count()):
		var city: Dictionary = bridge.get_city_info(city_id)
		var city_name: String = city.get("name", "城池 %d" % city_id)
		var grid: Vector2i = city.get("grid_pos", Vector2i.ZERO)
		var pos := Vector2(
			48.0 + grid.x * 79.0 + (3 - grid.y) * 4.0,
			60.0 + grid.y * 75.0 + (grid.x % 3) * 2.0,
		)
		var bank_offset: Vector2 = CityAtlas.BANK_OFFSETS.get(city_name, Vector2.ZERO)
		pos += bank_offset
		city_positions.append(pos)
		var button := CityMarker.new()
		button.configure(city_name, pos)
		if InputManager.touch_mode:
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.pressed.connect(_pick_city.bind(city_id))
		cities.add_child(button)
		city_buttons.append(button)
	for city_id in range(city_positions.size()):
		for neighbor: int in bridge.get_city_neighbors(city_id):
			if neighbor <= city_id or neighbor >= city_positions.size():
				continue
			var pts := PackedVector2Array([city_positions[city_id], city_positions[neighbor]])
			# Dark casing line underneath for crisp road legibility over terrain
			var casing := Line2D.new()
			casing.points = pts
			casing.antialiased = true
			casing.default_color = Color("#091111bb")
			roads.add_child(casing)
			var line := Line2D.new()
			line.points = pts
			line.antialiased = true
			roads.add_child(line)
			var edge := Vector2i(city_id, neighbor)
			road_casings[edge] = casing
			road_lines[edge] = line
			road_terrain[edge] = int(bridge.get_route(city_id, neighbor, -1).get("terrain", 0))

func _pick_city(city_id: int) -> void:
	if not hud.pick_map_target(city_id):
		GameManager.select_city(city_id)

func _pick_city_at(point: Vector2) -> void:
	if not atlas.get_global_rect().has_point(point) or %MapZoom.get_global_rect().has_point(point):
		return
	var picked := -1
	for id in range(city_buttons.size() - 1, -1, -1):
		var button := city_buttons[id]
		if button.get_global_rect().has_point(point):
			if button.z_index > 0:
				_pick_city(id)
				return
			if picked < 0:
				picked = id
	if picked >= 0:
		_pick_city(picked)

func _on_city_selected(_id: int) -> void:
	_update_map()

func _on_target_changed(city_id: int) -> void:
	var changed := target_city != city_id
	target_city = city_id
	_update_map()
	if not changed or route_sweep == null:
		return
	if sweep_motion != null:
		sweep_motion.kill()
	route_sweep.hide()
	if city_id < 0 or city_id >= city_positions.size() or SettingsManager.reduced_motion:
		return
	if hud.red_hare_targets.has(city_id):
		var path: Array[int] = []
		path.assign(hud.red_hare_targets[city_id].path)
		_animate_route(path, UITheme.BRASS)
		return
	var source := city_positions[GameManager.selected_city]
	var target := city_positions[city_id]
	route_sweep.points = PackedVector2Array([source, source])
	route_sweep.show()
	sweep_motion = create_tween()
	sweep_motion.tween_method(func(progress: float):
		route_sweep.set_point_position(0, source.lerp(target, maxf(0.0, progress - 0.3)))
		route_sweep.set_point_position(1, source.lerp(target, minf(progress, 1.0)))
	, 0.0, 1.3, 0.55)
	sweep_motion.tween_callback(route_sweep.hide)

func _set_map_lens(mode: int) -> void:
	map_lens = mode
	_update_map()

func _show_arrival(from: int, to: int) -> void:
	if from < 0 or to < 0 or from >= city_positions.size() or to >= city_positions.size():
		return
	var bridge := GameManager.bridge
	var previous := {from: -1}
	var queue: Array[int] = [from]
	var cursor := 0
	while cursor < queue.size() and not previous.has(to):
		var city := queue[cursor]
		cursor += 1
		for next: int in bridge.get_city_neighbors(city):
			if GameManager.owns_city(next) and not previous.has(next):
				previous[next] = city
				queue.append(next)
	if previous.has(to):
		var path: Array[int] = [to]
		while path[0] != from:
			path.push_front(int(previous[path[0]]))
		_animate_route(path, UITheme.JADE, true)
	city_buttons[to].flash_change()

func _animate_route(path: Array[int], color: Color, show_supplies := false) -> void:
	if path.size() < 2 or SettingsManager.reduced_motion:
		return
	var trace := Line2D.new()
	trace.antialiased = true
	trace.width = 4.5
	trace.default_color = color
	roads.add_child(trace)
	var cargo: Sprite2D
	if show_supplies:
		cargo = Sprite2D.new()
		cargo.texture = CityAtlas.model(2)
		cargo.position = city_positions[path[0]] - Vector2(0, 9)
		cargo.scale = Vector2.ONE * 0.062
		cargo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		trace.add_child(cargo)
	var course := Curve2D.new()
	for id in path:
		course.add_point(city_positions[id])
	var length := course.get_baked_length()
	trace.points = PackedVector2Array([course.get_point_position(0), course.get_point_position(0)])
	var slide := trace.create_tween()
	slide.tween_method(func(distance: float):
		var tail := clampf(distance - 26.0, 0.0, length)
		var head := minf(distance, length)
		var lead := course.sample_baked(head)
		trace.points = PackedVector2Array([course.sample_baked(tail), course.sample_baked((tail + head) * 0.5), lead])
		if cargo != null:
			cargo.position = lead - Vector2(0, 9)
			cargo.modulate.a = clampf((length + 26.0 - distance) / 26.0, 0.0, 1.0)
	, 0.0, length + 26.0, clampf(length / 200.0, 0.5, 1.8))
	slide.tween_callback(trace.queue_free)

func _update_map() -> void:
	var terrain_mat := $WorldHUD/Interface/Atlas/Graph/Terrain.material as ShaderMaterial
	if terrain_mat != null and GameManager.bridge != null:
		var month: int = int(GameManager.bridge.get_month())
		var season_val := fmod(float(month - 3 + 12), 12.0) / 3.0
		terrain_mat.set_shader_parameter(&"season_phase", season_val)
	var selected := GameManager.selected_city
	var threat := GameManager.pending_invasion
	var threatened_city := int(threat.get("target", -1))
	var threat_source := int(threat.get("source", -1))
	var threat_route := Vector2i(mini(threatened_city, threat_source), maxi(threatened_city, threat_source))
	var directed := Vector2i(threat_source, threatened_city)
	if directed != shown_threat:
		shown_threat = directed
		if threat_source >= 0 and threatened_city >= 0 and threatened_city < city_buttons.size() and threat_source < city_buttons.size():
			_animate_route([threat_source, threatened_city], UITheme.RUST.lightened(0.2))
	var occupied: Dictionary = GameManager.operations.occupations
	var owned := GameManager.owned_cities()
	var civic: Array[int] = []
	var front := {}
	if map_lens == StrategyMapLens.Mode.CIVIC:
		civic = StrategyMapLens.civic_candidates(GameManager.bridge, owned)
	elif map_lens == StrategyMapLens.Mode.MILITARY:
		front = StrategyMapLens.front_targets(GameManager.bridge, owned)
	var captured := {}
	for move: Dictionary in GameManager.latest_rival_moves():
		captured[int(move.city)] = int(move.owner)
	var owners := PackedInt32Array()
	var colors := {}
	for city_id in range(city_buttons.size()):
		var button := city_buttons[city_id]
		var city: Dictionary = GameManager.bridge.get_city_info(city_id)
		var owner := int(city.get("belong", 0))
		owners.append(owner)
		if not colors.has(owner):
			colors[owner] = CampaignCatalogue.faction_color(owner, GameManager.player_faction)
		var ruler := GameManager.ruler_name(owner) + "势力" if owner > 0 else "无主城池"
		var ours := owner == GameManager.player_faction
		var new_city := ours and occupied.has(str(city_id))
		var recent := new_city or (captured.has(city_id) and int(captured[city_id]) == owner)
		if new_city and not observed_occupations.has(str(city_id)):
			button.flash_change()
		var alert := " · 敌军来袭" if city_id == threatened_city else (" · 新占城" if new_city else (" · 本次月结易主" if recent else ""))
		var badge := ""
		var accent := UITheme.BRASS
		if map_lens == StrategyMapLens.Mode.CIVIC and ours:
			var gap := StrategyMapLens.civic_gap(city)
			alert += " · " + ("已安定" if gap.is_empty() else gap)
			if gap.is_empty():
				badge = "安"
				accent = UITheme.JADE
			elif city_id in civic:
				badge = "治"
		elif map_lens == StrategyMapLens.Mode.MILITARY and not ours:
			if owner > 0 and button.profile.y == CityAtlas.Tier.CORE:
				badge = "重"
				accent = UITheme.RUST
				alert += " · 敌方重镇"
			elif front.has(city_id):
				badge = "攻"
			if front.has(city_id):
				alert += " · 接壤，可从相邻己方城出征"
		button.set_objective_marker(badge, accent)
		button.tooltip_text = "%s · %s · %s%s" % [button.text, ruler,
			CityAtlas.description(button.profile), alert]
		button.set_map_state(colors[owner],
			city_id == selected, city_id == target_city, recent, city_id == threatened_city)
	influence.set_domains(owners, colors, map_lens == StrategyMapLens.Mode.POLITICAL)
	observed_occupations = occupied.duplicate()
	var swift_edges: Array[Vector2i] = []
	if hud.red_hare_targets.has(target_city):
		var path: Array = hud.red_hare_targets[target_city].path
		for step in range(1, path.size()):
			swift_edges.append(Vector2i(mini(path[step - 1], path[step]), maxi(path[step - 1], path[step])))
	for route: Vector2i in road_lines:
		var line: Line2D = road_lines[route]
		var casing: Line2D = road_casings[route]
		var connected := route.x == selected or route.y == selected
		var planned := route in swift_edges or (connected and (route.x == target_city or route.y == target_city))
		var terrain := int(road_terrain[route])
		var advance := (route.x in owned and front.has(route.y)) or (route.y in owned and front.has(route.x))
		var w := 3.8 if planned or route == threat_route or advance else (2.4 if connected or terrain >= 2 else 1.5)
		line.width = w
		casing.width = w + 2.6
		line.default_color = UITheme.RUST if route == threat_route else (
			UITheme.BRASS if planned or advance else StrategicMarchSystem.ROUTE_COLORS[terrain])

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		middle_drag = event.pressed and atlas.get_global_rect().has_point(event.position)
		if middle_drag:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and middle_drag:
		_pan(event.relative)
		get_viewport().set_input_as_handled()

func _pan(delta: Vector2) -> void:
	target_graph_pos += delta
	_clamp_view()

func _zoom_from_toolbar(delta: float) -> void:
	var center := atlas.get_global_rect().get_center()
	var city := GameManager.selected_city
	if city >= 0 and city < city_positions.size():
		var city_point := atlas.global_position + target_graph_pos + city_positions[city] * target_zoom
		if atlas.get_global_rect().grow(-16.0).has_point(city_point):
			center = city_point
	_zoom_at(delta, center)

func _zoom_at(delta: float, pivot: Vector2) -> void:
	if not atlas.get_global_rect().has_point(pivot):
		return
	var local_pivot := pivot - atlas.global_position
	var point := (local_pivot - target_graph_pos) / target_zoom
	target_zoom = clampf(target_zoom + delta, 1.0, 2.2)
	map_zoom = target_zoom
	target_graph_pos = local_pivot - point * target_zoom
	_clamp_view()
	_update_zoom_controls()

func _clamp_view() -> void:
	target_graph_pos = target_graph_pos.clamp(ATLAS_SIZE * (1.0 - target_zoom), Vector2.ZERO)

func _reset_view() -> void:
	target_zoom = 1.0
	map_zoom = 1.0
	target_graph_pos = Vector2.ZERO
	_update_zoom_controls()

func _update_zoom_controls() -> void:
	%ZoomLevel.text = "%d%%" % roundi(map_zoom * 100.0)
	%ZoomOut.disabled = is_equal_approx(map_zoom, 1.0)
	%ZoomIn.disabled = is_equal_approx(map_zoom, 2.2)

func _exit_tree() -> void:
	if InputManager.action_camera_pan.is_connected(_pan):
		InputManager.action_camera_pan.disconnect(_pan)
	if InputManager.action_camera_zoom.is_connected(_zoom_at):
		InputManager.action_camera_zoom.disconnect(_zoom_at)
	if InputManager.action_select_single.is_connected(_on_select_single):
		InputManager.action_select_single.disconnect(_on_select_single)
	if SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)
	if EventBus.city_selected.is_connected(_on_city_selected):
		EventBus.city_selected.disconnect(_on_city_selected)
	if EventBus.supplies_arrived.is_connected(_show_arrival):
		EventBus.supplies_arrived.disconnect(_show_arrival)
	if EventBus.story_updated.is_connected(_on_story_updated):
		EventBus.story_updated.disconnect(_on_story_updated)

func _on_select_single(point: Vector2) -> void:
	if InputManager.touch_mode:
		_pick_city_at(point)

func _on_settings_changed(key: String, _value: Variant) -> void:
	if key == "force_touch_mode":
		for city in city_buttons:
			if is_instance_valid(city):
				city.mouse_filter = Control.MOUSE_FILTER_IGNORE if InputManager.touch_mode else Control.MOUSE_FILTER_STOP

func _on_story_updated(_story: Dictionary) -> void:
	_update_map()
