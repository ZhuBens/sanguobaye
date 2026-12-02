extends RefCounted
class_name TutorialGuideSystem

var enabled := false
var training_city := -1
var training_target := -1

func reset(guided: bool, opening_city: int, opening_target: int) -> void:
	enabled = guided
	training_city = opening_city
	training_target = opening_target

func recommended_position(routes: Dictionary, units: Array[Dictionary], first_enemy: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score := 9999
	for tile: Vector2i in routes:
		var distance := 9999
		for idx in range(first_enemy, units.size()):
			if int(units[idx].arms) > 0:
				var grid: Vector2i = units[idx].grid_pos
				distance = mini(distance, absi(tile.x - grid.x) + absi(tile.y - grid.y))
		var score: int = absi(distance - 3) * 10 + routes[tile].size()
		if score < best_score:
			best_score = score
			best = tile
	return best

static func show_dialog(host: Control, title: String, message: String, button_text: String, preferred := Vector2i(620, 300)) -> AcceptDialog:
	var dialog := AcceptDialog.new()
	dialog.title = title
	dialog.dialog_text = message
	dialog.ok_button_text = button_text
	dialog.dialog_autowrap = true
	dialog.transient = true
	dialog.exclusive = true
	dialog.theme = host.theme
	dialog.get_ok_button().theme_type_variation = &"PrimaryButton"
	host.add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	UITheme.show_window(dialog, preferred)
	return dialog

static func _handbook_chapters(faction: String, victory_goal: int) -> Array[Dictionary]:
	var pace_name: String = CampaignFinale.PACE_NAMES[clampi(GameManager.finale.pace, 0, CampaignFinale.PACE_NAMES.size() - 1)]
	var diff_name: String = GameManager.DIFFICULTY_NAMES[clampi(GameManager.difficulty, 0, GameManager.DIFFICULTY_NAMES.size() - 1)]
	return [
		{
			"code": "01",
			"title": "战局总览与胜利路线",
			"summary": "你正统领「%s」，当前模式为【%s · %s】。先完成前五章并控制 %d 座城池，即可开启终局决胜。" % [faction, pace_name, diff_name, victory_goal],
			"cards": [
				{"head": "三条战役节奏", "accent": UITheme.BRASS, "text": "• 标准战役：占领约半数以上城池（逐鹿称雄），或连续 2 个月维持 6 座安定城（安定州郡）即可通关。\n• 长线战役：须攻占 5 座核心重镇（Ⅲ 级城）并稳守 2 月，或连续 4 个月维持 9 座安定城。\n• 霸业一统：须攻克全部核心重镇并统一全图，或连续 6 个月维持大范围州郡安定。"},
				{"head": "三种战役难度", "accent": UITheme.RUST, "text": "• 标准难度：新占城 3 个月内邻国可能反攻，适合上手与节奏推演。\n• 铁血困难：敌军反攻门槛显著降低，前线薄弱城池随时可能遭到主动突袭。\n• 废土炼狱：高频双线反攻与联军压迫，必须前线攻坚与后方留守并重。"},
				{"head": "君主晋升与开局任务", "accent": UITheme.JADE, "text": "点击地图底部君主名可查看晋升条件：当全势力城池、存粮、总兵力与战马同时达标时自动晋升，解锁更高统兵与政令收益。"}
			]
		},
		{
			"code": "02",
			"title": "城池内政与一键发展",
			"summary": "青色底圈为己方城池。农业每季收粮、商业每月收税，民忠与防灾直接决定税收倍率与是否触发旱涝减产。",
			"cards": [
				{"head": "快捷内政 · 一键发展", "accent": UITheme.JADE, "text": "在右侧城池面板点击「一键发展」，系统会按当前本城资金与太守体力，自动优先补足农业与商业中比例偏低的短板，大幅减少重复点击。"},
				{"head": "安定城池阈值（70 / 60）", "accent": UITheme.BRASS, "text": "• 民忠 ≥ 70：月度税收提升 10%；民忠 < 40 时税收减少 20%。\n• 防灾 ≥ 60：有效降低旱涝灾害概率；出现灾情预警时，在经营总览执行「防灾」可立即解除并保住当季粮收。\n• 状态正常且民忠 ≥ 70、防灾 ≥ 60 的城池计为「安定城」。"},
				{"head": "多城统管 · 经营总览", "accent": UITheme.COL_ACCENT_GREEN, "text": "点击顶部君主头像打开「经营总览」，可按全部 / 前线 / 后方一键批量开垦、招商、征兵、防灾、安民，或为每座城设定自动月度方针与跨城调拨粮草/马匹。"}
			]
		},
		{
			"code": "03",
			"title": "极速出征与战前简报",
			"summary": "想攻打相邻敌城不再需要来回切换面板：直接点击地图上的接壤敌城，2 步即可发起攻势。",
			"cards": [
				{"head": "2 步极速出征流程", "accent": UITheme.BRASS, "text": "1. 在大地图上直接点击任意与己方接壤的敌方城池。\n2. 点击右侧红色快捷卡上的「从 XX 城快速出征 →」（自动选出兵力最足的邻城），打开战前战术简报确认开战！"},
				{"head": "战前战术简报与一键补兵", "accent": UITheme.JADE, "text": "• 简报顶部实时展示我军 vs 守军兵力对比条与胜算评级（稳操胜券 / 势均力敌 / 攻坚苦战）。\n• 下方直接内置「一键补满兵力」按钮，消耗城内预备兵与马匹即可当场补满出战阵容，无需跳回整军面板。"},
				{"head": "破门、备路与出征名额", "accent": UITheme.RUST, "text": "• 攻城必须携带至少 1 支近战部队（步兵/骑兵/水军）撞破城门；纯弓兵无法破门。\n• 山道/水路地形如提示「需备路一月」，可先消耗粮草安排备路，下月月结后即可直攻。\n• 拥有 8 城以上的大势力每月主动出征上限为 2 次（守城不占名额）。"}
			]
		},
		{
			"code": "04",
			"title": "兵种特性与克制速查",
			"summary": "整军时可为武将自由编配兵种。合理搭配前排破门与后排输出，能以极低战损拿下重镇。",
			"troop_table": true,
			"cards": [
				{"head": "实战配兵黄金法则", "accent": UITheme.BRASS, "text": "• 经典步弓阵：前排步兵顶住城门与守军反击，后排弓兵在 3 格外白嫖齐射与火攻。\n• 骑兵奔袭阵：骑兵每人消耗 1 匹战马，平地机动极强，适合绕后斩杀敌方残血弓兵，但山林地格移速会受阻。\n• 战后补员：胜仗在新城补员、撤退在出发城补员，点击「补到出战前」可一键恢复战前规模。"}
			]
		},
		{
			"code": "05",
			"title": "战场指挥、倍速与托管",
			"summary": "战场采用回合制战棋：每支我方部队每回合可移动 1 次、攻击或施计 1 次。破城门或歼灭守军即可获胜。",
			"cards": [
				{"head": "普攻、火攻与定身规则", "accent": UITheme.BRASS, "text": "• 普攻（快捷键 1）：近战可打周围八格（含斜角）；弓兵按横纵距离 3 格射击。打出高额重击或斩杀时自动触发名将 Cut-in 特写与顿帧。\n• 火攻（快捷键 2）：3 格远程高伤计策，对林地敌军效果更佳，但雨天会略受压制。\n• 定身（快捷键 3）：3 格控场计策，命中后使敌军本回合无法移动（仍可反击）。"},
				{"head": "2× 倍速与自动托管", "accent": UITheme.JADE, "text": "战场顶部暂停键左侧提供「1× / 2×」动画倍速按钮与「托管」开关：开启托管后 AI 会自动按「撞城门 → 集火残血 → 推进 → 结回合」接管顺风局，再次点击随时无缝切回手动。"},
				{"head": "攻城破门与天气系统", "accent": UITheme.RUST, "text": "城墙不可翻越也无法隔墙攻击，须派近战走到城门正前一格点击门板撞门；门破后我军沿城门格涌入。战场会随月份与地形呈现晴朗、阴云、微雨、劲风四种天气。"}
			]
		},
		{
			"code": "06",
			"title": "联军危机与季度抉择",
			"summary": "当你的版图不断扩张，废土上的其余军阀不会坐以待毙；每逢季度月结还会触发高回报或高风险的随机战局事件。",
			"cards": [
				{"head": "两级反霸联军危机", "accent": UITheme.RUST, "text": "• 6 城触发【诸侯警戒】：周边势力提高戒备，前线空虚城池更容易遭到袭扰。\n• 10 城或进入终局触发【反霸联军】：群雄合纵抗衡，高难度下会针对你驻军最薄弱的前线发动双线反扑，切记留足守军与粮草。"},
				{"head": "季度废土抉择事件（1/4/7/10 月）", "accent": UITheme.BRASS, "text": "每逢季度首月月结，可能触发「废土黑市军火商队」「沙暴过境」「古战场遗迹发掘」「在野猛士投效」等 3 选 1 战术事件，可在紧急征兵、买马、抢修农商、挖掘神兵或永久提升全军士气之间权衡取舍。"}
			]
		},
		{
			"code": "07",
			"title": "赤兔奔袭与神兵养成",
			"summary": "13 件 3D 神兵与名马不仅是收藏展品，更是贯穿整局战役的实战战力来源。",
			"cards": [
				{"head": "神兵库缴获与士气共鸣", "accent": UITheme.JADE, "text": "攻克敌方城池或触发「古战场遗迹发掘」事件时，可缴获未收录的传世神兵（共 13 件）。每收藏 1 件神兵，我军所有部队开局基础士气永久 +3（最高 +30），可在「武器大全」查看 3D 模型与收集进度。"},
				{"head": "名马宝物 · 赤兔三段奔袭", "accent": UITheme.BRASS, "text": "赤兔持有者战场移动 +2 格，且每月可发动一次单队奔袭：沿己方连通路线最多跨越 3 段道路直击远方目标（每多走 1 段额外耗粮 25）。历史线中赤兔随吕布，200 年起曹营控制赤兔城与许昌且关羽在营可触发许昌赠马。"},
				{"head": "武器面板加成规则", "accent": UITheme.COL_ACCENT_GREEN, "text": "近战武将的武器加成直接计入普攻武力（如方天画戟 +10、青龙偃月刀 +8）；改编为弓兵后自动使用制式弓具。"}
			]
		},
		{
			"code": "08",
			"title": "快捷键与操作速查",
			"summary": "熟练运用快捷键与地图视图切换，能让大地图调度与战场微操行云流水。",
			"shortcuts": true,
			"cards": [
				{"head": "三大战略地图镜头", "accent": UITheme.JADE, "text": "地图底部可随时切换：势力图（疆域全景）、治理图（一眼找出标注「治」的未安定城池）、进军图（金线标注可攻城路线与标注「重」的敌方核心重镇）。"}
			]
		}
	]

static func open_handbook(host: Control) -> void:
	var story: Dictionary = GameManager.bridge.get_story_info()
	var window := DetailWindow.new()
	window.theme = host.theme
	host.add_child(window)
	window.build_page("废土三国 · 玩法与战术手册")

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 18)
	window.content.add_child(columns)

	var category := DetailWindow.section_list()
	columns.add_child(category)
	var chapters := _handbook_chapters(GameManager.faction_name(), int(story.victory_goal))
	for ch: Dictionary in chapters:
		category.add_item("%s · %s" % [ch.code, ch.title])

	var reader_card := PanelContainer.new()
	reader_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reader_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reader_card.add_theme_stylebox_override("panel", UITheme.card_surface(UITheme.GOLD_RIM, UITheme.CARD, 18, 3))
	columns.add_child(reader_card)

	var scroll := UITheme.scroll_body(reader_card)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var article := VBoxContainer.new()
	article.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	article.add_theme_constant_override("separation", 12)
	scroll.add_child(article)

	var render_chapter := func(index: int):
		GameAudio.play_ui(&"ui_click", -8.0)
		for child in article.get_children():
			child.queue_free()
		var ch: Dictionary = chapters[clampi(index, 0, chapters.size() - 1)]

		# Chapter Header
		var heading_row := HBoxContainer.new()
		heading_row.add_theme_constant_override("separation", 10)
		article.add_child(heading_row)
		var tag_box := PanelContainer.new()
		tag_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag_box.add_theme_stylebox_override("panel", UITheme.badge_surface(UITheme.GOLD_RIM, 10, 4))
		var code_lbl := Label.new()
		code_lbl.text = "CHAPTER " + str(ch.code)
		code_lbl.add_theme_font_size_override("font_size", 12)
		code_lbl.add_theme_color_override("font_color", UITheme.BRASS)
		tag_box.add_child(code_lbl)
		heading_row.add_child(tag_box)

		var heading := Label.new()
		heading.theme_type_variation = &"DisplayLabel"
		heading.text = str(ch.title)
		heading.add_theme_font_size_override("font_size", 24)
		heading.add_theme_color_override("font_color", UITheme.PAPER)
		heading_row.add_child(heading)

		# Summary Highlight Strip
		var summary_box := PanelContainer.new()
		summary_box.add_theme_stylebox_override("panel", UITheme.badge_surface(UITheme.JADE, 14, 10))
		var summary_lbl := Label.new()
		summary_lbl.name = "HandbookText"
		summary_lbl.text = str(ch.summary)
		summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary_lbl.add_theme_font_size_override("font_size", 15)
		summary_lbl.add_theme_color_override("font_color", UITheme.PAPER)
		summary_lbl.add_theme_constant_override("line_spacing", 5)
		summary_box.add_child(summary_lbl)
		article.add_child(summary_box)

		# Optional 4-Troop Tactical Grid
		if bool(ch.get("troop_table", false)):
			var t_grid := GridContainer.new()
			t_grid.columns = 2
			t_grid.add_theme_constant_override("h_separation", 10)
			t_grid.add_theme_constant_override("v_separation", 10)
			article.add_child(t_grid)
			var troops := [
				["步兵 · 攻坚前排", UITheme.JADE, "攻 100% / 防 110% · 移动 3 · 贴邻\n高防抗揍、撞门主力，无需战马。"],
				["骑兵 · 机动突击", UITheme.BRASS, "攻 115% / 防 95% · 移动 5 · 贴邻\n平地高速绕后破阵，每人需 1 匹战马，山林减速。"],
				["弓兵 · 远程压制", UITheme.COL_ACCENT_GREEN, "攻 95% / 防 80% · 移动 3 · 射程 3 格\n隔空齐射消耗敌军，不可撞门，需前排保护。"],
				["水军 · 水网精锐", UITheme.RUST, "攻 105% / 防 100% · 移动 4 · 贴邻\n可在水网城池训练，跨河不受减速惩罚。"]
			]
			for t in troops:
				var tc := PanelContainer.new()
				tc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				tc.add_theme_stylebox_override("panel", UITheme.card_surface(t[1], UITheme.INK, 12, 3))
				var tv := VBoxContainer.new()
				tv.add_theme_constant_override("separation", 4)
				UITheme.make_section_heading(tv, t[0], t[1], 15)
				var td := Label.new()
				td.text = t[2]
				td.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				td.add_theme_font_size_override("font_size", 14)
				td.add_theme_color_override("font_color", UITheme.PAPER)
				td.add_theme_constant_override("line_spacing", 4)
				tv.add_child(td)
				tc.add_child(tv)
				t_grid.add_child(tc)

		# Optional Shortcuts Grid
		if bool(ch.get("shortcuts", false)):
			var s_grid := GridContainer.new()
			s_grid.columns = 2
			s_grid.add_theme_constant_override("h_separation", 10)
			s_grid.add_theme_constant_override("v_separation", 8)
			article.add_child(s_grid)
			var keys := [
				["WASD / 鼠标中键拖拽", "平移大地图与战场镜头"],
				["鼠标滚轮", "平滑缩放战略地图与战场"],
				["1 / 2 / 3", "战场切换普攻 / 火攻 / 定身"],
				["Tab 键", "战场快速切换下一支可行动部队"],
				["空格键（Space）", "暂停 / 继续战斗"],
				["ESC 键", "快速关闭当前打开的二级页面"]
			]
			for k in keys:
				var kc := PanelContainer.new()
				kc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				kc.add_theme_stylebox_override("panel", UITheme.surface(UITheme.INK, UITheme.BORDER, 10, 3))
				var kr := HBoxContainer.new()
				kr.add_theme_constant_override("separation", 10)
				var kb := Label.new()
				kb.text = k[0]
				kb.custom_minimum_size.x = 148
				kb.add_theme_font_size_override("font_size", 14)
				kb.add_theme_color_override("font_color", UITheme.BRASS)
				var kd := Label.new()
				kd.text = k[1]
				kd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				kd.add_theme_font_size_override("font_size", 14)
				kd.add_theme_color_override("font_color", UITheme.PAPER)
				kr.add_child(kb)
				kr.add_child(kd)
				kc.add_child(kr)
				s_grid.add_child(kc)

		# Structured Detail Cards
		for c: Dictionary in ch.get("cards", []):
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", UITheme.card_surface(c.accent, UITheme.INK, 14, 3))
			var stack := VBoxContainer.new()
			stack.add_theme_constant_override("separation", 6)
			UITheme.make_section_heading(stack, str(c.head), c.accent, 16)
			var body_lbl := Label.new()
			body_lbl.text = str(c.text)
			body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body_lbl.add_theme_font_size_override("font_size", 15)
			body_lbl.add_theme_color_override("font_color", UITheme.PAPER)
			body_lbl.add_theme_constant_override("line_spacing", 6)
			stack.add_child(body_lbl)
			card.add_child(stack)
			article.add_child(card)

		scroll.scroll_vertical = 0
		UITheme.reveal(article, 0.72, 0.16)

	category.item_selected.connect(render_chapter)
	category.select(0)
	render_chapter.call(0)
	window.show_page()
