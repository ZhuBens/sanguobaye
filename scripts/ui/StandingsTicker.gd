extends Button

const HOLD_SECONDS := 3.2
const SCROLL_SECONDS := 0.34
const ROW_HEIGHT := 24.0

var _entries: Array[Dictionary] = []
var _rows: Array[Control] = []
var _active_row := 0
var _entry_index := 0
var _elapsed := 0.0
var _motion: Tween

func _ready() -> void:
	tooltip_text = "依照控城数轮播。点击查看完整势力榜。"
	add_theme_stylebox_override("normal", UITheme.command_surface(7))
	add_theme_stylebox_override("hover", UITheme.surface(Color("#20312c"), UITheme.BRASS, 7, 9))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 1)
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 12.0
	column.offset_right = -12.0
	column.offset_top = 6.0
	column.offset_bottom = -5.0
	var title := Label.new()
	title.text = "势力榜   ›"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", UITheme.BRASS)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(title)
	var viewport := Control.new()
	viewport.clip_contents = true
	viewport.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport.custom_minimum_size.y = ROW_HEIGHT
	column.add_child(viewport)
	for row_id in range(2):
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		viewport.add_child(row)
		for field in ["Rank", "Faction", "Cities"]:
			var caption := Label.new()
			caption.name = field
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			caption.add_theme_font_size_override("font_size", 15)
			caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(caption)
			caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var rank: Label = row.get_node("Rank")
		rank.anchor_right = 0.0
		rank.offset_right = 29.0
		var faction: Label = row.get_node("Faction")
		faction.offset_left = 37.0
		faction.offset_right = -52.0
		faction.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var cities: Label = row.get_node("Cities")
		cities.anchor_left = 1.0
		cities.offset_left = -47.0
		cities.offset_right = 0.0
		cities.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_rows.append(row)
	viewport.resized.connect(func():
		for row in _rows:
			row.size = viewport.size
	)
	for row in _rows:
		row.size = viewport.size
	_set_row(_rows[0], {})
	_rows[1].hide()

func set_standings(standings: Array[Dictionary], player: int) -> void:
	var next: Array[Dictionary] = []
	for entry in standings:
		var owner := int(entry.id)
		var faction := GameManager.ruler_name(owner)
		if owner == player:
			faction += " · 我方"
		next.append({"rank": entry.rank, "faction": faction, "cities": entry.cities,
			"color": CampaignCatalogue.faction_color(owner, player)})
	if next == _entries:
		return
	_entries = next
	if _motion != null:
		_motion.kill()
	_entry_index = 0
	_active_row = 0
	_elapsed = 0.0
	_rows[0].position.y = 0.0
	_rows[0].show()
	_rows[1].hide()
	_set_row(_rows[0], {} if _entries.is_empty() else _entries[0])

func _process(delta: float) -> void:
	if _entries.size() <= 1 or is_hovered():
		return
	if _motion != null and _motion.is_running():
		return
	_elapsed += delta
	if _elapsed < HOLD_SECONDS:
		return
	_elapsed = 0.0
	_entry_index = (_entry_index + 1) % _entries.size()
	var old := _rows[_active_row]
	_active_row = 1 - _active_row
	var next := _rows[_active_row]
	_set_row(next, _entries[_entry_index])
	next.position.y = ROW_HEIGHT
	next.show()
	_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_motion.tween_property(old, "position:y", -ROW_HEIGHT, SCROLL_SECONDS)
	_motion.tween_property(next, "position:y", 0.0, SCROLL_SECONDS)
	_motion.chain().tween_callback(old.hide)

func _set_row(row: Control, entry: Dictionary) -> void:
	row.get_node("Rank").text = "%02d" % int(entry.rank) if not entry.is_empty() else ""
	row.get_node("Faction").text = str(entry.get("faction", "暂无上榜势力"))
	row.get_node("Faction").add_theme_color_override("font_color", entry.get("color", UITheme.MUTED))
	row.get_node("Cities").text = "%d 城" % int(entry.cities) if not entry.is_empty() else ""
