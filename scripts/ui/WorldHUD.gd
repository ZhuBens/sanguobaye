extends CanvasLayer
class_name WorldHUD

signal target_changed(city_id: int)
signal map_lens_changed(mode: int)

const CHAPTER_OBJECTIVES := [
	"开垦或招商，充实府库。", "在整军面板征募预备兵，再为武将编队。",
	"选择一座相邻的城池出征，取得首胜。"
]
const ORDER_ERRORS := {
	1: "请先选择有己方武将可执行指令的城池。",
	2: "武将体力不足，可结算本月恢复体力。",
	3: "府库资金不足。",
	4: "已达上限，或城中没有可分配的预备兵。"
}

@onready var end_turn: Button = %EndTurn
@onready var attack: Button = %Attack
@onready var confirm: Button = %Confirm
@onready var destination: OptionButton = %Destination
@onready var targets_row: HBoxContainer = %Targets
@onready var feedback: Label = %Feedback
@onready var city_name: Label = %CityName
@onready var ownership: Label = %Ownership
@onready var actor_label: Label = %Actor
@onready var actor_stats: Label = %ActorStats
@onready var order_buttons: Array[Button] = [%Assart, %Biz, %Muster]

var targets: Array[int] = []
var red_hare_targets := {}
var displayed_city := -1
var displayed_campaign_step := ""
var displayed_ruler := ""
var guide_actions: Array[Button] = []
var docked_military: MilitaryDesk
var month_preview: ConfirmationDialog
var map_lens := StrategyMapLens.Mode.POLITICAL
var quick_develop_btn: Button
var personnel_btn: Button
var diplomacy_btn: Button
var logistics_btn: Button
var archive_btn: Button
var enemy_strike_card: PanelContainer
var enemy_strike_info: Label
var enemy_strike_btn: Button
var enemy_sabotage_morale_btn: Button
var enemy_sabotage_supply_btn: Button
var enemy_strike_source := -1
var specialty_row: HBoxContainer
var specialty_picker: OptionButton

func _ready() -> void:
	$Interface.theme = UITheme.build()
	%GuideCard.add_theme_stylebox_override("panel",
		UITheme.surface(UITheme.PANEL, UITheme.BORDER, 9))
	var overview := UITheme.command_surface(3)
	overview.content_margin_left = 13
	overview.content_margin_right = 13
	%FactionOverview.add_theme_stylebox_override("panel", overview)
	var command := UITheme.command_surface(16)
	command.content_margin_top = 12
	command.content_margin_bottom = 12
	$Interface/Command.add_theme_stylebox_override("panel", command)
	var campaign_surface := UITheme.card_surface(UITheme.GOLD_RIM, Color("#141b26f5"), 11, 3)
	campaign_surface.border_width_left = 4
	%CampaignCard.add_theme_stylebox_override("panel", campaign_surface)
	%CampaignObjectives.pressed.connect(_open_campaign)
	%OpeningTask.pressed.connect(_open_opening_task)
	for view_name in ["势力图", "治理图", "进军图"]:
		%MapLens.add_item(view_name)
	%MapLens.item_selected.connect(_set_map_lens)
	%CityProfile.pressed.connect(_open_city_archive)
	%Settings.pressed.connect(func(): SettingsDesk.open($Interface))
	%Help.pressed.connect(func(): TutorialGuideSystem.open_handbook($Interface))
	%Equipment.pressed.connect(_open_equipment)
	%GuideFocus.pressed.connect(_go_to_training_city)
	%Manage.pressed.connect(_open_management)
	%FactionRuler.pressed.connect(_open_ruler_rank)
	%StandingsTicker.pressed.connect(_open_standings)
	%RivalNews.pressed.connect(_view_latest_rival_move)
	%MarchOrders.pressed.connect(_open_march_orders)
	%SaveReturn.pressed.connect(_save_and_return)
	guide_actions.assign(order_buttons + [attack, confirm, end_turn, %Manage])
	%Assart.pressed.connect(_issue_order.bind(CityManager.OrderCode.ASSART, "开垦", "农业", "farming", false))
	%Biz.pressed.connect(_issue_order.bind(CityManager.OrderCode.ATTRACT_BIZ, "招商", "商业", "commerce", false))
	quick_develop_btn = Button.new()
	quick_develop_btn.name = "QuickDevelop"
	quick_develop_btn.text = "一键发展"
	quick_develop_btn.custom_minimum_size = Vector2(0, 36)
	quick_develop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick_develop_btn.tooltip_text = "按本城当前资金与太守体力，自动补足农业与商业短板。"
	quick_develop_btn.pressed.connect(_quick_develop_city)
	%Assart.get_parent().add_child(quick_develop_btn)
	var interior_row := %Assart.get_parent()
	var bureau_grid := GridContainer.new()
	bureau_grid.name = "BureauGrid"
	bureau_grid.columns = 2
	bureau_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bureau_grid.add_theme_constant_override("h_separation", 8)
	bureau_grid.add_theme_constant_override("v_separation", 6)
	interior_row.get_parent().add_child(bureau_grid)
	interior_row.get_parent().move_child(bureau_grid, interior_row.get_index() + 1)

	personnel_btn = Button.new()
	personnel_btn.name = "Personnel"
	personnel_btn.text = "人事"
	personnel_btn.clip_text = true
	personnel_btn.custom_minimum_size = Vector2(0, 34)
	personnel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	personnel_btn.tooltip_text = "寻访在野贤才、处置战俘（劝降/释放/赎金）或离间招揽敌将。"
	personnel_btn.pressed.connect(func(): _open_personnel(0 if GameManager.captives.is_empty() else 1))
	bureau_grid.add_child(personnel_btn)

	diplomacy_btn = Button.new()
	diplomacy_btn.name = "Diplomacy"
	diplomacy_btn.text = "外交"
	diplomacy_btn.clip_text = true
	diplomacy_btn.custom_minimum_size = Vector2(0, 34)
	diplomacy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diplomacy_btn.tooltip_text = "赠礼修好、缔结停战或军事同盟、联合夹击及劝降弱小势力。"
	diplomacy_btn.pressed.connect(_open_diplomacy)
	bureau_grid.add_child(diplomacy_btn)

	logistics_btn = Button.new()
	logistics_btn.name = "Logistics"
	logistics_btn.text = "军务"
	logistics_btn.clip_text = true
	logistics_btn.custom_minimum_size = Vector2(0, 34)
	logistics_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logistics_btn.tooltip_text = "开启后勤战区自动内政与运粮托管，或在终局发起会盟决战。"
	logistics_btn.pressed.connect(_open_logistics)
	bureau_grid.add_child(logistics_btn)

	archive_btn = Button.new()
	archive_btn.name = "Archive"
	archive_btn.text = "档案"
	archive_btn.clip_text = true
	archive_btn.custom_minimum_size = Vector2(0, 34)
	archive_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	archive_btn.tooltip_text = "管理 5 个手动命名存档槽位，查看战役编年史、兴衰走势与霸业勋章。"
	archive_btn.pressed.connect(_open_archive)
	bureau_grid.add_child(archive_btn)
	%Scenario.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_build_enemy_strike_card()
	%Muster.pressed.connect(func(): _open_military())
	%Assart.tooltip_text = "消耗 10 金钱和 4 体力，提升农业。"
	%Biz.tooltip_text = "消耗 10 金钱和 4 体力，提升商业。"
	%Muster.tooltip_text = "征募预备兵、买马、编队和补员。"
	attack.pressed.connect(_show_targets)
	confirm.pressed.connect(_confirm_attack)
	destination.item_selected.connect(_on_destination_selected)
	end_turn.pressed.connect(_on_end_turn_pressed)
	month_preview = ConfirmationDialog.new()
	month_preview.name = "MonthPreview"
	month_preview.title = "月结预览"
	month_preview.ok_button_text = "确认结算"
	month_preview.cancel_button_text = "返回地图"
	month_preview.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	month_preview.confirmed.connect(_settle_month)
	$Interface.add_child(month_preview)
	EventBus.city_selected.connect(_on_city_selected)
	EventBus.counterattack_withdrawn.connect(_on_counterattack_withdrawn)
	EventBus.story_updated.connect(_on_story_updated)
	targets_row.hide()
	UITheme.polish_buttons($Interface)
	refresh()
	_present_battle_report.call_deferred()

func refresh() -> void:
	if GameManager.bridge == null or GameManager.bridge.get_city_count() == 0:
		end_turn.disabled = true
		return
	var bridge := GameManager.bridge
	var city_id := GameManager.selected_city
	var same_city := displayed_city == city_id
	var city: Dictionary = bridge.get_city_info(city_id)
	var actor: Dictionary = bridge.get_person_info(GameManager.selected_actor) if GameManager.selected_actor >= 0 else {}
	var ruler := GameManager.faction_name()
	var resources := GameManager.faction_resources()
	var is_ours := GameManager.owns_city(city_id)
	var can_order := CityManager.can_issue_order(city_id, GameManager.selected_actor)
	var owner_id := int(city.get("belong", 0))

	var f_trait := WastelandEvents.faction_trait(ruler)
	%Scenario.text = "%s  /  %s势力 · 【%s】" % [GameManager.campaign_name(), ruler, f_trait.title]
	%Scenario.tooltip_text = "势力特性【%s】：%s" % [f_trait.title, f_trait.desc]
	if displayed_ruler != ruler:
		displayed_ruler = ruler
		var portrait := RulerPortraits.for_ruler(ruler)
		%Manage.icon = portrait
		%Manage.text = "" if portrait != null else "经营"
		%Manage.tooltip_text = "%s · 打开经营总览\n特性【%s】：%s" % [ruler, f_trait.title, f_trait.desc]
	var level := GameManager.ruler_level
	%FactionRuler.text = "%s · %d 级" % [ruler, level]
	%FactionRuler.tooltip_text = "势力特性【%s】：%s" % [f_trait.title, f_trait.desc]
	%RulerPromotion.visible = GameManager.is_ruler_promotion_month()
	if %RulerPromotion.visible:
		UITheme.set_value(%RulerPromotion, "君主晋升至 %d 级" % level, true)
	%FactionCities.text = "%d 座" % resources.cities
	UITheme.set_value(%FactionMoney, str(resources.money), displayed_city >= 0)
	UITheme.set_value(%FactionFood, str(resources.food), displayed_city >= 0)
	UITheme.set_value(%FactionReserve, str(resources.mothball_arms), displayed_city >= 0)
	UITheme.set_value(%FactionHorses, str(resources.horses), displayed_city >= 0)
	UITheme.set_value(%Date, "%d 年 %02d 月" % [bridge.get_year(), bridge.get_month()], displayed_city >= 0)
	var travel_count: int = bridge.get_travel_orders().size()
	%MarchOrders.text = "行军 %d" % travel_count if travel_count > 0 else "行军"
	%MarchOrders.tooltip_text = "查看在途部队、备路进度和通行规则"
	city_name.text = city.get("name", "未知城池")
	if displayed_city != city_id:
		displayed_city = city_id
		var profile := CityAtlas.profile_for(city_name.text)
		%CityArt.texture = CityAtlas.art_for(profile)
		%CityProfile.text = CityAtlas.description(profile) + "  ›"
		UITheme.reveal(%CityArt)
	ownership.text = "己方城池" if is_ours else "无主城池"
	ownership.add_theme_color_override("font_color", UITheme.JADE if is_ours else UITheme.MUTED)
	if not is_ours and owner_id > 0:
		ownership.text = "%s势力" % GameManager.ruler_name(owner_id)
		ownership.add_theme_color_override("font_color", CampaignCatalogue.faction_color(owner_id, GameManager.player_faction))
	UITheme.set_value(%Money, str(city.get("money", 0)), same_city)
	UITheme.set_value(%Food, str(city.get("food", 0)), same_city)
	UITheme.set_value(%Reserve, "%d / %d" % [city.get("mothball_arms", 0), city.get("horses", 0)], same_city)
	_set_meter(%Farm, %FarmLabel, "农业", city.get("farming", 0), city.get("farming_limit", 0), same_city)
	_set_meter(%Commerce, %CommerceLabel, "商业", city.get("commerce", 0), city.get("commerce_limit", 0), same_city)
	var civic := "民忠 %d · 防灾 %d" % [city.people_devotion, city.avoid_calamity]
	if int(city.state) != CityManager.CivicState.NORMAL:
		civic += " · " + CityManager.civic_status(city)
	%PublicOrder.text = "%s\n%s\n%s" % [civic, CityManager.tax_text(city), CityManager.harvest_text(city)]
	%PublicOrder.tooltip_text = ""
	if is_ours and map_lens == StrategyMapLens.Mode.CIVIC:
		var gap := StrategyMapLens.civic_gap(city)
		%PublicOrder.text += "\n" + ("已达安定" if gap.is_empty() else gap)
	if GameManager.operations.occupations.has(str(city_id)):
		ownership.text = "己方 · 新占城"
		ownership.tooltip_text = "现有驻军 %d 人。新占城三个月内更容易遭到反攻。" % CampaignOperations.garrison(bridge, city_id)
	else:
		ownership.tooltip_text = ""
	%PublicOrder.add_theme_color_override("font_color", UITheme.RUST if CityManager.has_calamity_warning(city) else UITheme.MUTED)
	var role := "太守" if int(city.get("satrap_id", -1)) == GameManager.selected_actor else "代管"
	actor_label.text = "%s  ·  %s" % [role, actor.get("name", "")] if can_order else "城池情报"
	if can_order and bool(actor.get("has_red_hare", false)):
		actor_label.text += "  ·  赤兔马"
	actor_stats.text = "体力 %d   带兵 %d / %d" % [actor.get("thew", 0), actor.get("arms", 0), actor.get("max_arms", 0)] \
		if can_order else "选择己方城池下达指令"
	for button in order_buttons:
		button.disabled = not can_order
	if quick_develop_btn != null:
		quick_develop_btn.disabled = not can_order
	if personnel_btn != null:
		var captive_cnt := GameManager.captives.size()
		personnel_btn.text = "人事 · 俘虏 %d" % captive_cnt if captive_cnt > 0 else "人事"
		personnel_btn.theme_type_variation = &"PrimaryButton" if captive_cnt > 0 else &""
		personnel_btn.disabled = not can_order and captive_cnt == 0
	if diplomacy_btn != null:
		var treaty_cnt := CampaignDiplomacy.active_treaty_count(GameManager)
		diplomacy_btn.text = "外交 · %d 约" % treaty_cnt if treaty_cnt > 0 else "外交"
		diplomacy_btn.disabled = int(resources.cities) == 0
	if logistics_btn != null:
		var can_sd := EndgameLogistics.can_trigger_showdown(GameManager)
		var logi_on := EndgameLogistics.is_enabled(GameManager)
		logistics_btn.text = "★ 会盟决战" if can_sd else ("后勤 · 托管中" if logi_on else "军务")
		logistics_btn.theme_type_variation = &"PrimaryButton" if can_sd else &""
		logistics_btn.disabled = int(resources.cities) == 0
	_refresh_enemy_strike_card(city_id, is_ours)
	targets = CityManager.attack_targets(city_id)
	red_hare_targets = CityManager.red_hare_routes(city_id)
	for target: int in red_hare_targets:
		targets.append(target)
	attack.disabled = not can_order or targets.is_empty()
	var sortie: Dictionary = bridge.get_sortie_status()
	var limited := int(sortie.limit) > 0
	attack.text = "取消出征筹备" if targets_row.visible else "筹备出征"
	if limited and not targets_row.visible:
		attack.text += " · %d/%d" % [sortie.remaining, sortie.limit]
	attack.tooltip_text = ""
	if is_ours and targets.is_empty():
		attack.tooltip_text = "此城没有可出征的相邻目标"
	elif limited:
		attack.tooltip_text = "本月剩余出征名额 %d / %d。下次月结恢复。" % [sortie.remaining, sortie.limit]
	end_turn.disabled = int(resources.cities) == 0
	end_turn.text = "领地已失守" if end_turn.disabled else ("应对攻城  →" if GameManager.invasion_due() else "结算本月  →")
	if GameManager.invasion_due():
		end_turn.tooltip_text = "选择本城守军，应对攻城。"
	elif not GameManager.pending_invasion.is_empty():
		end_turn.tooltip_text = "结算后，预警中的敌军将抵达。"
	else:
		end_turn.tooltip_text = "结算收入和体力，其他势力也会行动。"
	if targets_row.visible:
		confirm.disabled = not can_order
		_report("出征前可选择本城的一到两队，确认总耗粮。" if not limited or int(sortie.remaining) > 0 else
			"本月出征名额已用完。仍可安排备路，下月再出征。")

	var story: Dictionary = bridge.get_story_info()
	var owned := int(resources.cities)
	var chapter := int(story.chapter)
	_refresh_campaign(story, owned)
	var assignment := GameManager.operations.opening_status(GameManager)
	%OpeningTask.visible = owned > 0 and not assignment.is_empty() and not GameManager.tutorial.enabled
	if %OpeningTask.visible:
		%OpeningTask.text = str(assignment.title) + (" ✓" if assignment.done else "  →")
	if owned == 0:
		%GuideCard.hide()
	else:
		_refresh_guidance(chapter, city, actor)
	_refresh_rival_intel()
	if not GameManager.pending_invasion.is_empty():
		GameAudio.set_world_mood(&"invasion")
	elif GameManager.coalition_level > 0:
		GameAudio.set_world_mood(&"coalition")
	else:
		GameAudio.set_world_mood(&"normal")

func _refresh_campaign(story: Dictionary, owned: int) -> void:
	var chapter := int(story.chapter)
	var title: String = story.title
	var objective := ""
	var current := chapter + 1
	var goal := 5
	var show_progress := true
	var won := not GameManager.finale.result.is_empty()
	if owned == 0 and not won:
		title = "最后一座城已失守"
		objective = "战役失败，可返回主菜单。"
		show_progress = false
	elif won:
		title = "战役胜利"
		objective = CampaignFinale.ROUTE_NAMES[GameManager.finale.result.route] + (" · 可继续征战" if owned > 0 else " · 领地已失守")
		current = goal
	elif chapter >= 5:
		var status := GameManager.finale.progress(GameManager.bridge, GameManager.owned_cities())
		title = "终局 · 决胜天下"
		objective = "称雄 %d / %d 城  ·  安定 %d / %d 城" % [
			owned, status.military_goal, status.stable, status.stable_goal]
		if int(status.stronghold_goal) > 0:
			objective += "  ·  核心城 %d/%d" % [status.strongholds, status.stronghold_goal]
		current = owned
		goal = status.military_goal
	elif chapter == 4:
		objective = "控制 %d / %d 城，开启终局。" % [owned, story.victory_goal]
		current = owned
		goal = int(story.victory_goal)
	elif chapter == 3:
		objective = "已控制 %d 城。结算本月进入下一章。" % owned if owned >= int(story.expansion_goal) \
			else "控制 %d / %d 座城池，再继续扩张。" % [owned, story.expansion_goal]
		current = owned
		goal = int(story.expansion_goal)
	else:
		objective = CHAPTER_OBJECTIVES[chapter]
	%Chapter.text = title
	%Objective.text = objective
	%CampaignProgress.visible = show_progress
	%CampaignProgress.tooltip_text = "称雄路线领地进度" if chapter >= 5 else "阶段进度"
	%CampaignObjectives.text = "查看胜利结算  →" if won else "查看战役目标  →"
	UITheme.set_meter(%CampaignProgress, current, goal, not displayed_campaign_step.is_empty())
	if title != displayed_campaign_step:
		if not displayed_campaign_step.is_empty():
			if won:
				GameAudio.play_sfx(&"victory", -3.0)
			elif chapter >= 5 and owned > 0:
				GameAudio.play_sfx(&"turn", -3.0)
		UITheme.reveal(%CampaignCard, 0.55, 0.35)
		displayed_campaign_step = title

func _open_city_archive() -> void:
	WorldDialogs.open_city_archive($Interface, GameManager.bridge.get_city_info(GameManager.selected_city), ownership.text)

func _open_campaign() -> void:
	var desk := CampaignDesk.new()
	desk.theme = $Interface.theme
	desk.open_management.connect(func(): _open_management.call_deferred())
	desk.locate_rival.connect(_view_intel_city)
	desk.show_map_lens.connect(_set_map_lens)
	desk.open_assignment.connect(func(): _open_opening_task.call_deferred())
	$Interface.add_child(desk)
	UITheme.show_window(desk, Vector2i(738, 530))

func _open_equipment() -> void:
	var desk := EquipmentCodex.new()
	desk.theme = $Interface.theme
	$Interface.add_child(desk)
	desk.show_page()

func _open_personnel(tab := 0) -> void:
	var desk := PersonnelDesk.new()
	desk.initial_tab = tab
	desk.theme = $Interface.theme
	desk.updated.connect(func(msg: String):
		refresh()
		_report(msg)
	)
	$Interface.add_child(desk)
	desk.show_page()

func _open_diplomacy() -> void:
	var desk := DiplomacyDesk.new()
	desk.theme = $Interface.theme
	desk.updated.connect(func(msg: String):
		refresh()
		_report(msg)
	)
	$Interface.add_child(desk)
	desk.show_page()

func _open_logistics() -> void:
	var desk := LogisticsDesk.new()
	desk.theme = $Interface.theme
	desk.updated.connect(func(msg: String):
		refresh()
		_report(msg)
	)
	desk.launch_showdown.connect(func(src: int, dst: int):
		GameManager.select_city(src)
		_open_military.call_deferred(dst)
	)
	$Interface.add_child(desk)
	desk.show_page()

func _open_archive(tab := 0) -> void:
	var desk := ArchiveChronicleDesk.new()
	desk.initial_tab = tab
	desk.theme = $Interface.theme
	desk.updated.connect(func(msg: String):
		refresh()
		_report(msg)
	)
	desk.campaign_loaded.connect(func(target_scene: String):
		SceneManager.goto_scene(target_scene if not target_scene.is_empty() else "world")
	)
	$Interface.add_child(desk)
	desk.show_page()

func _set_map_lens(mode: int) -> void:
	map_lens = mode
	%MapLens.select(mode)
	match mode:
		StrategyMapLens.Mode.CIVIC:
			%Controls.text = "安  已安定     治  优先治理"
		StrategyMapLens.Mode.MILITARY:
			%Controls.text = "攻  接壤目标     重  敌方重镇     金线  进军道路"
		_:
			%Controls.text = "WASD / 中键 移图    滚轮 缩放"
	_close_targets()
	map_lens_changed.emit(mode)
	refresh()

func _open_opening_task() -> void:
	var task := GameManager.operations.opening_status(GameManager)
	if task.is_empty():
		return
	var city := int(task.city)
	var action := "返回地图"
	if not bool(task.done):
		action = "调拨粮草" if _task_supply_available(task) else "定位城池"
		if task.type == CampaignOperations.DEFEND and GameManager.owns_city(city):
			action = "前往%s整军" % GameManager.bridge.get_city_info(city).name
	var heading := "开局任务 · %s%s" % [task.title, "（已完成）" if task.done else ""]
	var dialog := TutorialGuideSystem.show_dialog($Interface, heading, "\n".join(task.lines), action, Vector2i(550, 195))
	if not bool(task.done):
		dialog.confirmed.connect(func():
			dialog.hide()
			if _task_supply_available(task):
				_view_intel_city(city)
				var remaining := int(GameManager.operations.opening.required) - int(GameManager.operations.opening.delivered)
				_open_food_to.call_deferred(city, remaining)
			else:
				_locate_opening_city(city, str(task.type))
		)
		if task.type == CampaignOperations.DEFEND:
			for post: String in GameManager.operations.opening.posts:
				if int(post) != city:
					dialog.add_button("查看%s" % GameManager.bridge.get_city_info(int(post)).name, true, post)
			dialog.custom_action.connect(func(post: StringName):
				dialog.hide()
				dialog.queue_free()
				_locate_opening_city(int(String(post)), CampaignOperations.DEFEND)
			)

func _locate_opening_city(city: int, type: String) -> void:
	_view_intel_city(city)
	if type == CampaignOperations.DEFEND and GameManager.owns_city(city):
		_open_military.call_deferred()

func _task_supply_available(task: Dictionary) -> bool:
	var city := int(task.supply_city)
	return GameManager.owns_city(city) and not GameManager.bridge.get_supply_destinations(city).is_empty()

func _open_food_to(city: int, suggested_amount := 120) -> void:
	if not GameManager.owns_city(city):
		return
	var bridge := GameManager.bridge
	var routes: Array = bridge.get_supply_destinations(city)
	if routes.is_empty():
		_report("没有经己方城池连通的粮源。", true)
		return
	var source := int(routes[0])
	var best := -1
	for id: int in routes:
		var stock := int(bridge.get_city_info(id).food)
		var score := stock + (65536 if stock >= suggested_amount and not CityManager.has_frontier(id) else 0)
		if score > best:
			source = id
			best = score
	var desk := SupplyTransfer.new()
	desk.initial_city = source
	desk.initial_destination = city
	desk.initial_cargo = SupplyTransfer.CARGO_FIELDS.find("food")
	desk.initial_amount = suggested_amount
	desk.return_text = "返回地图"
	desk.theme = $Interface.theme
	desk.transferred.connect(func(receipt: String): _report(receipt))
	$Interface.add_child(desk)
	UITheme.show_window(desk, Vector2i(600, 400))

func _refresh_rival_intel() -> void:
	var standings := GameManager.faction_standings()
	%StandingsTicker.set_standings(standings, GameManager.player_faction)
	%FactionLead.text = ""
	for entry in standings:
		if entry.id == GameManager.player_faction:
			%FactionLead.text = "我方第 %d 名 · %d 城" % [entry.rank, entry.cities]
			break
	%FactionLead.visible = not %FactionLead.text.is_empty()
	var latest: Array[Dictionary] = GameManager.latest_rival_moves()
	var threat := GameManager.pending_invasion
	if not threat.is_empty():
		var source: Dictionary = GameManager.bridge.get_city_info(int(threat.source))
		var target: Dictionary = GameManager.bridge.get_city_info(int(threat.target))
		var due := GameManager.invasion_due()
		%RivalNews.disabled = false
		var counter := bool(threat.get("counterattack", false))
		var headline := "敌军已到" if due else ("反攻预警" if counter else "军情预警")
		var deadline := int(threat.due) - 1
		%RivalNews.text = "%s · %s → %s · 约 %d 人" % [headline, source.name, target.name, int(threat.troops)]
		%RivalNews.tooltip_text = "%s约 %d 人。%s" % [GameManager.ruler_name(int(threat.owner)),
			int(threat.troops), "点击选择守军" if due else "%d 年 %02d 月到达，可调兵或攻击出发城" % [
				deadline / 12, deadline % 12 + 1]]
		%RivalNews.add_theme_color_override("font_color", UITheme.RUST)
		return
	%RivalNews.remove_theme_color_override("font_color")
	%RivalNews.disabled = latest.is_empty()
	%RivalNews.text = "本月暂无城池易主" if latest.is_empty() else _rival_move_text(latest[0])
	%RivalNews.tooltip_text = "" if latest.is_empty() else "点击定位易主城池"

func _rival_move_text(move: Dictionary) -> String:
	var city: Dictionary = GameManager.bridge.get_city_info(int(move.city))
	var winner := GameManager.ruler_name(int(move.owner))
	var previous := int(move.previous)
	if previous == 0:
		return "%s 占领 %s" % [winner, city.name]
	return "%s 从%s手中夺取 %s" % [winner, GameManager.ruler_name(previous), city.name]

func _view_latest_rival_move() -> void:
	if not GameManager.pending_invasion.is_empty():
		_view_intel_city(int(GameManager.pending_invasion.target))
		if GameManager.invasion_due():
			_open_defense()
		else:
			_report("敌军预计下次月结抵达，可先整军或从邻城调兵。", true)
		return
	var latest := GameManager.latest_rival_moves()
	if not latest.is_empty():
		_view_intel_city(int(latest[0].city))

func _view_intel_city(city_id: int) -> void:
	%Home.pressed.emit()
	GameManager.select_city(city_id)

func _open_march_orders() -> void:
	WorldDialogs.open_march_orders($Interface, _view_intel_city)

func _open_standings() -> void:
	WorldDialogs.open_standings($Interface, _view_intel_city, _rival_move_text)

func _set_meter(bar: ProgressBar, caption: Label, title: String, value: int, limit: int, animate: bool) -> void:
	UITheme.set_meter(bar, value, limit, animate)
	caption.text = "%s   %d / %d" % [title, value, limit]

func _on_city_selected(id: int) -> void:
	if is_instance_valid(docked_military) and docked_military.city_id != id:
		_close_military_dock()
	_close_targets()
	refresh()
	if GameManager.owns_city(GameManager.selected_city):
		_report("此城没有接壤的敌城。" if targets.is_empty() else "")
	else:
		_report("点击地图上的己方城池返回指令面板。")
	if GameManager.checkpoint_failed:
		_report("自动存档失败，可用「保存返回」重试。", true)
	elif GameManager.checkpoint_recovered:
		_report("已从备份恢复战役。")
		GameManager.checkpoint_recovered = false

func _issue_order(kind: int, action: String, stat_name: String, field: String, person_stat: bool, amount := 0) -> void:
	var city_id := GameManager.selected_city
	var actor_id := GameManager.selected_actor
	if not CityManager.can_issue_order(city_id, actor_id):
		_report(ORDER_ERRORS[1], true)
		return
	var bridge := GameManager.bridge
	var before: Dictionary = bridge.get_person_info(actor_id) if person_stat else bridge.get_city_info(city_id)
	var chapter_before: int = bridge.get_story_info().get("chapter", 0)
	var result := CityManager.exec(kind, city_id, actor_id, amount)
	if result != 0:
		_report("%s失败 · %s" % [action, ORDER_ERRORS.get(result, "指令未完成。")], true)
		return
	var after: Dictionary = bridge.get_person_info(actor_id) if person_stat else bridge.get_city_info(city_id)
	var change := int(after.get(field, 0)) - int(before.get(field, 0))
	GameAudio.play_sfx(&"coin_clink" if kind == CityManager.OrderCode.ATTRACT_BIZ else &"farm_rustle", -5.0)
	var message := "%s完成 · %s +%d" % [action, stat_name, change]
	if int(bridge.get_story_info().get("chapter", 0)) != chapter_before:
		message += "，进入下一章。"
	_report(message)

func _show_targets() -> void:
	if targets_row.visible:
		_close_targets()
		refresh()
		_report("已取消出征准备。")
		return
	if targets.is_empty():
		return
	destination.clear()
	for city_id in targets:
		var city: Dictionary = GameManager.bridge.get_city_info(city_id)
		var route: Dictionary = GameManager.bridge.get_route(GameManager.selected_city, city_id, -1)
		var terrain := "赤兔奔袭" if red_hare_targets.has(city_id) else StrategicMarchSystem.route_name(route)
		destination.add_item("%s · %s" % [city.get("name", "未知城池"), terrain], city_id)
	var tutorial := GameManager.tutorial
	var suggested := destination.get_item_index(tutorial.training_target)
	destination.select(suggested if tutorial.enabled and suggested >= 0 else 0)
	targets_row.show()
	_on_destination_selected(destination.selected)

func pick_map_target(city_id: int) -> bool:
	if not targets_row.visible:
		return false
	var index := destination.get_item_index(city_id)
	if index < 0:
		return false
	destination.select(index)
	_on_destination_selected(index)
	return true

func _on_destination_selected(index: int) -> void:
	var city_id := destination.get_item_id(index)
	target_changed.emit(city_id)
	refresh()

func _close_targets() -> void:
	targets_row.hide()
	target_changed.emit(-1)

func _confirm_attack() -> void:
	if not targets_row.visible or destination.selected < 0:
		return
	_open_military(destination.get_selected_id())

func _open_military(target := -1, preferred := -1, defending := false) -> void:
	if not GameManager.owns_city(GameManager.selected_city):
		return
	_close_military_dock()
	var desk := MilitaryDesk.new()
	desk.city_id = GameManager.selected_city
	desk.target_id = target
	desk.defending = defending
	if not defending and red_hare_targets.has(target):
		desk.swift_actor = int(red_hare_targets[target].actor)
	desk.preferred_actor = preferred if preferred >= 0 else GameManager.selected_actor
	desk.theme = $Interface.theme
	desk.muster_requested.connect(_open_military.bind(-1, -1), CONNECT_DEFERRED)
	if target < 0:
		desk.hide()
		desk.dock_host = $Interface/MilitaryDock
		docked_military = desk
		desk.tree_exited.connect(func():
			if docked_military == desk and is_inside_tree():
				_restore_city_panel()
				%Muster.grab_focus()
		)
		$Interface/Command.hide()
		$Interface/MilitaryDock.show()
		$Interface.add_child(desk)
		return
	$Interface.add_child(desk)
	UITheme.show_window(desk, Vector2i(680, 540))

func _close_military_dock() -> void:
	if is_instance_valid(docked_military):
		docked_military.surface.hide()
		docked_military.queue_free()
		_restore_city_panel()

func _restore_city_panel() -> void:
	docked_military = null
	$Interface/MilitaryDock.hide()
	$Interface/Command.show()

func _open_defense() -> void:
	if not GameManager.invasion_due():
		return
	var threat := GameManager.pending_invasion
	_view_intel_city(int(threat.target))
	_open_military(int(threat.source), -1, true)

func _on_end_turn_pressed() -> void:
	_close_military_dock()
	if GameManager.invasion_due():
		_open_defense()
		return
	var notices := _month_notices()
	if notices.is_empty():
		_settle_month()
		return
	month_preview.dialog_text = "月结后预计发生\n\n" + "\n".join(notices)
	UITheme.show_window(month_preview, Vector2i(560, 155 + notices.size() * 26))

func _month_notices() -> PackedStringArray:
	var bridge := GameManager.bridge
	var notices := PackedStringArray()
	var threat := GameManager.pending_invasion
	if not threat.is_empty():
		var source: Dictionary = bridge.get_city_info(int(threat.source))
		var target: Dictionary = bridge.get_city_info(int(threat.target))
		notices.append("敌军将从%s抵达%s，请提前安排守军。" % [source.name, target.name])
	for order: Dictionary in bridge.get_travel_orders():
		if int(order.months) == 1:
			notices.append(StrategicMarchSystem.order_text(bridge, order))
	for id in GameManager.owned_cities():
		var city: Dictionary = bridge.get_city_info(id)
		if CityManager.has_calamity_warning(city):
			var loss := int(city.base_harvest) - int(city.forecast_harvest)
			notices.append("%s%s · 下季预计少收 %d 粮" % [city.name, CityManager.civic_status(city), loss])
	if notices.size() > 8:
		var extra := notices.size() - 7
		notices.resize(7)
		notices.append("另有 %d 项预警或行军，可在城池面板及「行军」查看。" % extra)
	return notices

func _settle_month() -> void:
	if GameManager.invasion_due():
		_open_defense()
		return
	var bridge := GameManager.bridge
	var city_id := GameManager.selected_city
	var actor_id := GameManager.selected_actor
	var old_date: String = %Date.text
	var before: Dictionary = bridge.get_city_info(city_id)
	var old_actor: Dictionary = bridge.get_person_info(actor_id) if actor_id >= 0 else {}
	var orders_before: Array = bridge.get_travel_orders()
	_close_targets()
	TimeManager.advance_month()
	if %Date.text == old_date:
		_report("当前无法结算本月。", true)
		return
	var after: Dictionary = bridge.get_city_info(city_id)
	var message := "本城月结 · 府库 %+d，存粮 %+d" % [int(after.money) - int(before.money),
		int(after.food) - int(before.food)]
	if actor_id >= 0:
		var actor: Dictionary = bridge.get_person_info(actor_id)
		message += "，体力 %+d" % (int(actor.thew) - int(old_actor.thew))
	var arrival := 0
	var diverted := 0
	for order: Dictionary in orders_before:
		if not bool(order.preparation) and int(order.months) == 1:
			var stationed_at := int(bridge.get_person_info(int(order.actor)).station)
			arrival += int(stationed_at == int(order.target))
			diverted += int(stationed_at != int(order.target))
	if arrival > 0:
		message += "，%d 队抵达" % arrival
	if diverted > 0:
		message += "，%d 队因路线易主改道" % diverted
	var civic_updates: PackedStringArray = []
	for id in GameManager.owned_cities():
		var city: Dictionary = bridge.get_city_info(id)
		if CityManager.has_calamity_warning(city):
			var loss := int(city.base_harvest) - int(city.forecast_harvest)
			civic_updates.append("%s%s，预计少收 %d 粮。" % [city.name, CityManager.civic_status(city), loss])
		elif int(bridge.get_month()) % 3 == 1:
			var loss := int(GameManager.latest_harvest_losses.get(str(id), 0))
			if loss > 0:
				civic_updates.append("%s本季因灾少收 %d 粮。" % [city.name, loss])
	if not GameManager.pending_invasion.is_empty() and not GameManager.invasion_due():
		civic_updates.append("边境收到敌军出征预警。点击「诸侯动向」查看。")
	var coalition_msg := WastelandEvents.evaluate_coalition(GameManager)
	if not coalition_msg.is_empty():
		civic_updates.append(coalition_msg)
	if not civic_updates.is_empty():
		message += "。\n" + "\n".join(civic_updates)
	_report(message if not civic_updates.is_empty() else message + "。", not civic_updates.is_empty())
	if GameManager.invasion_due():
		_open_defense()
		return
	var q_event := WastelandEvents.roll_quarterly_event(GameManager)
	if not q_event.is_empty():
		GameManager.pending_quarter_event = q_event
		if DisplayServer.get_name() != "headless":
			_show_quarterly_event(q_event)

func _report(message: String, failed := false) -> void:
	UITheme.set_value(feedback, message, not message.is_empty())
	feedback.visible = not message.is_empty()
	feedback.add_theme_color_override("font_color", UITheme.RUST if failed else UITheme.BRASS)

func _refresh_guidance(chapter: int, city: Dictionary, actor: Dictionary) -> void:
	var tutorial := GameManager.tutorial
	%GuideCard.visible = tutorial.enabled
	if not tutorial.enabled:
		for button in guide_actions:
			button.theme_type_variation = &"PrimaryButton" if button == end_turn or button == confirm else &""
		return
	var training_city: Dictionary = GameManager.bridge.get_city_info(tutorial.training_city)
	var training_name: String = training_city.get("name", "己方城池")
	var next_button: Button = null
	var title := ""
	var hint := ""
	var needs_troops := int(actor.get("arms", 0)) < 300 and not targets.is_empty()
	var needs_training_city := chapter <= 2 and GameManager.owns_city(tutorial.training_city) \
		and GameManager.selected_city != tutorial.training_city
	%GuideFocus.visible = needs_training_city
	%GuideFocus.text = "回到%s" % training_name
	if needs_training_city:
		title = "新手引导 · 返回前线"
		hint = "从%s继续当前目标。" % training_name
	elif chapter == 0:
		title = "新手 1 / 4 · 发展城池"
		next_button = %Assart if int(city.get("farming", 0)) < int(city.get("farming_limit", 0)) else %Biz
		hint = "点「%s」提升城池产出。青色底圈是己方。" % next_button.text
		if int(actor.get("thew", 0)) < 4 or int(city.get("money", 0)) < 10:
			hint = "结算本月，获得收入并恢复武将体力。"
			next_button = end_turn
	elif chapter == 1 or (chapter == 2 and needs_troops):
		title = "新手 2 / 4 · 征兵后再配兵"
		hint = "点「整军」，先征募预备兵，再用「推荐步弓编队」整军。"
		if GameManager.bridge.get_city_commanders(GameManager.selected_city).size() < 2:
			hint = "点「整军」，征募预备兵并编成步兵。只带一队也能攻城。"
		if chapter >= 2:
			hint = "点「整军」补充前线部队，再选出征目标。"
		next_button = %Muster
		if int(city.get("money", 0)) < 1 and int(city.get("mothball_arms", 0)) == 0:
			hint = "先结算本月补充府库，再去整军。"
			next_button = end_turn
	else:
		title = "新手 3 / 4 · 选择攻城目标"
		if targets_row.visible:
			hint = "点击「出征编队」，查看参战队伍和粮耗。" if not confirm.disabled \
				else "兵力或粮草不足。点君主头像调拨粮草。"
			next_button = confirm if not confirm.disabled else %Manage
		elif not targets.is_empty():
			hint = "点「筹备出征」，从前线攻打一座相邻城池。"
			next_button = attack
		else:
			hint = "先点一座与其他势力接壤的青色城池。"
	%GuideTitle.text = title
	%GuideHint.text = hint
	for button in guide_actions:
		button.theme_type_variation = &"PrimaryButton" if button == next_button and not button.disabled else &""

func _go_to_training_city() -> void:
	var city := GameManager.tutorial.training_city
	if GameManager.owns_city(city):
		GameManager.select_city(city)
		get_parent()._reset_view()

func _present_battle_report() -> void:
	var report := ArmyManager.campaign_report
	if report.is_empty():
		return
	var victory := int(report.result) == 1
	var resupply_city := int(report.get("resupply_city", report.target if victory else GameManager.selected_city))
	var lines: PackedStringArray = ["%s → %s" % [report.source_name, report.target_name], ""]
	var first_loss := -1
	for squad: Dictionary in report.get("squads", []):
		var row := "%s · %s    出战 %d，剩余 %d，损失 %d" % [
			squad.name, BattlePiece.troop_name(int(squad.type)), squad.initial, squad.remaining, squad.loss
		]
		if int(squad.horses_lost) > 0:
			row += "，失马 %d" % int(squad.horses_lost)
		lines.append(row)
		if first_loss < 0 and int(squad.loss) > 0:
			first_loss = int(squad.id)
	if lines.size() == 2:
		lines.append("%s出战 %d 人，损失 %d 人，剩余 %d 人。" % [
			report.commander_name, report.initial_arms, report.casualties, report.remaining_arms
		])
	lines.append("")
	var can_resupply := GameManager.owns_city(resupply_city)
	var occupied := can_resupply and bool(report.get("occupied", false))
	var limited := int(GameManager.bridge.get_sortie_status().limit) > 0
	if occupied:
		GameManager.select_city(resupply_city)
		var city: Dictionary = GameManager.bridge.get_city_info(resupply_city)
		lines.append("接管%s · 民忠 %d · 驻军 %d · 存粮 %d · 预备兵 %d" % [
			city.name, city.people_devotion, CampaignOperations.garrison(GameManager.bridge, resupply_city), city.food, city.mothball_arms])
		var relic_name := str(report.get("captured_relic", ""))
		if not relic_name.is_empty():
			lines.append("★ 战利品 · 缴获神兵【%s】（神兵库 %d / 13，全军士气 +%d）" % [relic_name, GameManager.captured_relics.size(), GameManager.relic_morale_bonus()])
		var captured_captives: Array = report.get("captured_captives", [])
		if not captured_captives.is_empty():
			lines.append("★ 俘虏敌将 · %s（可前往人事窗口劝降、释放或索要赎金）" % "、".join(PackedStringArray(captured_captives)))
		if bool(report.get("showdown_won", false)):
			lines.append("★ 会盟大捷 · 荡平反霸联军主城，天下归心！")
		var threat := GameManager.pending_invasion
		if int(threat.get("target", -1)) == resupply_city:
			lines.append("军情 · %s约 %d 人，下次月结抵达。" % [GameManager.ruler_name(int(threat.owner)), threat.troops])
		lines.append("参战部队下月恢复出征。可先整军、调粮或准备下一条行军路线。" if limited else
			"可留守补员、从连通城池调粮，或继续出征。")
	elif can_resupply:
		lines.append("到%s按各队损失补员。" % GameManager.bridge.get_city_info(resupply_city).name)
	elif bool(report.get("defending", false)):
		lines.append("我方领地已失守。")
	var can_continue := occupied and not CityManager.attack_targets(resupply_city).is_empty() \
		and CityManager.can_issue_order(resupply_city, GameManager.actor_for_city(resupply_city))
	var action := "返回地图"
	if can_continue:
		action = "筹备下一战" if limited else "继续出征"
	if can_resupply and not occupied:
		action = "前往整军"
	var dialog := TutorialGuideSystem.show_dialog($Interface, "接管城池 · " + report.title if occupied else report.title,
		"\n".join(lines), action)
	if occupied:
		dialog.add_button("留守整军", true, "garrison")
		var supply := dialog.add_button("调拨粮草", true, "supply")
		supply.disabled = GameManager.bridge.get_supply_destinations(resupply_city).is_empty()
		var captured_list: Array = report.get("captured_captives", [])
		if not captured_list.is_empty():
			dialog.add_button("处置俘虏", true, "captives")
		dialog.custom_action.connect(func(action: StringName):
			dialog.hide()
			dialog.queue_free()
			_acknowledge_report()
			if action == &"garrison":
				_open_military.call_deferred(-1, first_loss)
			elif action == &"supply":
				_open_food_to.call_deferred(resupply_city)
			elif action == &"captives":
				_open_personnel.call_deferred(1)
		)
	dialog.confirmed.connect(func():
		dialog.hide()
		if can_resupply:
			GameManager.select_city(resupply_city)
		_acknowledge_report()
		if can_continue:
			_show_targets.call_deferred()
		elif can_resupply and not occupied:
			_open_military.call_deferred(-1, first_loss)
	)
	dialog.canceled.connect(_acknowledge_report)

func _acknowledge_report() -> void:
	ArmyManager.campaign_report = {}
	GameManager.save_campaign()

func _open_management() -> void:
	var desk := ManagementDesk.new()
	desk.city_id = GameManager.selected_city
	desk.theme = $Interface.theme
	$Interface.add_child(desk)
	UITheme.show_window(desk, Vector2i(1160, 670))

func _open_ruler_rank() -> void:
	var desk := RulerRankDesk.new()
	desk.theme = $Interface.theme
	$Interface.add_child(desk)
	desk.show_page()

func _build_enemy_strike_card() -> void:
	enemy_strike_card = PanelContainer.new()
	enemy_strike_card.name = "EnemyStrikeCard"
	enemy_strike_card.visible = false
	var box_style := UITheme.card_surface(UITheme.RUST, UITheme.INK, 10, 3)
	box_style.border_width_left = 4
	enemy_strike_card.add_theme_stylebox_override("panel", box_style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	enemy_strike_card.add_child(stack)
	UITheme.make_section_heading(stack, "快捷攻城与计略", UITheme.RUST, 14)
	enemy_strike_info = Label.new()
	enemy_strike_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	enemy_strike_info.add_theme_font_size_override("font_size", 13)
	enemy_strike_info.add_theme_color_override("font_color", UITheme.PAPER)
	stack.add_child(enemy_strike_info)
	enemy_strike_btn = Button.new()
	enemy_strike_btn.name = "QuickStrike"
	enemy_strike_btn.custom_minimum_size = Vector2(0, 40)
	enemy_strike_btn.theme_type_variation = &"PrimaryButton"
	enemy_strike_btn.pressed.connect(_quick_strike_enemy_city)
	stack.add_child(enemy_strike_btn)
	var strat_row := HBoxContainer.new()
	strat_row.add_theme_constant_override("separation", 6)
	stack.add_child(strat_row)
	enemy_sabotage_morale_btn = Button.new()
	enemy_sabotage_morale_btn.text = "计略 · 扰乱士气"
	enemy_sabotage_morale_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_sabotage_morale_btn.custom_minimum_size.y = 34
	enemy_sabotage_morale_btn.tooltip_text = "每月一次，由邻城太守施计动摇守军；成功后攻城敌军士气 -20，我军士气 +15、战意 +35！"
	enemy_sabotage_morale_btn.pressed.connect(_run_enemy_stratagem.bind("军心涣散"))
	strat_row.add_child(enemy_sabotage_morale_btn)
	enemy_sabotage_supply_btn = Button.new()
	enemy_sabotage_supply_btn.text = "计略 · 袭扰粮道"
	enemy_sabotage_supply_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_sabotage_supply_btn.custom_minimum_size.y = 34
	enemy_sabotage_supply_btn.tooltip_text = "每月一次，由邻城太守截断补给；成功后攻城敌方城门耐久直接 -35、敌军士气 -10，我军战意 +20！"
	enemy_sabotage_supply_btn.pressed.connect(_run_enemy_stratagem.bind("粮道受阻"))
	strat_row.add_child(enemy_sabotage_supply_btn)
	var launch_row := attack.get_parent()
	var body_parent := launch_row.get_parent()
	body_parent.add_child(enemy_strike_card)
	body_parent.move_child(enemy_strike_card, launch_row.get_index())

	# 己方城池废土改造专精选择器
	specialty_row = HBoxContainer.new()
	specialty_row.name = "CitySpecialtyRow"
	specialty_row.add_theme_constant_override("separation", 8)
	var sp_lbl := Label.new()
	sp_lbl.text = "废土专精"
	sp_lbl.add_theme_font_size_override("font_size", 13)
	sp_lbl.add_theme_color_override("font_color", UITheme.JADE)
	specialty_row.add_child(sp_lbl)
	specialty_picker = OptionButton.new()
	specialty_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	specialty_picker.custom_minimum_size.y = 32
	specialty_picker.fit_to_longest_item = false
	for s_name in GameManager.SPECIALTY_NAMES:
		specialty_picker.add_item(s_name)
	specialty_picker.item_selected.connect(func(idx: int):
		GameManager.set_city_specialty(GameManager.selected_city, idx)
		GameAudio.play_ui(&"ui_confirm", -6.0)
		_report("已将本城专精调整为：%s" % GameManager.SPECIALTY_NAMES[idx])
	)
	specialty_row.add_child(specialty_picker)
	body_parent.add_child(specialty_row)
	body_parent.move_child(specialty_row, launch_row.get_index())

func _run_enemy_stratagem(tag: String) -> void:
	if enemy_strike_source < 0:
		return
	var target_id := GameManager.selected_city
	var bridge := GameManager.bridge
	var actor_id := GameManager.actor_for_city(enemy_strike_source)
	var actor: Dictionary = bridge.get_person_info(actor_id) if actor_id >= 0 else {}
	var strat := int(actor.get("strategy", 60))
	var chance := clampi(45 + strat / 2, 55, 95)
	var roll := absi(target_id * 37 + int(bridge.get_month()) * 19 + strat) % 100
	GameManager.stratagem_used_month = GameManager._campaign_month()
	if roll < chance:
		GameManager.apply_sabotage(target_id, tag)
		GameAudio.play_sfx(&"war_horn", -5.0)
		var effect_desc := "下次攻城敌军士气 -20，我军士气 +15、战意 +35" if tag == "军心涣散" else "下次攻城城门耐久直接 -35、敌军士气 -10，我军战意 +20"
		_report("计略成功！%s陷入【%s】（%s）。" % [bridge.get_city_info(target_id).name, tag, effect_desc])
	else:
		_report("计略被敌方识破（%s智谋 %d，成功率 %d%%），下月可再试。" % [actor.get("name", "太守"), strat, chance], true)
	refresh()

func _refresh_enemy_strike_card(city_id: int, is_ours: bool) -> void:
	if specialty_row != null:
		specialty_row.visible = is_ours
		if is_ours:
			specialty_picker.select(GameManager.city_specialty_for(city_id))
	if enemy_strike_card == null:
		return
	enemy_strike_source = -1
	if is_ours:
		enemy_strike_card.hide()
		return
	var bridge := GameManager.bridge
	var best_source := -1
	var best_arms := -1
	for neighbor: int in bridge.get_city_neighbors(city_id):
		if GameManager.owns_city(neighbor) and CityManager.can_issue_order(neighbor, GameManager.actor_for_city(neighbor)):
			var garrison := CampaignOperations.garrison(bridge, neighbor)
			if garrison > best_arms:
				best_arms = garrison
				best_source = neighbor
	var enemy_garrison := CampaignOperations.garrison(bridge, city_id)
	var defenders: Array = bridge.get_city_commanders(city_id)
	var lead_name := str(bridge.get_person_info(int(defenders[0])).get("name", "无守将")) if not defenders.is_empty() else "无守将"
	var sab_tag := str(GameManager.sabotaged_cities.get(str(city_id), ""))
	var sab_note := "  ·  【%s】" % sab_tag if not sab_tag.is_empty() else ""
	if best_source < 0:
		enemy_strike_info.text = "守军约 %d 人（主将：%s）%s\n未与己方城池直接接壤，暂无法直接出征。" % [enemy_garrison, lead_name, sab_note]
		enemy_strike_btn.visible = false
		enemy_sabotage_morale_btn.visible = false
		enemy_sabotage_supply_btn.visible = false
		enemy_strike_card.show()
		return
	enemy_strike_source = best_source
	var source_name := str(bridge.get_city_info(best_source).get("name", ""))
	var route_name := StrategicMarchSystem.route_name(bridge.get_route(best_source, city_id, -1))
	enemy_strike_info.text = "守军约 %d 人（主将：%s）%s\n可由 %s（现役 %d 人 · %s）直击出征" % [enemy_garrison, lead_name, sab_note, source_name, best_arms, route_name]
	enemy_strike_btn.visible = true
	enemy_strike_btn.text = "从%s快速出征  →" % source_name
	var strat_used := GameManager.stratagem_used_month == GameManager._campaign_month()
	enemy_sabotage_morale_btn.visible = true
	enemy_sabotage_supply_btn.visible = true
	enemy_sabotage_morale_btn.disabled = strat_used or not sab_tag.is_empty()
	enemy_sabotage_supply_btn.disabled = strat_used or not sab_tag.is_empty()
	enemy_strike_card.show()

func _quick_strike_enemy_city() -> void:
	if enemy_strike_source < 0:
		return
	var target_city := GameManager.selected_city
	GameManager.select_city(enemy_strike_source)
	_open_military(target_city)

func _quick_develop_city() -> void:
	var city_id := GameManager.selected_city
	var actor_id := GameManager.selected_actor
	if not CityManager.can_issue_order(city_id, actor_id):
		_report(ORDER_ERRORS[1], true)
		return
	var bridge := GameManager.bridge
	var farm_gain := 0
	var biz_gain := 0
	var actions := 0
	while actions < 20:
		var city: Dictionary = bridge.get_city_info(city_id)
		var actor: Dictionary = bridge.get_person_info(actor_id)
		if int(city.get("money", 0)) < 10 or int(actor.get("thew", 0)) < 4:
			break
		var farm_cur := int(city.get("farming", 0))
		var farm_lim := maxi(1, int(city.get("farming_limit", 1)))
		var biz_cur := int(city.get("commerce", 0))
		var biz_lim := maxi(1, int(city.get("commerce_limit", 1)))
		if farm_cur >= farm_lim and biz_cur >= biz_lim:
			break
		var do_farm := farm_cur < farm_lim and (biz_cur >= biz_lim or float(farm_cur) / float(farm_lim) <= float(biz_cur) / float(biz_lim))
		var code := CityManager.OrderCode.ASSART if do_farm else CityManager.OrderCode.ATTRACT_BIZ
		if CityManager.exec(code, city_id, actor_id, 0) != 0:
			break
		var after: Dictionary = bridge.get_city_info(city_id)
		if do_farm:
			farm_gain += int(after.get("farming", 0)) - farm_cur
		else:
			biz_gain += int(after.get("commerce", 0)) - biz_cur
		actions += 1
	if actions == 0:
		_report("一键发展未执行 · 资金/体力不足，或农商已满。", true)
		return
	GameAudio.play_sfx(&"coin_clink" if biz_gain >= farm_gain else &"farm_rustle", -5.0)
	_report("一键发展完成（%d 次）· 农业 +%d，商业 +%d" % [actions, farm_gain, biz_gain])

func _show_quarterly_event(event: Dictionary) -> void:
	WorldDialogs.show_quarterly_event($Interface, event, func(receipt: String):
		refresh()
		if not receipt.is_empty():
			_report(receipt)
	)

func _save_and_return() -> void:
	if GameManager.save_campaign(true):
		SceneManager.goto_scene("menu")
	else:
		_report("写入存档失败，仍在当前战役。", true)

func _exit_tree() -> void:
	if EventBus.city_selected.is_connected(_on_city_selected):
		EventBus.city_selected.disconnect(_on_city_selected)
	if EventBus.counterattack_withdrawn.is_connected(_on_counterattack_withdrawn):
		EventBus.counterattack_withdrawn.disconnect(_on_counterattack_withdrawn)
	if EventBus.story_updated.is_connected(_on_story_updated):
		EventBus.story_updated.disconnect(_on_story_updated)

func _on_counterattack_withdrawn(city: int) -> void:
	_report("军情更新 · 敌军已放弃反攻%s。" % GameManager.bridge.get_city_info(city).name)

func _on_story_updated(_story: Dictionary) -> void:
	refresh()
