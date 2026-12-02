extends SceneTree
## Run with the graphical Godot binary after importing the models.

const FRAME := Vector2i(192, 192)
const FRAME_COUNT := 9
const RIDER_VARIANTS := 4
const HORSE := preload("res://assets/equipment/red_hare.glb")
const HALBERD := preload("res://assets/equipment/sky_halberd.glb")
const GUANDAO := preload("res://assets/equipment/green_dragon.glb")

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var canvas := SubViewport.new()
	canvas.size = FRAME * 2
	canvas.transparent_bg = true
	canvas.own_world_3d = true
	canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(canvas)
	var camera := Camera3D.new()
	canvas.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.9
	var focus := Vector3(0, 1.68, 0)
	camera.position = focus + Vector3(2.6, 3.4, 10.2)
	camera.look_at(focus)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#e4dae5")
	world.environment.ambient_light_energy = 0.69
	canvas.add_child(world)
	for settings in [[Vector3(-40, -27, -15), Color("#fff2df"), 2.2],
			[Vector3(-25, 144, 0), Color("#bce4fa"), 1.45]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = settings[0]
		lamp.light_color = settings[1]
		lamp.light_energy = settings[2]
		canvas.add_child(lamp)

	var atlas := Image.create(FRAME.x * FRAME_COUNT, FRAME.y * RIDER_VARIANTS, false, Image.FORMAT_RGBA8)
	for row in range(RIDER_VARIANTS):
		var mount := Node3D.new()
		canvas.add_child(mount)
		var horse := HORSE.instantiate() as Node3D
		mount.add_child(horse)
		var rider := _rider(row % 2, row >= 2)
		mount.add_child(rider)
		await process_frame
		for frame in range(FRAME_COUNT):
			_pose(mount, horse, rider, frame)
			await RenderingServer.frame_post_draw
			var sprite := canvas.get_texture().get_image()
			sprite.resize(FRAME.x, FRAME.y, Image.INTERPOLATE_LANCZOS)
			atlas.blit_rect(sprite, Rect2i(Vector2i.ZERO, FRAME), Vector2i(frame * FRAME.x, row * FRAME.y))
		mount.queue_free()
		await process_frame
	assert(atlas.save_png("res://assets/equipment/red_hare_battle.png") == OK)
	print("Baked mounted melee and bow variants with idle, gallop, and stop frames.")
	quit()

func _rider(row: int, has_bow: bool) -> Node3D:
	var rider := Node3D.new()
	rider.position = Vector3(-0.18, 1.64, 0)
	var cloth := Color("#4b273c") if row == 0 else Color("#1f6747")
	var armor := Color("#596879") if row == 0 else Color("#3c565a")
	var metal := Color("#c4a260")
	var skin := Color("#b67f5b") if row == 0 else Color("#ad6548")
	_piece(rider, Vector3(0.0, .33, 0), Vector3(.20,.36,.25), cloth, true)
	_piece(rider, Vector3(.08, .43, 0), Vector3(.15,.26,.24), armor, false)
	_piece(rider, Vector3(.09, .81, 0), Vector3(.138,.162,.13), skin, true)
	_piece(rider, Vector3(.035, .94, 0), Vector3(.16,.105,.157), armor if row == 0 else cloth, true)
	_piece(rider, Vector3(.075, .86, .002), Vector3(.175,.022,.157), metal, false)
	for side in [-1.0, 1.0]:
		_piece(rider, Vector3(.0, .49, .235 * side), Vector3(.18,.11,.12), armor, true)
		_limb(rider, Vector3(.02,.45,.25*side), Vector3(.39,.29,.23*side), .071, armor)
		_piece(rider, Vector3(.39,.29,.23 * side), Vector3(.065,.055,.057), skin, true)
		_limb(rider, Vector3(-.07,.15,.21*side), Vector3(.09,-.12,.35*side), .115, cloth)
		_limb(rider, Vector3(.08,-.08,.35*side), Vector3(.06,-.54,.37*side), .070, armor)
	if row == 0:
		_limb(rider, Vector3(0,.99,0), Vector3(-.29,1.29,.02), .033, Color("#8d2b2f"))
		_limb(rider, Vector3(-.15,1.09,0), Vector3(-.50,1.20,.04), .021, Color("#cc403a"))
	else:
		var beard := _piece(rider, Vector3(.171,.66,0), Vector3(.063,.19,.087), Color("#231718"), true)
		beard.rotation.z = -.33
	if has_bow:
		var points := PackedVector3Array([
			Vector3(.49,.025,.34), Vector3(.63,.18,.34), Vector3(.67,.38,.34),
			Vector3(.64,.59,.34), Vector3(.50,.79,.34)
		])
		for index in range(1, points.size()):
			_limb(rider, points[index - 1], points[index], .025, Color("#9d693d"))
		_limb(rider, points[0], points[-1], .009, Color("#ded2b4"))
	else:
		var weapon := (HALBERD if row == 0 else GUANDAO).instantiate() as Node3D
		weapon.position = Vector3(.39,.37,.255)
		weapon.rotation_degrees = Vector3(0, 10, 63 if row == 0 else 69)
		weapon.scale = Vector3.ONE * .63
		rider.add_child(weapon)
	return rider

func _piece(parent: Node3D, at: Vector3, size: Vector3, color: Color, rounded: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if rounded:
		var shape := SphereMesh.new()
		shape.radius = 1.0
		shape.height = 2.0
		shape.radial_segments = 9
		shape.rings = 4
		node.mesh = shape
	else:
		var shape := BoxMesh.new()
		shape.size = Vector3.ONE * 2.0
		node.mesh = shape
	var tint := StandardMaterial3D.new()
	tint.albedo_color = color
	tint.roughness = .69
	node.material_override = tint
	node.position = at
	node.scale = size
	parent.add_child(node)
	return node

func _limb(parent: Node3D, from: Vector3, to: Vector3, width: float, color: Color) -> void:
	var difference := to - from
	var limb := _piece(parent, (from + to) * .5, Vector3(width,difference.length()*.64,width), color, true)
	limb.quaternion = Quaternion(Vector3.UP, difference.normalized())

func _pose(mount: Node3D, horse: Node3D, rider: Node3D, frame: int) -> void:
	var gallop := frame >= 2 and frame < 8
	var brake := frame == 8
	var phase := TAU * (frame - 2) / 6.0
	mount.rotation.z = sin(phase) * .09 if gallop else (.105 if brake else 0.0)
	mount.position.y = .12 + maxf(0.0,cos(phase)) * .13 if gallop else 0.0
	rider.rotation.z = -.23 if gallop else (.17 if brake else -.03 * frame)
	for leg in [["ForeNear",0.0], ["ForeFar",1.65], ["HindNear",3.0], ["HindFar",4.7]]:
		var joint := horse.find_child(leg[0], true, false) as Node3D
		joint.rotation.z = sin(phase + leg[1]) * .68 if gallop else (.23 if brake and leg[1] < 3 else 0.0)
	var tail := horse.find_child("Tail", true, false) as Node3D
	tail.rotation.z = -.55 + sin(phase) * .19 if gallop else -.11 * frame if frame < 2 else -.25
