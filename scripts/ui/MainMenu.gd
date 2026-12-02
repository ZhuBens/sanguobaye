extends Control

const OPENING_STYLES := ["单城起兵 · 势力割据", "经营多城 · 后方供给", "调度粮兵 · 南北交锋", "统筹诸城 · 集中突破"]
const SPARK_TEX := preload("res://assets/vfx/kenney/spark_04.png")

@onready var content: Control = $Content
@onready var setup: PanelContainer = $Setup
@onready var resume_button: Button = %Continue
@onready var period_picker: OptionButton = %Period
@onready var faction_picker: OptionButton = %Faction

var factions: Array[Dictionary] = []
var period_buttons: Array[Button] = []
var embers: CPUParticles2D
var difficulty_picker: OptionButton
var logo_rect: TextureRect
var anim_clock := 0.0
var logo_base_y := 0.0
var artwork_base_pos := Vector2.ZERO

func _ready() -> void:
	GameAudio.play_bgm(&"frontier")
	GameAudio.play_ambience(&"")
	theme = UITheme.build()
	_setup_logo_banner()
	_setup_parallax()
	_spawn_menu_embers()
	resume_button.pressed.connect(_resume)
	%Practice.pressed.connect(_choose_practice)
	%Audio.pressed.connect(func(): SettingsDesk.open(self))
	for pace_name in CampaignFinale.PACE_NAMES:
		%CampaignPace.add_item(pace_name)
	%CampaignPace.select(CampaignFinale.Pace.LONG)
	%CampaignPace.item_selected.connect(_update_pace_hint)
	_build_difficulty_picker()
	_update_pace_hint(%CampaignPace.selected)
	var resume_box := UITheme.surface(Color("#141b26f5"), UITheme.GOLD_RIM, 16, 3)
	resume_box.border_width_top = 3
	resume_box.border_width_left = 3
	resume_box.shadow_color = Color("#05070ae8")
	resume_box.shadow_size = 0
	resume_box.shadow_offset = Vector2(4, 4)
	%ResumeCard.add_theme_stylebox_override("panel", resume_box)
	setup.add_theme_stylebox_override("panel", UITheme.command_surface(22))
	period_picker.item_selected.connect(_select_period)
	faction_picker.item_selected.connect(_select_faction)
	%Back.pressed.connect(_show_home)
	%Launch.pressed.connect(_confirm_launch)
	for i in range(CampaignCatalogue.NAMES.size()):
		period_picker.add_item("%d 年 · %s" % [CampaignCatalogue.YEARS[i], CampaignCatalogue.NAMES[i]], i + 1)
		_add_period_card(i)
	UITheme.polish_buttons(self)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	_show_home()

func _exit_tree() -> void:
	if SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)

func _on_settings_changed(_k: String, _v: Variant) -> void:
	if is_instance_valid(embers):
		embers.emitting = not SettingsManager.reduced_motion

func _spawn_menu_embers() -> void:
	embers = CPUParticles2D.new()
	embers.texture = SPARK_TEX
	embers.position = Vector2(1020, 740)
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(460, 120)
	embers.amount = 28
	embers.lifetime = 4.2
	embers.preprocess = 2.0
	embers.direction = Vector2(-0.55, -1.0)
	embers.spread = 28.0
	embers.gravity = Vector2(-12.0, -18.0)
	embers.initial_velocity_min = 24.0
	embers.initial_velocity_max = 62.0
	embers.scale_amount_min = 0.03
	embers.scale_amount_max = 0.085
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	ramp.colors = PackedColorArray([
		Color("#ff9d3b00"), Color("#ffb555cc"), Color("#ff682499"), Color("#ff3b1400")
	])
	embers.color_ramp = ramp
	embers.emitting = not SettingsManager.reduced_motion
	$Artwork.add_child(embers)

func _add_period_card(index: int) -> void:
	var card := Button.new()
	card.custom_minimum_size.y = 118.0
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.tooltip_text = "%s\n%s" % [CampaignCatalogue.NAMES[index], CampaignCatalogue.BRIEFINGS[index]]
	card.pressed.connect(_show_setup.bind(index))
	var card_normal := UITheme.surface(Color("#151c27ee"), UITheme.BORDER, 0, 3)
	card_normal.border_width_top = 3
	card_normal.border_width_bottom = 3
	card_normal.shadow_color = Color("#05070ae0")
	card_normal.shadow_size = 0
	card_normal.shadow_offset = Vector2(3, 3)
	var card_hover := UITheme.surface(Color("#1f2938f8"), UITheme.GOLD_RIM, 0, 3)
	card_hover.border_width_top = 3
	card_hover.border_width_bottom = 3
	card_hover.shadow_color = Color("#ff942e55")
	card_hover.shadow_size = 0
	card_hover.shadow_offset = Vector2(4, 4)
	card.add_theme_stylebox_override("normal", card_normal)
	card.add_theme_stylebox_override("hover", card_hover)
	%Periods.add_child(card)
	period_buttons.append(card)
	var body := VBoxContainer.new()
	card.add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 18.0
	body.offset_right = -18.0
	body.offset_top = 13.0
	body.offset_bottom = -13.0
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_label(body, "%d 年" % CampaignCatalogue.YEARS[index], 15, UITheme.BRASS)
	_card_label(body, CampaignCatalogue.NAMES[index], 26, UITheme.PAPER)
	_card_label(body, OPENING_STYLES[index], 15, UITheme.MUTED)
	card.mouse_entered.connect(func():
		UITheme.reveal(body, 0.75, 0.16)
		if not SettingsManager.reduced_motion:
			var tw := card.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(body, "position:y", -4.0, 0.14)
	)
	card.mouse_exited.connect(func():
		if not SettingsManager.reduced_motion:
			var tw := card.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(body, "position:y", 0.0, 0.14)
	)
	card.focus_entered.connect(func(): UITheme.reveal(body, 0.75, 0.16))

func _card_label(parent: VBoxContainer, caption: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)

func _show_home() -> void:
	setup.hide()
	content.show()
	%ErrorLabel.text = ""
	var preview := SaveManager.campaign_preview()
	var has_save := SaveManager.campaign_exists()
	%ResumeCard.visible = has_save
	resume_button.text = "返回战场  →" if bool(preview.get("in_battle", false)) else "继续战役  →"
	if preview.is_empty():
		%SaveTitle.text = "上次战役"
		%SavePortrait.texture = null
		%SaveSummary.text = "暂时无法读取存档摘要。"
	else:
		var index := clampi(int(preview.get("period", 1)) - 1, 0, CampaignCatalogue.NAMES.size() - 1)
		var ruler := CampaignCatalogue.ruler_display_name(str(preview.get("faction", "")))
		%SavePortrait.texture = RulerPortraits.for_ruler(ruler)
		%SaveTitle.text = "%s  ·  %s" % [ruler, CampaignCatalogue.NAMES[index]]
		var summary := "%d 年 %d 月" % [preview.get("year", 0), preview.get("month", 0)]
		if preview.has("ruler_level"):
			summary += "    ·    君主 %d 级" % int(preview.ruler_level)
		var saved_pace := int(preview.get("finale", {}).get("pace", 0))
		if saved_pace >= 0 and saved_pace < CampaignFinale.PACE_NAMES.size() and saved_pace != CampaignFinale.Pace.STANDARD:
			summary += "    ·    " + CampaignFinale.PACE_NAMES[saved_pace]
		var saved_diff := int(preview.get("difficulty", 0))
		if saved_diff > 0 and saved_diff < GameManager.DIFFICULTY_NAMES.size():
			summary += "    ·    " + GameManager.DIFFICULTY_NAMES[saved_diff]
		var finale: Dictionary = preview.get("finale", {}).get("result", {})
		if CampaignFinale.ROUTE_NAMES.has(finale.get("route", "")):
			summary += "    ·    " + CampaignFinale.ROUTE_NAMES[finale.route]
		%SaveSummary.text = summary
	%SavePortrait.visible = %SavePortrait.texture != null
	UITheme.reveal(content, 0.35, 0.32)
	_play_staggered_cards()
	(resume_button if has_save else period_buttons[0]).grab_focus()

func _setup_logo_banner() -> void:
	var masthead := $Content/Masthead
	for candidate in ["res://assets/ui/game_logo.png", "res://assets/ui/game_logo.jpg"]:
		if ResourceLoader.exists(candidate):
			var tex := load(candidate) as Texture2D
			if tex != null:
				$Content/Masthead/Title.hide()
				logo_rect = TextureRect.new()
				logo_rect.name = "GameLogo"
				logo_rect.texture = tex
				logo_rect.custom_minimum_size = Vector2(510, 198)
				logo_rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
				logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var mat := ShaderMaterial.new()
				mat.shader = load("res://scenes/menu/LogoMatte.gdshader")
				logo_rect.material = mat
				masthead.add_child(logo_rect)
				logo_base_y = masthead.position.y
				return
	$Content/Masthead/Title.add_theme_color_override("font_color", UITheme.BRASS)
	logo_base_y = masthead.position.y

func _setup_parallax() -> void:
	var art := $Artwork
	art.pivot_offset = art.size * 0.5
	art.scale = Vector2(1.03, 1.03)
	artwork_base_pos = art.position

func _process(delta: float) -> void:
	if SettingsManager.reduced_motion:
		return
	anim_clock += delta
	if content.visible:
		$Content/Masthead.position.y = logo_base_y + sin(anim_clock * 1.9) * 3.2
	var vp_size := get_viewport_rect().size
	if vp_size.x > 1.0 and vp_size.y > 1.0:
		var norm := (get_viewport().get_mouse_position() / vp_size - Vector2(0.5, 0.5)) * 2.0
		var target_pos := artwork_base_pos - Vector2(norm.x * 10.0, norm.y * 6.0)
		$Artwork.position = $Artwork.position.lerp(target_pos, 1.0 - exp(-delta * 6.0))

func _play_staggered_cards() -> void:
	if SettingsManager.reduced_motion:
		return
	for i in range(period_buttons.size()):
		var btn := period_buttons[i]
		btn.modulate.a = 0.0
		var tw := btn.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.06 * i)
		tw.tween_property(btn, "modulate:a", 1.0, 0.26)

func _show_setup(index: int) -> void:
	content.hide()
	setup.show()
	%SetupError.text = ""
	period_picker.select(index)
	_select_period(index)
	UITheme.reveal(setup)
	period_picker.grab_focus()

func _select_period(index: int) -> void:
	factions = CampaignCatalogue.factions_for(index + 1)
	faction_picker.clear()
	var recommended := 0
	for i in range(factions.size()):
		var faction := factions[i]
		var is_recommended: bool = int(faction.id) == CampaignCatalogue.RECOMMENDED[index]
		faction_picker.add_item("%s · %d 城%s" % [faction.name, faction.cities.size(),
			" · 推荐" if is_recommended else ""], int(faction.id))
		if is_recommended:
			recommended = i
	%Briefing.text = CampaignCatalogue.BRIEFINGS[index]
	%Launch.disabled = factions.is_empty()
	if factions.is_empty():
		%Opening.text = "当前剧本数据无法载入。"
		%RulerPortrait.texture = null
	else:
		faction_picker.select(recommended)
		_select_faction(recommended)

func _select_faction(index: int) -> void:
	var faction := factions[index]
	%RulerPortrait.texture = ArchiveArt.ruler(faction.name)
	UITheme.reveal(%RulerPortrait)
	var names: Array = faction.cities
	var displayed := "、".join(names.slice(0, 5))
	if names.size() > 5:
		displayed += "等 %d 城" % names.size()
	%Opening.text = "开局领地  %s\n阶段目标  控制 %d 座城，随后开启终局。%s" % [displayed,
		CampaignCatalogue.opening_goal(names.size()), "单城起步，优先扩军。" if names.size() == 1 else ""]

func _resume() -> void:
	var scene: String = GameManager.resume_campaign()
	if scene.is_empty():
		%ErrorLabel.text = "读档失败。可以新建战役，原存档会在确认后才替换。"
		return
	SceneManager.goto_scene(scene)

func _choose_practice() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "战场演练"
	dialog.dialog_text = "部队已在汉中城外集结。练习移动、撞门和射箭，结束后可直接回首页。"
	dialog.ok_button_text = "骑兵与弓兵"
	dialog.cancel_button_text = "返回"
	dialog.add_button("步兵与弓兵", true, "infantry")
	dialog.dialog_autowrap = true
	dialog.transient = true
	dialog.exclusive = true
	dialog.theme = theme
	add_child(dialog)
	dialog.confirmed.connect(_launch_practice.bind(0))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.custom_action.connect(func(_action):
		dialog.queue_free()
		_launch_practice(1)
	)
	dialog.canceled.connect(dialog.queue_free)
	UITheme.show_window(dialog, Vector2i(530, 190))

func _launch_practice(front_type: int) -> void:
	if GameManager.start_training_battle(front_type):
		SceneManager.goto_scene("battle")
	else:
		%ErrorLabel.text = "演练无法载入，请检查战役数据。"

func _build_difficulty_picker() -> void:
	var pace_parent := %CampaignPace.get_parent()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lbl := Label.new()
	lbl.text = "战役难度"
	lbl.custom_minimum_size.x = 74
	lbl.add_theme_color_override("font_color", UITheme.BRASS)
	row.add_child(lbl)
	difficulty_picker = OptionButton.new()
	difficulty_picker.name = "CampaignDifficulty"
	difficulty_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	difficulty_picker.custom_minimum_size.y = 36
	for diff_name in GameManager.DIFFICULTY_NAMES:
		difficulty_picker.add_item(diff_name)
	difficulty_picker.select(GameManager.Difficulty.NORMAL)
	difficulty_picker.item_selected.connect(func(_idx): _update_pace_hint(%CampaignPace.selected))
	row.add_child(difficulty_picker)
	pace_parent.add_child(row)
	pace_parent.move_child(row, %CampaignPace.get_index() + 1)

func _update_pace_hint(pace: int) -> void:
	var pace_text := "标准终局可通过扩张领地，或治理州郡获胜。"
	if pace == CampaignFinale.Pace.LONG:
		pace_text = "长线终局须稳守重镇，或连续四次月结维持安定。"
	elif pace == CampaignFinale.Pace.CONQUEST:
		pace_text = "霸业一统：须攻克全部核心重镇并统一全图，或连续六月维持大片州郡安定。"
	var diff := difficulty_picker.selected if difficulty_picker != null else 0
	var diff_note := "" if diff == 0 else (" 铁血困难：诸侯更易联军反扑。" if diff == 1 else " 废土炼狱：强敌高频双线反攻，考验防线调度。")
	%PaceHint.text = pace_text + diff_note

func _confirm_launch() -> void:
	if SaveManager.campaign_exists():
		var dialog := ConfirmationDialog.new()
		dialog.title = "新建战役"
		dialog.dialog_text = "开始新战役会替换当前续玩档。确定开始吗？"
		dialog.ok_button_text = "开始新战役"
		dialog.cancel_button_text = "保留当前战役"
		dialog.dialog_autowrap = true
		dialog.transient = true
		dialog.exclusive = true
		dialog.theme = theme
		add_child(dialog)
		dialog.confirmed.connect(_launch)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.canceled.connect(dialog.queue_free)
		UITheme.show_window(dialog, Vector2i(520, 170))
	else:
		_launch()

func _launch() -> void:
	var diff := difficulty_picker.selected if difficulty_picker != null else GameManager.Difficulty.NORMAL
	if not GameManager.start_new_game(period_picker.get_selected_id(), faction_picker.get_selected_id(), %Tutorial.button_pressed, %CampaignPace.selected, diff):
		%SetupError.text = "无法载入战役，请检查游戏数据和原生扩展。"
		return
	if not GameManager.save_campaign(true):
		%SetupError.text = "首份存档写入失败。请检查存储空间和写入权限，再试一次。"
		return
	GameAudio.play_sfx(&"war_horn", -4.0)
	SceneManager.goto_scene("world")
