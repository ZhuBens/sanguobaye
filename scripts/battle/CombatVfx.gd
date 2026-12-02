extends Node2D
class_name CombatVfx

const TweenPulse := preload("res://scripts/third_party/tweens_2d/pulse.gd")
const TimedTrail := preload("res://scripts/third_party/trail_2d/timed_trail.gd")
# Kenney Particle Pack 1.1 (CC0), resized to tintable alpha masks.
# https://github.com/Calinou/kenney-particle-pack/tree/ab7086639ee73be31abd87feb21bf1402d4e8144
const SMOKE := preload("res://assets/vfx/kenney/smoke_01.png")
const SPARK := preload("res://assets/vfx/kenney/spark_04.png")

enum Surface { DRY, WOODS, WATER, STONE }

## Tactile Combat VFX: Hitstop, Layered Slashes, Volley Arrows, Swirling Fireball, Bagua Hold Seal

static func hitstop(host: Node, duration := 0.055) -> void:
	if host == null or not host.is_inside_tree() or SettingsManager.reduced_motion:
		return
	var tree := host.get_tree()
	if tree == null or Engine.time_scale < 0.5:
		return
	Engine.time_scale = 0.14
	var timer := tree.create_timer(duration, true, false, true)
	timer.timeout.connect(func(): Engine.time_scale = 1.0)

static func animate_move(node: Node2D, target_pos: Vector2, is_mounted: bool) -> void:
	var tw := node.create_tween()
	tw.set_parallel(true)
	tw.tween_property(node, "position", target_pos, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if is_mounted:
		var bounce := node.create_tween()
		for _i in range(3):
			bounce.tween_property(node, "scale", Vector2(1.06, 0.92), 0.05)
			bounce.tween_property(node, "scale", Vector2(0.96, 1.08), 0.05)
		bounce.tween_property(node, "scale", Vector2.ONE, 0.04)

static func spawn_fireball(parent: Node2D, start_pos: Vector2, end_pos: Vector2, dmg: int,
		on_contact := Callable()) -> Tween:
	GameAudio.play_world(&"fire_launch", parent.to_global(start_pos), -0.5)
	var ball := _spark(16.0, Color("#ff6e1a"))
	var mid := _spark(11.0, Color("#ffb347"))
	var core := _spark(6.5, Color("#fff3c2"))
	ball.add_child(mid)
	ball.add_child(core)
	ball.position = start_pos
	ball.z_index = 3
	parent.add_child(ball)
	var trail := _trail(parent, 0.22, 16.0, Color("#ffe094"), Color("#d94012c4"), 2)
	trail.sample(start_pos)

	var tw := ball.create_tween()
	tw.tween_method(func(t: float):
		var p := start_pos.lerp(end_pos, t)
		p.y -= sin(t * PI) * 46.0
		ball.position = p
		trail.sample(p)
		ball.rotation = t * TAU * 1.6
		var heat := 0.88 + sin(t * TAU * 4.0) * 0.18
		ball.scale = Vector2.ONE * heat
	, 0.0, 1.0, 0.40)
	tw.tween_callback(func():
		trail.finish()
		ball.queue_free()
		if dmg > 0:
			hitstop(parent, 0.055)
			if on_contact.is_valid():
				on_contact.call()
			GameAudio.play_world(&"fire_hit", parent.to_global(end_pos), 0.8)
			GameAudio.play_world(&"fire_cry", parent.to_global(end_pos), -7.5)
			_flash_star(parent, end_pos, Color("#fff0b5"), 36.0, 0.20)
			_expanding_ring(parent, end_pos + Vector2(0, 39), Vector2(22, 9), 4.2, 0.45, Color("#ffa34ec8"), 2)
			_expanding_ring(parent, end_pos + Vector2(0, 39), Vector2(14, 6), 3.1, 0.34, Color("#ffe6a0d8"), 2)
			_burst(parent, end_pos, Color("#ffb65c"), 16, 56.0, 0.46)
			_smoke(parent, end_pos + Vector2(0, 14), Vector2.UP, Color("#735f54c4"), 12, 0.80, 0.52, 2)
			_spray(parent, end_pos, Vector2.UP, Color("#ff9d42"), 18, 0.62, 74.0, 4)
			spawn_damage_text(parent, end_pos + Vector2(0, 44), "-%d" % dmg, Color("#ffaa52"), true)
		else:
			GameAudio.play_world(&"fire_ground", parent.to_global(end_pos), -5.0)
			_burst(parent, end_pos + Vector2(12, 12), Color("#b5836a"), 6, 26.0, 0.25)
			spawn_damage_text(parent, end_pos + Vector2(0, 44), "落空", UITheme.PAPER)
	)
	return tw

static func spawn_arrow(parent: Node2D, start_pos: Vector2, end_pos: Vector2, damage: int,
		on_contact := Callable()) -> Tween:
	GameAudio.play_world(&"arrow_release", parent.to_global(start_pos), -0.5)
	# Visual 3-arrow volley for archers (two decorative flank arrows + main arrow carrying impact)
	if not SettingsManager.reduced_motion:
		for flank in [-1.0, 1.0]:
			_spawn_single_arrow(parent,
				start_pos + Vector2(flank * 8.0, flank * 6.0),
				end_pos + Vector2(flank * 16.0, flank * 9.0),
				damage > 0, false, Callable(), 0.035 if flank > 0 else 0.015)
	return _spawn_single_arrow(parent, start_pos, end_pos, damage > 0, true, func():
		if damage > 0:
			if on_contact.is_valid():
				on_contact.call()
			GameAudio.play_world(&"arrow_hit", parent.to_global(end_pos), 0.2)
			_flash_star(parent, end_pos, Color("#fff2c2"), 22.0, 0.14)
			_spray(parent, end_pos, (start_pos - end_pos).normalized(), Color("#ffe0a4"), 9, 0.24, 64.0, 3)
			spawn_damage_text(parent, end_pos + Vector2(0, 42), "-%d" % damage, UITheme.BRASS)
		else:
			GameAudio.play_world(&"arrow_ground", parent.to_global(end_pos + Vector2(28, 39)), -5.0)
			_smoke(parent, end_pos + Vector2(28, 39), Vector2.UP, Color("#af9d80a3"), 5, 0.30, 0.20, 1)
			spawn_damage_text(parent, end_pos + Vector2(0, 42), "落空", UITheme.PAPER)
	, 0.0)

static func _spawn_single_arrow(parent: Node2D, start_pos: Vector2, end_pos: Vector2, hit: bool,
		primary: bool, on_done: Callable, delay: float) -> Tween:
	var impact := end_pos if hit else end_pos + Vector2(28, 39)
	var arc := clampf(start_pos.distance_to(impact) * 0.18, 18.0, 52.0)
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([
		Vector2(-26, -1.2), Vector2(-7, -1.2), Vector2(-7, -4.2),
		Vector2(2, 0), Vector2(-7, 4.2), Vector2(-7, 1.2), Vector2(-26, 1.2)
	])
	arrow.color = Color("#ffebb2") if primary else Color("#e4c27c")
	arrow.position = start_pos
	arrow.rotation = (impact - start_pos - Vector2(0, PI * arc)).angle()
	arrow.z_index = 4 if primary else 3
	arrow.visible = delay <= 0.0
	parent.add_child(arrow)
	var trail := _trail(parent, 0.125, 4.6 if primary else 3.0, Color("#fff5d4"), Color("#d9a958b8"), 2)
	var flight := arrow.create_tween()
	if delay > 0.0:
		flight.tween_interval(delay)
		flight.tween_callback(func(): arrow.visible = true)
	flight.tween_method(func(t: float):
		arrow.position = start_pos.lerp(impact, t) - Vector2(0, sin(PI * t) * arc)
		var tangent := impact - start_pos - Vector2(0, cos(PI * t) * arc * PI)
		arrow.rotation = tangent.angle()
		trail.sample(arrow.position - tangent.normalized() * 14.0)
	, 0.0, 1.0, 0.27)
	flight.tween_callback(func():
		trail.finish()
		arrow.queue_free()
		if on_done.is_valid():
			on_done.call()
	)
	return flight

static func spawn_slash(parent: Node2D, target_pos: Vector2, direction: Vector2,
		damage: int, metal: bool, heavy: bool) -> void:
	var contact := target_pos - Vector2(0, 35)
	if heavy:
		hitstop(parent, 0.06)
	GameAudio.play_world(&"blade_clash" if metal else &"blade_hit", parent.to_global(contact), 0.9 if heavy else -0.6)
	var swing := Node2D.new()
	swing.position = contact
	swing.rotation = clampf(direction.y / maxf(1.0, absf(direction.x)), -1, 1) * 0.28
	swing.scale.x = -1.0 if direction.x < 0 else 1.0
	swing.z_index = 5
	parent.add_child(swing)

	var arcs := [
		PackedVector2Array([Vector2(-44, -26), Vector2(-24, -10), Vector2(-4, 4), Vector2(20, 10), Vector2(44, 4)]),
	]
	if heavy:
		arcs.append(PackedVector2Array([Vector2(-38, 18), Vector2(-12, 8), Vector2(12, -6), Vector2(38, -22)]))
	for curve in arcs:
		for glow in [true, false]:
			var arc := Line2D.new()
			arc.width = (17.0 if heavy else 11.0) if glow else (4.2 if heavy else 3.2)
			arc.default_color = (Color("#ff9940c4") if heavy else Color("#ee9851b6")) if glow else Color("#fff7cf")
			arc.antialiased = true
			arc.joint_mode = Line2D.LINE_JOINT_ROUND
			arc.points = curve
			var taper := Curve.new()
			taper.add_point(Vector2(0, 0.08))
			taper.add_point(Vector2(0.55, 1.0))
			taper.add_point(Vector2(1, 0.10))
			arc.width_curve = taper
			swing.add_child(arc)

	var smear := swing.create_tween().set_parallel()
	smear.tween_property(swing, "position", contact + direction.normalized() * 18.0, 0.22)
	smear.tween_property(swing, "scale", Vector2(swing.scale.x * 1.18, 1.18), 0.22)
	smear.tween_property(swing, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_QUAD)
	smear.chain().tween_callback(swing.queue_free)

	_flash_star(parent, contact, Color("#fff5c8"), 34.0 if heavy else 22.0, 0.16)
	_burst(parent, contact, Color("#ffd17d"), 14 if heavy else 8, 48.0 if heavy else 30.0, 0.28)
	if metal or heavy:
		_spray(parent, contact, -direction.normalized(), Color("#ffe5b2"), 18 if heavy else 11, 0.26, 148.0, 5)
	if heavy:
		_expanding_ring(parent, target_pos, Vector2(22, 9), 3.1, 0.36, Color("#ffd480c8"), 2)
	spawn_damage_text(parent, target_pos, "-%d" % damage, Color("#ffd479") if heavy else UITheme.BRASS, heavy)

static func mount_trail(parent: Node2D) -> TimedTrail:
	return _trail(parent, 0.28, 11.5, Color("#e4c79acc"), Color("#bfa07898"), 0)

static func red_hare_trail(parent: Node2D) -> TimedTrail:
	return _trail(parent, 0.34, 15.0, Color("#ffb85ce0"), Color("#d94418a8"), 1)

static func ground_step(parent: Node2D, point: Vector2, direction: Vector2, mounted: bool,
		surface: int, strong: bool) -> void:
	var back := (-direction * Vector2(1.0, 0.62) + Vector2(0, -0.32)).normalized()
	var origin := point - direction * (13.0 if mounted else 9.0) + Vector2(0, 5)
	var location := parent.to_global(point)
	var gain := -4.0 if strong else -10.0
	if surface == Surface.WATER:
		GameAudio.play_world(&"splash", location, gain)
		_spray(parent, point, back, Color("#b5f3ef"), 10 if strong else 5, 0.34, 79.0 if mounted else 57.0, 0)
		_expanding_ring(parent, point, Vector2(14, 5), 2.8, 0.39, Color("#a7eee0cb"))
		return
	var cue: StringName = &"hoof" if mounted else (&"step_stone" if surface == Surface.STONE else &"step")
	GameAudio.play_world(cue, location, gain)
	if surface == Surface.WOODS:
		GameAudio.play_world(&"forest", location, gain - 7.0)
		if strong:
			_scatter_leaves(parent, origin, back, 7 if mounted else 5)
		return
	if strong or mounted:
		var dust_color := Color("#bbc7c0ba") if surface == Surface.STONE else Color("#d6b88ccd")
		var cloud_size := 0.47 if mounted else 0.33
		_smoke(parent, origin, back, dust_color, 6 if strong else 3, 0.44, cloud_size, 0)

static func _scatter_leaves(parent: Node2D, origin: Vector2, direction: Vector2, count: int) -> void:
	var colors := [Color("#c2d68a"), Color("#7fa87b"), Color("#d3ab6a")]
	var shape := PackedVector2Array([
		Vector2(-5, 0), Vector2(-1, -2.5), Vector2(5, -1), Vector2(2, 2.5), Vector2(-2, 2)
	])
	for index in range(count):
		var leaf := Polygon2D.new()
		leaf.polygon = shape
		leaf.color = colors[index % colors.size()]
		leaf.rotation = randf_range(-PI, PI)
		leaf.position = origin + Vector2(randf_range(-7.0, 7.0), randf_range(-4.0, 4.0))
		parent.add_child(leaf)
		var start := leaf.position
		var drift := direction.rotated(randf_range(-0.58, 0.58)) * randf_range(28.0, 62.0)
		var lift := randf_range(10.0, 24.0)
		var duration := randf_range(0.36, 0.64)
		var motion := leaf.create_tween().set_parallel()
		motion.tween_method(func(t: float):
			leaf.position = start + drift * t - Vector2(0, sin(t * PI) * lift)
			leaf.scale.y = 0.48 + absf(cos(t * TAU)) * 0.52
		, 0.0, 1.0, duration)
		motion.tween_property(leaf, "rotation", leaf.rotation + randf_range(-3.8, 3.8), duration)
		motion.tween_property(leaf, "modulate:a", 0.0, duration * 0.53).set_delay(duration * 0.47)
		motion.chain().tween_callback(leaf.queue_free)

static func mark_destination(parent: Node2D, point: Vector2) -> void:
	GameAudio.play_sfx(&"command", -8.0)
	var marker := Line2D.new()
	marker.position = point
	marker.scale = Vector2.ONE * 0.52
	marker.width = 3.5
	marker.antialiased = true
	marker.closed = true
	marker.default_color = Color("#ffe0a2")
	marker.points = PackedVector2Array([
		Vector2(0, -25), Vector2(50, 0), Vector2(0, 25), Vector2(-50, 0)
	])
	parent.add_child(marker)
	var pulse := marker.create_tween().set_parallel()
	pulse.tween_property(marker, "scale", Vector2.ONE * 1.32, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	pulse.tween_property(marker, "modulate:a", 0.0, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	pulse.chain().tween_callback(marker.queue_free)

static func gate_impact(parent: Node2D, point: Vector2, damage: int, opened: bool) -> void:
	hitstop(parent, 0.07 if opened else 0.045)
	GameAudio.play_world(&"gate_break" if opened else &"gate_hit", parent.to_global(point), 1.4 if opened else 0.3)
	_flash_star(parent, point - Vector2(0, 24), Color("#ffe49e"), 44.0 if opened else 26.0, 0.22)
	_expanding_ring(parent, point, Vector2(22, 9), 4.8 if opened else 2.5, 0.55 if opened else 0.30,
		Color("#ffce8ec8"), 2)
	_spray(parent, point - Vector2(0, 25), Vector2.UP, Color("#ffd391"), 20 if opened else 10, 0.38, 96.0, 4)
	_burst(parent, point - Vector2(0, 20), Color("#a67c54"), 22 if opened else 8, 66.0 if opened else 28.0, 0.52)
	_smoke(parent, point - Vector2(0, 6), Vector2.UP, Color("#b29c7adc"), 18 if opened else 7,
		0.86 if opened else 0.50, 0.68 if opened else 0.36, 3)
	spawn_damage_text(parent, point, "破门！" if opened else "-%d" % damage, UITheme.BRASS, opened)

static func _flash_star(parent: Node2D, point: Vector2, color: Color, radius: float, duration: float) -> void:
	var star := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(8):
		var ang := TAU * i / 8.0
		var r := radius if i % 2 == 0 else radius * 0.22
		pts.append(Vector2.from_angle(ang) * r)
	star.polygon = pts
	star.color = color
	star.position = point
	star.z_index = 6
	parent.add_child(star)
	var tw := star.create_tween().set_parallel()
	tw.tween_property(star, "scale", Vector2.ONE * 1.45, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(star, "rotation", 0.55, duration)
	tw.tween_property(star, "modulate:a", 0.0, duration)
	tw.chain().tween_callback(star.queue_free)

static func _trail(parent: Node2D, lifetime: float, width: float, head: Color, mid: Color, z: int) -> TimedTrail:
	var trail := TimedTrail.new()
	trail.lifetime = lifetime
	trail.width = width
	trail.z_index = z
	trail.antialiased = true
	trail.joint_mode = Line2D.LINE_JOINT_ROUND
	trail.width_curve = Curve.new()
	trail.width_curve.add_point(Vector2(0, 0.76))
	trail.width_curve.add_point(Vector2(0.24, 1.0))
	trail.width_curve.add_point(Vector2(1.0, 0.0))
	trail.gradient = Gradient.new()
	trail.gradient.offsets = PackedFloat32Array([0.0, 0.32, 1.0])
	trail.gradient.colors = PackedColorArray([head, mid, Color(mid, 0.0)])
	parent.add_child(trail)
	return trail

static func _expanding_ring(parent: Node2D, point: Vector2, radii: Vector2,
		expansion: float, duration: float, color: Color, layer := 0) -> void:
	var ring := Line2D.new()
	ring.position = point
	ring.width = 2.6
	ring.antialiased = true
	ring.closed = true
	ring.default_color = color
	ring.z_index = layer
	for step in range(32):
		ring.add_point(Vector2.from_angle(TAU * step / 32.0) * radii)
	parent.add_child(ring)
	var wave := ring.create_tween().set_parallel()
	wave.tween_property(ring, "scale", Vector2.ONE * expansion, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	wave.tween_property(ring, "modulate:a", 0.0, duration)
	wave.chain().tween_callback(ring.queue_free)

static func _smoke(parent: Node2D, point: Vector2, direction: Vector2, color: Color,
		count: int, life: float, size: float, layer: int) -> void:
	var plume := _emitter(point, direction, SMOKE, count, life, layer)
	plume.spread = 66.0
	plume.gravity = Vector2(0, -33)
	plume.initial_velocity_min = 23.0
	plume.initial_velocity_max = 49.0
	plume.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	plume.emission_sphere_radius = 5.0
	plume.scale_amount_min = size * 0.56
	plume.scale_amount_max = size
	plume.scale_amount_curve = Curve.new()
	plume.scale_amount_curve.add_point(Vector2(0.0, 0.38))
	plume.scale_amount_curve.add_point(Vector2(1.0, 1.0))
	plume.color_ramp = Gradient.new()
	plume.color_ramp.offsets = PackedFloat32Array([0.0, 0.21, 1.0])
	plume.color_ramp.colors = PackedColorArray([Color(color, 0.0), color, Color(color, 0.0)])
	_play_particles(parent, plume)

static func _spray(parent: Node2D, point: Vector2, direction: Vector2, color: Color,
		count: int, life: float, speed: float, layer: int) -> void:
	var sparks := _emitter(point, direction, SPARK, count, life, layer)
	sparks.spread = 54.0
	sparks.gravity = Vector2(0, 132)
	sparks.initial_velocity_min = speed * 0.47
	sparks.initial_velocity_max = speed
	sparks.scale_amount_min = 0.05
	sparks.scale_amount_max = 0.15
	sparks.color_ramp = Gradient.new()
	sparks.color_ramp.colors = PackedColorArray([color, Color(color, 0.0)])
	_play_particles(parent, sparks)

static func _emitter(point: Vector2, direction: Vector2, sprite: Texture2D,
		count: int, life: float, layer: int) -> CPUParticles2D:
	var emitter := CPUParticles2D.new()
	emitter.emitting = false
	emitter.one_shot = true
	emitter.texture = sprite
	emitter.amount = count
	emitter.lifetime = life
	emitter.explosiveness = 0.92
	emitter.direction = direction
	emitter.angle_min = -180.0
	emitter.angle_max = 180.0
	emitter.position = point
	emitter.z_index = layer
	return emitter

static func _play_particles(parent: Node2D, emitter: CPUParticles2D) -> void:
	parent.add_child(emitter)
	emitter.finished.connect(emitter.queue_free)
	emitter.emitting = true

static func show_hold(parent: Node2D, point: Vector2, hit: bool) -> void:
	if not hit:
		spawn_damage_text(parent, point, "落空", UITheme.PAPER)
		return
	GameAudio.play_world(&"hold", parent.to_global(point), -1.5)
	# Rotating octagonal jade Bagua seal
	var seal := Node2D.new()
	seal.position = point
	seal.scale = Vector2(1.0, 0.44)
	seal.z_index = 4
	parent.add_child(seal)
	for r in [46.0, 32.0]:
		var oct := Line2D.new()
		oct.width = 2.8
		oct.closed = true
		oct.antialiased = true
		oct.default_color = UITheme.JADE
		for i in range(8):
			oct.add_point(Vector2.from_angle(TAU * i / 8.0) * r)
		seal.add_child(oct)
	var tw := seal.create_tween().set_parallel()
	tw.tween_property(seal, "rotation", PI * 0.65, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(seal, "modulate:a", 0.0, 0.55).set_delay(0.12)
	tw.chain().tween_callback(seal.queue_free)

	_expanding_ring(parent, point, Vector2(30, 13), 1.8, 0.36, UITheme.JADE, 3)
	_burst(parent, point, UITheme.JADE, 12, 42.0, 0.32)
	spawn_damage_text(parent, point, "定身", UITheme.JADE, true)

static func spawn_water(parent: Node2D, start_pos: Vector2, end_pos: Vector2, dmg: int,
		on_contact := Callable()) -> Tween:
	GameAudio.play_world(&"splash", parent.to_global(start_pos), -1.0)
	var orb := _spark(15.0, Color("#35c9eb"))
	var core := _spark(8.0, Color("#d4fbff"))
	orb.add_child(core)
	orb.position = start_pos
	orb.z_index = 3
	parent.add_child(orb)
	var trail := _trail(parent, 0.24, 15.0, Color("#b8f7ff"), Color("#1a8cb8c4"), 2)
	trail.sample(start_pos)

	var tw := orb.create_tween()
	tw.tween_method(func(t: float):
		var p := start_pos.lerp(end_pos, t)
		p.y -= sin(t * PI) * 38.0
		orb.position = p
		trail.sample(p)
		orb.rotation = t * TAU * 1.4
	, 0.0, 1.0, 0.38)
	tw.tween_callback(func():
		trail.finish()
		orb.queue_free()
		if dmg > 0:
			hitstop(parent, 0.05)
			if on_contact.is_valid():
				on_contact.call()
			GameAudio.play_world(&"splash", parent.to_global(end_pos), 1.4)
			_flash_star(parent, end_pos, Color("#ccfaff"), 34.0, 0.20)
			_expanding_ring(parent, end_pos + Vector2(0, 39), Vector2(24, 10), 4.4, 0.46, Color("#45d8ffc8"), 2)
			_expanding_ring(parent, end_pos + Vector2(0, 39), Vector2(14, 6), 3.2, 0.35, Color("#c2f8ffd8"), 2)
			_burst(parent, end_pos, Color("#5ce1ff"), 16, 54.0, 0.44)
			_spray(parent, end_pos, Vector2.UP, Color("#a6f4ff"), 18, 0.56, 82.0, 4)
			spawn_damage_text(parent, end_pos + Vector2(0, 44), "-%d" % dmg, Color("#66e3ff"), true)
		else:
			GameAudio.play_world(&"splash", parent.to_global(end_pos), -5.5)
			_expanding_ring(parent, end_pos + Vector2(0, 39), Vector2(14, 6), 2.2, 0.28, Color("#73c5d699"), 2)
			spawn_damage_text(parent, end_pos + Vector2(0, 44), "落空", UITheme.PAPER)
	)
	return tw

static func spawn_rock(parent: Node2D, start_pos: Vector2, end_pos: Vector2, dmg: int,
		on_contact := Callable()) -> Tween:
	var drop_start := end_pos + Vector2(0, -145.0)
	var boulder := Polygon2D.new()
	boulder.polygon = PackedVector2Array([
		Vector2(-18, -10), Vector2(-6, -20), Vector2(14, -14),
		Vector2(20, 4), Vector2(8, 18), Vector2(-14, 14)
	])
	boulder.color = Color("#8f8374")
	boulder.position = drop_start
	boulder.z_index = 4
	parent.add_child(boulder)
	var shadow_ring := _expanding_ring_node(end_pos + Vector2(0, 40), Vector2(22, 9), Color("#d9a958b8"), 2)
	parent.add_child(shadow_ring)

	var tw := boulder.create_tween()
	tw.tween_method(func(t: float):
		var ease_t := t * t
		boulder.position = drop_start.lerp(end_pos, ease_t)
		boulder.rotation = t * 2.4
		shadow_ring.scale = Vector2.ONE * lerpf(1.4, 0.65, ease_t)
	, 0.0, 1.0, 0.34)
	tw.tween_callback(func():
		boulder.queue_free()
		shadow_ring.queue_free()
		if dmg > 0:
			hitstop(parent, 0.06)
			if on_contact.is_valid():
				on_contact.call()
			GameAudio.play_world(&"gate_hit", parent.to_global(end_pos), 1.0)
			_flash_star(parent, end_pos, Color("#f2d4a2"), 36.0, 0.18)
			_expanding_ring(parent, end_pos + Vector2(0, 40), Vector2(24, 10), 4.0, 0.42, Color("#d4b07ac8"), 2)
			_burst(parent, end_pos, Color("#a8947a"), 18, 60.0, 0.48)
			_smoke(parent, end_pos + Vector2(0, 18), Vector2.UP, Color("#a3937dc8"), 14, 0.72, 0.56, 3)
			spawn_damage_text(parent, end_pos + Vector2(0, 44), "-%d" % dmg, Color("#e8c37d"), true)
		else:
			GameAudio.play_world(&"step_stone", parent.to_global(end_pos), -4.0)
			_smoke(parent, end_pos + Vector2(18, 22), Vector2.UP, Color("#8f8272a0"), 6, 0.36, 0.28, 2)
			spawn_damage_text(parent, end_pos + Vector2(0, 44), "落空", UITheme.PAPER)
	)
	return tw

static func _expanding_ring_node(point: Vector2, radii: Vector2, color: Color, layer := 0) -> Line2D:
	var ring := Line2D.new()
	ring.position = point
	ring.width = 2.4
	ring.antialiased = true
	ring.closed = true
	ring.default_color = color
	ring.z_index = layer
	for step in range(24):
		ring.add_point(Vector2.from_angle(TAU * step / 24.0) * radii)
	return ring

static func show_chaos(parent: Node2D, point: Vector2, hit: bool) -> void:
	if not hit:
		spawn_damage_text(parent, point, "落空", UITheme.PAPER)
		return
	GameAudio.play_world(&"hold", parent.to_global(point), -0.5)
	var swirl := Node2D.new()
	swirl.position = point - Vector2(0, 32)
	swirl.z_index = 5
	parent.add_child(swirl)
	for arm in range(3):
		var arc := Line2D.new()
		arc.width = 3.0
		arc.antialiased = true
		arc.default_color = Color("#ff6b4a") if arm % 2 == 0 else Color("#ffd270")
		for step in range(12):
			var a := arm * TAU / 3.0 + step * 0.26
			var r := 8.0 + step * 2.4
			arc.add_point(Vector2(cos(a) * r, sin(a) * r * 0.52))
		swirl.add_child(arc)
	var tw := swirl.create_tween().set_parallel()
	tw.tween_property(swirl, "rotation", TAU * 0.85, 0.58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(swirl, "modulate:a", 0.0, 0.52).set_delay(0.14)
	tw.chain().tween_callback(swirl.queue_free)
	_expanding_ring(parent, point, Vector2(28, 12), 2.1, 0.38, Color("#ff6b4acc"), 3)
	_burst(parent, point - Vector2(0, 26), Color("#ff8852"), 12, 44.0, 0.36)
	spawn_damage_text(parent, point, "混乱", Color("#ff7a52"), true)

static func show_heal(parent: Node2D, point: Vector2, healed: int) -> void:
	GameAudio.play_ui(&"ui_confirm", -2.5)
	_expanding_ring(parent, point, Vector2(24, 10), 2.3, 0.44, Color("#52f0a0cc"), 3)
	_expanding_ring(parent, point - Vector2(0, 14), Vector2(18, 7), 1.9, 0.36, Color("#b8ffd8cc"), 3)
	_burst(parent, point - Vector2(0, 24), Color("#6effb0"), 14, 42.0, 0.44)
	var cross := Polygon2D.new()
	cross.polygon = PackedVector2Array([
		Vector2(-4, -14), Vector2(4, -14), Vector2(4, -4), Vector2(14, -4),
		Vector2(14, 4), Vector2(4, 4), Vector2(4, 14), Vector2(-4, 14),
		Vector2(-4, 4), Vector2(-14, 4), Vector2(-14, -4), Vector2(-4, -4)
	])
	cross.color = Color("#7affb8")
	cross.position = point - Vector2(0, 48)
	cross.z_index = 6
	parent.add_child(cross)
	var tw := cross.create_tween().set_parallel()
	tw.tween_property(cross, "position:y", cross.position.y - 26.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(cross, "scale", Vector2.ONE * 1.25, 0.22)
	tw.tween_property(cross, "modulate:a", 0.0, 0.40).set_delay(0.18)
	tw.chain().tween_callback(cross.queue_free)
	spawn_damage_text(parent, point, "+%d" % healed if healed > 0 else "已满编", Color("#6effb0"), true)

static func _spark(size: float, color: Color) -> Polygon2D:
	var shape := Polygon2D.new()
	shape.polygon = PackedVector2Array([Vector2(-size, 0), Vector2(0, -size * 0.7),
		Vector2(size, 0), Vector2(0, size * 0.7)])
	shape.color = color
	return shape

static func _burst(parent: Node2D, origin: Vector2, color: Color, count: int, spread: float, duration: float) -> void:
	for index in range(count):
		var bit := _spark(randf_range(1.6, 3.8), color)
		bit.position = origin
		bit.z_index = 4
		parent.add_child(bit)
		var angle := TAU * index / count + randf_range(-0.23, 0.23)
		var travel := Vector2.from_angle(angle) * spread * randf_range(0.4, 1.0)
		travel.y *= 0.55
		var motion := bit.create_tween().set_parallel()
		motion.tween_property(bit, "position", origin + travel, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.tween_property(bit, "rotation", angle, duration)
		motion.tween_property(bit, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
		motion.chain().tween_callback(bit.queue_free)

static func spawn_damage_text(parent: Node2D, pos: Vector2, txt: String, col: Color, emphasized := false) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.modulate = col
	lbl.add_theme_font_size_override("font_size", 24 if emphasized else 19)
	lbl.add_theme_color_override("font_outline_color", UITheme.INK)
	lbl.add_theme_constant_override("outline_size", 6 if emphasized else 5)
	lbl.z_index = 6
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	lbl.size = lbl.get_minimum_size()
	lbl.pivot_offset = lbl.size * 0.5
	lbl.position = pos + Vector2(-lbl.pivot_offset.x, -84)
	if txt != "落空":
		TweenPulse.append_pulse(lbl.create_tween(), lbl, 1.38 if emphasized else 1.22, 0.26)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - (46.0 if emphasized else 36.0), 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55).set_delay(0.42)
	tw.chain().tween_callback(lbl.queue_free)
