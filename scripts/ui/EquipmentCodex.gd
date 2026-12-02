extends DetailWindow
class_name EquipmentCodex

const MODEL_PATHS := {
	0: "sky_halberd.glb",
	1: "seven_star_dagger.glb",
	2: "green_dragon.glb",
	3: "serpent_spear.glb",
	4: "twin_swords.glb",
	5: "tri_point_blade.glb",
	6: "twin_halberds.glb",
	7: "heaven_sword.glb",
	8: "azure_sword.glb",
	9: "moon_spear.glb",
	10: "ancient_blade.glb",
	-1: "red_hare.glb",
	-2: "iron_bow.glb",
}
const WEAPON_TYPES := ["长戟", "宝刀", "长柄大刀", "长矛", "双剑", "三尖两刃刀", "双铁戟", "佩剑", "青釭剑", "长枪", "古锭刀"]
const TREASURE := -1
const STANDARD_BOW := -2

var entries: Array[Dictionary] = []
var title_label := Label.new()
var tags := Label.new()
var details := Label.new()
var spec_type_val := Label.new()
var spec_power_val := Label.new()
var spec_power_bar := ProgressBar.new()
var spec_relic_val := Label.new()
var model_frame := PanelContainer.new()
var preview := SubViewportContainer.new()
var view := SubViewport.new()
var rig := Node3D.new()
var pedestal := Node3D.new()
var camera := Camera3D.new()
var notice := Label.new()
var drag := false
var target_yaw := 0.0
var target_pitch := 0.0
var current_yaw := 0.0
var current_pitch := 0.0
var auto_spin := true
var spin_toggle := Button.new()
var rotation_buttons: Array[Button] = []
var selected_index := 0
var grant_card := PanelContainer.new()
var grant_status := Label.new()
var grant_picker := OptionButton.new()
var grant_btn := Button.new()
var unequip_btn := Button.new()
var grant_controls_row := HBoxContainer.new()

func _ready() -> void:
	build_page("废土军械库 · 武器大全与名马")

	# Top Relic Collection Resonance Bar
	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.JADE, UITheme.INK, 10, 3))
	content.add_child(top_bar)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	top_bar.add_child(top_row)
	var count := GameManager.captured_relics.size()
	var col_lbl := Label.new()
	col_lbl.text = "神兵库收录进度  %d / 13" % count
	col_lbl.add_theme_font_size_override("font_size", 15)
	col_lbl.add_theme_color_override("font_color", UITheme.JADE)
	top_row.add_child(col_lbl)
	var col_bar := ProgressBar.new()
	col_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col_bar.custom_minimum_size.y = 10
	col_bar.max_value = 13
	col_bar.value = count
	col_bar.show_percentage = false
	top_row.add_child(col_bar)
	var morale_lbl := Label.new()
	morale_lbl.text = "全军开局士气共鸣 +%d" % GameManager.relic_morale_bonus()
	morale_lbl.add_theme_font_size_override("font_size", 14)
	morale_lbl.add_theme_color_override("font_color", UITheme.BRASS)
	top_row.add_child(morale_lbl)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 18)
	content.add_child(columns)

	var list := section_list()
	columns.add_child(list)
	entries.append({"id": TREASURE, "name": "赤兔马"})
	entries.append_array(GameManager.bridge.get_weapons())
	entries.append({"id": STANDARD_BOW, "name": "制式铁胎弓", "bonus": 0})
	for entry: Dictionary in entries:
		var owned_mark := "★ " if int(entry.id) in GameManager.captured_relics else "· "
		list.add_item(owned_mark + str(entry.name))

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)

	# Title + Highlight Tag Row
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	body.add_child(title_row)
	title_label.theme_type_variation = &"DisplayLabel"
	title_label.add_theme_font_size_override("font_size", 26)
	title_label.add_theme_color_override("font_color", UITheme.BRASS)
	title_row.add_child(title_label)
	var tag_pill := PanelContainer.new()
	tag_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag_pill.add_theme_stylebox_override("panel", UITheme.badge_surface(UITheme.GOLD_RIM, 10, 5))
	title_row.add_child(tag_pill)
	tags.add_theme_color_override("font_color", UITheme.PAPER)
	tags.add_theme_font_size_override("font_size", 14)
	tags.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag_pill.add_child(tags)

	# Wasteland 3D Armory Turntable Viewport
	var frame_box := UITheme.card_surface(UITheme.GOLD_RIM, Color("#070a0f"), 6, 3)
	model_frame.add_theme_stylebox_override("panel", frame_box)
	body.add_child(model_frame)
	model_frame.add_child(preview)
	preview.stretch = true
	preview.add_child(view)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	preview.gui_input.connect(_rotate_preview)
	_setup_model_view()

	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.add_theme_color_override("font_color", UITheme.MUTED)
	model_frame.add_child(notice)

	# 3D Inspection Controls
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	body.add_child(tools)
	var hint := Label.new()
	hint.text = "左键拖拽 360° 检视模型 · 废土工业三点光影"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_color_override("font_color", UITheme.MUTED)
	hint.add_theme_font_size_override("font_size", 13)
	tools.add_child(hint)
	spin_toggle.text = "自动旋转：开"
	spin_toggle.custom_minimum_size.y = 34
	spin_toggle.pressed.connect(func():
		auto_spin = not auto_spin
		spin_toggle.text = "自动旋转：开" if auto_spin else "自动旋转：关"
	)
	tools.add_child(spin_toggle)
	rotation_buttons.append(spin_toggle)
	for step in [-1, 1]:
		var turn := Button.new()
		turn.text = "左转" if step < 0 else "右转"
		turn.custom_minimum_size = Vector2(74, 34)
		turn.add_theme_font_size_override("font_size", 14)
		turn.pressed.connect(func():
			auto_spin = false
			spin_toggle.text = "自动旋转：关"
			target_yaw += step * PI / 5.0
		)
		tools.add_child(turn)
		rotation_buttons.append(turn)

	# 3-Column Tactical Spec Dashboard
	var specs := HBoxContainer.new()
	specs.add_theme_constant_override("separation", 10)
	body.add_child(specs)

	var c1 := _spec_card(specs, "军械类别", spec_type_val, UITheme.JADE)
	c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var c2 := _spec_card(specs, "武力 / 机动评级", spec_power_val, UITheme.BRASS)
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spec_power_bar.custom_minimum_size.y = 6
	spec_power_bar.max_value = 10
	spec_power_bar.show_percentage = false
	c2.get_child(0).add_child(spec_power_bar)
	var c3 := _spec_card(specs, "神兵库状态", spec_relic_val, UITheme.COL_ACCENT_GREEN)
	c3.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Dynamic Weapon Grant & Unequip Card
	grant_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.BRASS, UITheme.INK, 12, 3))
	body.add_child(grant_card)
	var grant_stack := VBoxContainer.new()
	grant_stack.add_theme_constant_override("separation", 8)
	grant_card.add_child(grant_stack)
	UITheme.make_section_heading(grant_stack, "神兵赏赐与换装", UITheme.BRASS, 15)
	grant_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grant_status.add_theme_font_size_override("font_size", 14)
	grant_status.add_theme_color_override("font_color", UITheme.PAPER)
	grant_stack.add_child(grant_status)
	grant_controls_row.add_theme_constant_override("separation", 8)
	grant_stack.add_child(grant_controls_row)
	grant_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grant_picker.custom_minimum_size.y = 36
	grant_controls_row.add_child(grant_picker)
	grant_btn.text = "赏赐给该武将"
	grant_btn.custom_minimum_size = Vector2(128, 36)
	grant_btn.theme_type_variation = &"PrimaryButton"
	grant_btn.pressed.connect(_on_grant_weapon)
	grant_controls_row.add_child(grant_btn)
	unequip_btn.text = "卸下入库"
	unequip_btn.custom_minimum_size = Vector2(96, 36)
	unequip_btn.pressed.connect(_on_unequip_weapon)
	grant_controls_row.add_child(unequip_btn)

	# Armory Lore & Deployment Card
	var detail_card := PanelContainer.new()
	detail_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.BORDER, UITheme.INK, 14, 3))
	body.add_child(detail_card)
	var detail_stack := VBoxContainer.new()
	detail_stack.add_theme_constant_override("separation", 6)
	detail_card.add_child(detail_stack)
	UITheme.make_section_heading(detail_stack, "实战配发、机制与典籍考据", UITheme.JADE, 15)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_theme_constant_override("line_spacing", 6)
	details.add_theme_font_size_override("font_size", TEXT_SIZE)
	detail_stack.add_child(details)

	list.item_selected.connect(func(idx: int):
		GameAudio.play_ui(&"ui_click", -7.0)
		_select(idx)
	)
	list.select(0)
	_select(0)
	UITheme.polish_buttons(self)

func _spec_card(parent: Control, heading_text: String, val_label: Label, accent: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_surface(accent, UITheme.INK, 10, 3))
	parent.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 3)
	card.add_child(stack)
	var h := Label.new()
	h.text = heading_text
	h.add_theme_font_size_override("font_size", 12)
	h.add_theme_color_override("font_color", UITheme.MUTED)
	stack.add_child(h)
	val_label.add_theme_font_size_override("font_size", 18)
	val_label.add_theme_color_override("font_color", accent)
	stack.add_child(val_label)
	return card

func _setup_model_view() -> void:
	var world := Node3D.new()
	view.add_child(world)
	world.add_child(pedestal)
	world.add_child(rig)
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 34.0

	# Wasteland Gunmetal Armored Turntable Plinth
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.08
	cyl.bottom_radius = 1.28
	cyl.height = 0.16
	cyl.radial_segments = 32
	base.mesh = cyl
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color("#1b222e")
	base_mat.metallic = 0.78
	base_mat.roughness = 0.28
	base.material_override = base_mat
	base.position = Vector3(0.0, -0.09, 0.0)
	pedestal.add_child(base)

	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.04
	torus.outer_radius = 1.11
	torus.rings = 32
	torus.ring_segments = 16
	rim.mesh = torus
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color("#ff942e")
	rim_mat.metallic = 0.85
	rim_mat.roughness = 0.20
	rim_mat.emission_enabled = true
	rim_mat.emission = Color("#ff7b1c")
	rim_mat.emission_energy_multiplier = 0.55
	rim.material_override = rim_mat
	rim.position = Vector3(0.0, -0.01, 0.0)
	pedestal.add_child(rim)

	var inner_ring := MeshInstance3D.new()
	var inner_torus := TorusMesh.new()
	inner_torus.inner_radius = 0.72
	inner_torus.outer_radius = 0.76
	inner_torus.rings = 32
	inner_torus.ring_segments = 12
	inner_ring.mesh = inner_torus
	var cyan_mat := StandardMaterial3D.new()
	cyan_mat.albedo_color = Color("#45d8ff")
	cyan_mat.emission_enabled = true
	cyan_mat.emission = Color("#45d8ff")
	cyan_mat.emission_energy_multiplier = 0.65
	inner_ring.material_override = cyan_mat
	inner_ring.position = Vector3(0.0, 0.0, 0.0)
	pedestal.add_child(inner_ring)

	var ambient := WorldEnvironment.new()
	ambient.environment = Environment.new()
	ambient.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.environment.ambient_light_color = Color("#9fb6cc")
	ambient.environment.ambient_light_energy = 0.62
	world.add_child(ambient)

	# 3-Point Wasteland Industrial Lighting: warm amber key + cyber cyan rim + orange under-bounce
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-36, -34, -14)
	key.light_color = Color("#ffebd2")
	key.light_energy = 2.45
	world.add_child(key)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-22, 146, 0)
	rim_light.light_color = Color("#45d8ff")
	rim_light.light_energy = 1.85
	world.add_child(rim_light)

	var bounce := DirectionalLight3D.new()
	bounce.rotation_degrees = Vector3(48, 35, 0)
	bounce.light_color = Color("#ff8a33")
	bounce.light_energy = 0.85
	world.add_child(bounce)

func _process(delta: float) -> void:
	if not visible or not preview.visible:
		return
	if auto_spin and not drag and not SettingsManager.reduced_motion:
		target_yaw += delta * 0.48
	var blend := 1.0 - exp(-delta * 10.0)
	current_yaw = lerpf(current_yaw, target_yaw, blend)
	current_pitch = lerpf(current_pitch, target_pitch, blend)
	rig.rotation.y = current_yaw
	rig.rotation.x = current_pitch

func _select(index: int) -> void:
	selected_index = index
	var entry := entries[index]
	var id := int(entry.id)
	title_label.text = entry.name
	for child in rig.get_children():
		rig.remove_child(child)
		child.queue_free()
	var path := "res://assets/equipment/" + str(MODEL_PATHS.get(id, ""))
	var has_model := MODEL_PATHS.has(id)
	model_frame.custom_minimum_size.y = 315 if has_model else 67
	preview.visible = has_model
	notice.visible = not has_model
	notice.text = "本版已收录属性"
	for button in rotation_buttons:
		button.visible = has_model
	if has_model and DisplayServer.get_name() != "headless" and ResourceLoader.exists(path):
		var model := load(path) as PackedScene
		if model != null:
			var instance := model.instantiate() as Node3D
			if id != TREASURE:
				instance.rotation_degrees = Vector3(0.0, 0.0, -18.0)
				instance.position = Vector3(0.0, 1.55, 0.0)
			rig.add_child(instance)
	auto_spin = true
	spin_toggle.text = "自动旋转：开"
	target_yaw = -0.35 if id == TREASURE else 0.25
	target_pitch = 0.0
	current_yaw = target_yaw
	current_pitch = 0.0
	rig.rotation = Vector3(0.0, current_yaw, 0.0)
	var focus := Vector3(0.0, 1.15 if id == TREASURE else 1.52, 0.0)
	camera.position = focus + (Vector3(2.4, 1.05, 4.6) if id == TREASURE else Vector3(0.18, 0.32, 5.2))
	camera.look_at(focus)

	var collected := id in GameManager.captured_relics
	spec_relic_val.text = "★ 已缴获（士气+3）" if collected else "未缴获"
	spec_relic_val.add_theme_color_override("font_color", UITheme.COL_ACCENT_GREEN if collected else UITheme.MUTED)
	if id == TREASURE:
		tags.text = "传奇坐骑 · 战场移动 +2 格 · 每月可发动三段奔袭"
		spec_type_val.text = "名马坐骑"
		spec_power_val.text = "机动 +2 / 奔袭"
		spec_power_bar.value = 10
		details.text = _red_hare_details()
	elif id == STANDARD_BOW:
		tags.text = "制式远程弓具 · 弓兵专属 · 射程 3 格"
		spec_type_val.text = "远程弓具"
		spec_power_val.text = "射程 3 格"
		spec_power_bar.value = 5
		details.text = _weapon_details(entry)
	else:
		var bonus := int(entry.get("bonus", 0))
		tags.text = "%s · 近战普攻武力 +%d" % [WEAPON_TYPES[id], bonus]
		spec_type_val.text = WEAPON_TYPES[id]
		spec_power_val.text = "武力 +%d" % bonus
		spec_power_bar.value = clampi(bonus, 1, 10)
		details.text = _weapon_details(entry)
	_refresh_grant_card(entry)

func _rotate_preview(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		drag = event.pressed
		if drag:
			auto_spin = false
			spin_toggle.text = "自动旋转：关"
	elif event is InputEventMouseMotion and drag:
		target_yaw += event.relative.x * 0.014
		target_pitch = clampf(target_pitch + event.relative.y * 0.008, -0.45, 0.45)
	elif event is InputEventScreenDrag:
		auto_spin = false
		spin_toggle.text = "自动旋转：关"
		target_yaw += event.relative.x * 0.014
		target_pitch = clampf(target_pitch + event.relative.y * 0.008, -0.45, 0.45)

func _weapon_details(entry: Dictionary) -> String:
	var collected := int(entry.id) in GameManager.captured_relics
	var relic_line := "神兵库状态 · ★ 已缴获收录（全军战前基础士气 +3，当前总共鸣 +%d）" % GameManager.relic_morale_bonus() \
		if collected else "神兵库状态 · 未缴获（攻克敌方城池或触发古战场遗迹事件可缴获）"
	if int(entry.id) == STANDARD_BOW:
		return "%s\n适用部队 · 弓兵\n实战机制 · 远程射击，按横纵 3 格计算射程，适合城门外远程消耗。\n当前配发 · 武将改编弓兵后自动装配。" % relic_line
	var holder := int(entry.holder)
	var name := str(GameManager.bridge.get_person_info(holder).get("name", "")) if holder >= 0 else ("己方军械库（待赏赐）" if collected else "本剧本未配发")
	if holder >= 0 and not bool(entry.equipped):
		name += "（当前编为弓兵，暂未启用近战兵器）"
	return "%s\n当前持有 · %s\n适用部队 · 步兵 / 骑兵 / 水军等近战部队\n实战机制 · 基础武力叠加武器数值参与面板攻击计算，配合地形与兵种克制可打出高额破阵重击。" % [relic_line, name]

func _red_hare_details() -> String:
	var bridge := GameManager.bridge
	var horse: Dictionary = bridge.get_red_hare()
	if horse.is_empty():
		return ""
	var stage := int(horse.stage)
	var city := _city_name(int(horse.city))
	var holder := "尚无持有者"
	if int(horse.holder) >= 0:
		holder = bridge.get_person_info(int(horse.holder)).name
		if int(horse.city) < 0:
			city = "未驻城"
			for order: Dictionary in bridge.get_travel_orders():
				if not bool(order.preparation) and int(order.actor) == int(horse.holder):
					city = "前往%s途中" % _city_name(int(order.target))
					break
	elif stage == 2 and int(horse.custodian) > 0:
		holder = "%s势力保管" % GameManager.ruler_name(int(horse.custodian))
	elif stage == 3:
		holder = "关羽（历史交接）"
	elif stage == 4:
		holder = "已退场"
	var result := PackedStringArray([
		"当前归属 · %s    所在 · %s" % [holder, city],
		"奔袭规则 · 持有者可沿己方连通路线单队奔袭，最多跨越 3 段道路，每多一段额外耗粮 25。"
	])
	if stage == 2:
		result.append("历史触发 · 200 年起，曹营控制赤兔所在城与许昌，且关羽入曹营即可触发许昌赠马。")
	for event: Dictionary in horse.history:
		var descriptions := ["", "吕布持有", "转入保管", "关羽获赠", "赤兔退场"]
		result.append("%d 年 %02d 月    %s    %s" %
			[event.year, event.month, descriptions[int(event.stage)], _city_name(int(event.city))])
	return "\n".join(result)

func _city_name(id: int) -> String:
	return GameManager.bridge.get_city_info(id).name if id >= 0 else "—"

func _refresh_grant_card(entry: Dictionary) -> void:
	var id := int(entry.id)
	var is_named_weapon := id >= 0 and id < WEAPON_TYPES.size()
	grant_card.visible = is_named_weapon
	if not is_named_weapon:
		return
	var manageable := GameManager.can_manage_weapon(id)
	var holder := int(entry.get("holder", -1))
	var holder_name := str(GameManager.bridge.get_person_info(holder).get("name", "")) if holder >= 0 else ""
	if not manageable:
		grant_status.text = "敌方持有（%s）· 攻克其守城或发掘遗迹缴获后，即可自由赏赐给己方武将。" % (holder_name if not holder_name.is_empty() else "未知")
		grant_controls_row.visible = false
		return
	grant_controls_row.visible = true
	grant_picker.clear()
	var generals := GameManager.player_generals()
	var preselect := 0
	for i in range(generals.size()):
		var g := generals[i]
		grant_picker.add_item("%s · 武力 %d · %s" % [g.name, g.force, g.city], int(g.id))
		if int(g.id) == holder:
			preselect = i
	if not generals.is_empty():
		grant_picker.select(preselect)
	grant_btn.disabled = generals.is_empty()
	unequip_btn.disabled = holder < 0
	if holder >= 0:
		grant_status.text = "当前归属：%s（已可自由换装给其他己方武将或卸下入库）" % holder_name
	else:
		grant_status.text = "当前状态：已入库 · 请选择一名己方武将进行赏赐！"

func _reload_weapon_entry(_weapon_id: int) -> void:
	var fresh: Dictionary = {}
	for w: Dictionary in GameManager.bridge.get_weapons():
		fresh[int(w.id)] = w
	for i in range(entries.size()):
		var eid := int(entries[i].id)
		if fresh.has(eid):
			entries[i] = fresh[eid]
	_select(selected_index)

func _on_grant_weapon() -> void:
	var entry := entries[selected_index]
	var id := int(entry.id)
	if grant_picker.selected < 0:
		return
	var pid := grant_picker.get_selected_id()
	if GameManager.assign_weapon(id, pid):
		GameAudio.play_ui(&"ui_confirm", -4.0)
		_reload_weapon_entry(id)

func _on_unequip_weapon() -> void:
	var entry := entries[selected_index]
	var id := int(entry.id)
	if GameManager.assign_weapon(id, -1):
		GameAudio.play_ui(&"ui_cancel", -4.0)
		_reload_weapon_entry(id)
