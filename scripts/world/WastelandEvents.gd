extends RefCounted
class_name WastelandEvents

const RELIC_POOL := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, -1, -2]

const FACTION_TRAITS := {
	"曹操": {
		"title": "挟令屯田",
		"morale_bonus": 6,
		"rage_bonus": 15,
		"desc": "开局士气 +6、战意 +15；季度奇遇执行开垦/招商时自动额外治理 1 次。"
	},
	"刘备": {
		"title": "仁德聚义",
		"morale_bonus": 10,
		"rage_bonus": 10,
		"desc": "开局士气 +10、战意 +10；季度奇遇执行寻访或稳民心抉择额外提升全军士气 +2。"
	},
	"孙权": {
		"title": "江东水师",
		"morale_bonus": 5,
		"rage_bonus": 20,
		"desc": "开局士气 +5、战意 +20；擅长高战意先手战法与江南富庶经营。"
	},
	"孙策": {
		"title": "江东小霸王",
		"morale_bonus": 6,
		"rage_bonus": 25,
		"desc": "开局士气 +6、战意 +25；迅猛突击更快触发名将战法。"
	},
	"吕布": {
		"title": "飞将无双",
		"morale_bonus": 8,
		"rage_bonus": 30,
		"desc": "开局士气 +8、战意 +30；开战即逼近满怒，迅速斩出无双鬼神戟。"
	},
	"袁绍": {
		"title": "四世三公",
		"morale_bonus": 8,
		"rage_bonus": 10,
		"desc": "开局士气 +8、战意 +10；季度奇遇征募时额外多征 50 名预备兵。"
	},
	"董卓": {
		"title": "西凉悍卒",
		"morale_bonus": 5,
		"rage_bonus": 20,
		"desc": "开局士气 +5、战意 +20；季度奇遇购马时额外多获 5 匹战马。"
	},
	"马腾": {
		"title": "凉州铁骑",
		"morale_bonus": 6,
		"rage_bonus": 25,
		"desc": "开局士气 +6、战意 +25；季度奇遇购马时额外多获 5 匹战马。"
	},
}

static func faction_trait(ruler_name: String) -> Dictionary:
	if FACTION_TRAITS.has(ruler_name):
		return FACTION_TRAITS[ruler_name]
	return {
		"title": "乱世枭雄",
		"morale_bonus": 5,
		"rage_bonus": 10,
		"desc": "开局士气 +5、战意 +10；乱世群雄各显其能。"
	}

static func relic_name(bridge: Node, relic_id: int) -> String:
	if relic_id == -1:
		return "赤兔马"
	if relic_id == -2:
		return "制式铁胎弓"
	if bridge != null:
		for w: Dictionary in bridge.get_weapons():
			if int(w.get("id", -99)) == relic_id:
				return str(w.get("name", "神兵"))
	return "神兵"

static func pick_unclaimed_relic(game: Node, seed_val: int) -> int:
	var unclaimed: Array[int] = []
	for id in RELIC_POOL:
		if not (id in game.captured_relics):
			unclaimed.append(id)
	if unclaimed.is_empty():
		return -99
	return unclaimed[absi(seed_val) % unclaimed.size()]

static func evaluate_coalition(game: Node) -> String:
	if game.bridge == null or game.training_battle or game.tutorial.enabled:
		return ""
	var owned_count: int = game.owned_cities().size()
	var chapter: int = int(game.bridge.get_story_info().get("chapter", 0))
	var target_level := 0
	if owned_count >= 10 or chapter >= 5:
		target_level = 2
	elif owned_count >= 6:
		target_level = 1
	if target_level > game.coalition_level:
		game.coalition_level = target_level
		if target_level == 1:
			game.last_coalition_notice = "【诸侯警戒】我方势大（已占 %d 城），周边军阀开始联手戒备，前线薄弱城池更易遭到反扑！" % owned_count
			game.log_chronicle("联军", "势力扩张至 %d 城，天下诸侯开始联手戒备。" % owned_count)
		else:
			game.last_coalition_notice = "【反霸联军】天下群雄合纵抗衡（已占 %d 城），各路重镇加强戒备并将频繁发起双线反攻！" % owned_count
			game.log_chronicle("联军", "势力扩张至 %d 城，群雄组建反霸联军合纵抗衡！" % owned_count)
		return game.last_coalition_notice
	return ""

static func roll_quarterly_event(game: Node) -> Dictionary:
	if game.bridge == null or game.training_battle or game.tutorial.enabled:
		return {}
	var owned: Array[int] = game.owned_cities()
	if owned.is_empty():
		return {}
	var month: int = int(game.bridge.get_month())
	if not (month in [1, 4, 7, 10]):
		return {}
	var city_id: int = game.selected_city if game.owns_city(game.selected_city) else owned[0]
	var city: Dictionary = game.bridge.get_city_info(city_id)
	var city_name: String = str(city.get("name", "本城"))
	var catalog: Array[Dictionary] = [
		{
			"id": "black_market",
			"title": "废土黑市军火商队",
			"tag": "季度奇遇",
			"city_id": city_id,
			"body": "一支武装商队途经%s外围，愿以优惠价出售战马与武装壮丁，亦可借道整顿商市。" % city_name,
			"choices": [
				{"label": "采购军备（优先买马 20 匹）", "action": "buy_horses"},
				{"label": "紧急征募（招募 180 名预备兵）", "action": "recruit_180"},
				{"label": "开放市集（商业治理 + 振奋士气）", "action": "biz_boost"},
			]
		},
		{
			"id": "sandstorm_alert",
			"title": "沙暴过境 · 防线抢修",
			"tag": "废土天灾",
			"city_id": city_id,
			"body": "强劲沙尘席卷%s周边屯田，若及时抢修防务可稳固农桑，也可趁乱收编流民壮大预备兵。" % city_name,
			"choices": [
				{"label": "加固农田与水利（立即开垦 + 防灾整顿）", "action": "farm_boost"},
				{"label": "收编流民入伍（招募 200 名预备兵）", "action": "recruit_200"},
				{"label": "按兵不动（保留现有府库与体力）", "action": "hold_steady"},
			]
		},
		{
			"id": "relic_ruins",
			"title": "古战场遗迹发掘",
			"tag": "神兵线索",
			"city_id": city_id,
			"body": "斥候在%s郊外发现一处前朝军械废墟，疑似封存着失落的传世神兵或整批战马。" % city_name,
			"choices": [
				{"label": "深入发掘神兵（收录 1 件未获神兵，永久增士气）", "action": "claim_relic"},
				{"label": "回收军马与构件（采购 15 匹战马）", "action": "buy_horses_15"},
				{"label": "就地招商变卖（立即招商）", "action": "biz_boost"},
			]
		},
		{
			"id": "wandering_veterans",
			"title": "在野猛士投效",
			"tag": "军情动态",
			"city_id": city_id,
			"body": "一批久经沙场的废土老兵听闻%s威名而来投奔，愿随军出征。" % city_name,
			"choices": [
				{"label": "厚待收编（招募 220 名预备兵）", "action": "recruit_220"},
				{"label": "整军鼓舞（全军战前基础士气永久 +3）", "action": "morale_up"},
				{"label": "安置屯田（立即开垦）", "action": "farm_boost"},
			]
		},
		{
			"id": "cyber_forge",
			"title": "旧纪元熔炉重启",
			"tag": "工坊奇遇",
			"city_id": city_id,
			"body": "%s地下一座旧纪元高炉重燃，工匠请示是优先锻造重甲、武装战马，还是转为民用器物通商。" % city_name,
			"choices": [
				{"label": "锻造精锐战甲（全军战前基础士气永久 +4）", "action": "morale_up_4"},
				{"label": "打造战马护具（优先买马 25 匹）", "action": "buy_horses_25"},
				{"label": "铸造民器通商（连续招商 2 次）", "action": "double_biz"},
			]
		},
		{
			"id": "nomad_caravan",
			"title": "西凉游牧马帮过境",
			"tag": "边境贸易",
			"city_id": city_id,
			"body": "一支来自关外的游牧马帮抵达%s，携带着大批精良凉州战马与边地雇佣兵。" % city_name,
			"choices": [
				{"label": "重金购入战马（买马 25 匹）", "action": "buy_horses_25"},
				{"label": "雇佣边军劲旅（招募 240 名预备兵）", "action": "recruit_240"},
				{"label": "设关征收商税（立即招商）", "action": "biz_boost"},
			]
		},
		{
			"id": "plague_quarantine",
			"title": "废土疫疠预警",
			"tag": "民生危机",
			"city_id": city_id,
			"body": "%s外郭出现零星疫病传闻，若及时施药安民可赢得军民死心塌地，也可趁机整顿城防。" % city_name,
			"choices": [
				{"label": "开仓施药安民（开垦治理 + 全军士气 +2）", "action": "farm_and_morale"},
				{"label": "严管街坊征丁（招募 180 名预备兵）", "action": "recruit_180"},
				{"label": "闭关静守（保留府库与体力）", "action": "hold_steady"},
			]
		},
		{
			"id": "imperial_envoy",
			"title": "废都特使密诏",
			"tag": "天下大势",
			"city_id": city_id,
			"body": "一名自称奉旧朝密诏的使者夜入%s，许以大义名分，或愿以随行军需换取庇护。" % city_name,
			"choices": [
				{"label": "奉诏讨逆正名（全军战前士气永久 +4）", "action": "morale_up_4"},
				{"label": "收编护卫军需（招募 240 名预备兵）", "action": "recruit_240"},
				{"label": "礼送出境通商（立即招商）", "action": "biz_boost"},
			]
		},
		{
			"id": "wandering_strategist",
			"title": "隐士谋臣过境",
			"tag": "人才奇遇",
			"city_id": city_id,
			"body": "城中传闻有高士隐居于%s近郊，深谙奇门阵法与治国之道，是否立即派员寻访？" % city_name,
			"choices": [
				{"label": "三顾茅庐寻访（执行在野寻访，概率招将/得金）", "action": "search_talent"},
				{"label": "虚心请教兵法（全军战前士气永久 +3）", "action": "morale_up"},
				{"label": "请托整顿市集（连续招商 2 次）", "action": "double_biz"},
			]
		},
		{
			"id": "armory_cache",
			"title": "地下军械库解封",
			"tag": "神兵线索",
			"city_id": city_id,
			"body": "工兵在%s地底掘出尘封的加密军械库，内藏古代名将兵器与整批制式甲胄。" % city_name,
			"choices": [
				{"label": "破译主库夺神兵（收录 1 件未获神兵）", "action": "claim_relic"},
				{"label": "清点甲胄扩军（招募 220 名预备兵）", "action": "recruit_220"},
				{"label": "调拨战马装具（买马 20 匹）", "action": "buy_horses"},
			]
		},
		{
			"id": "bandit_raiders",
			"title": "废土流寇袭扰商道",
			"tag": "边境清剿",
			"city_id": city_id,
			"body": "一股流窜武装频频劫掠%s外围补给线，诸将请命清剿，亦可派人招安收编。" % city_name,
			"choices": [
				{"label": "雷霆清剿缴获（全军士气 +3 并搜寻战利品）", "action": "bandit_clear"},
				{"label": "招安编入前锋（招募 240 名预备兵）", "action": "recruit_240"},
				{"label": "坚壁清野屯田（立即开垦）", "action": "farm_boost"},
			]
		},
		{
			"id": "river_barge",
			"title": "古运河残骸打捞",
			"tag": "水陆补给",
			"city_id": city_id,
			"body": "枯水期让%s河段露出一艘前朝漕运巨舰残骸，船舱内仍有完好的农具与金属构件。" % city_name,
			"choices": [
				{"label": "打捞农具兴修水利（连续开垦 2 次）", "action": "double_farm"},
				{"label": "拆解金属通商变现（连续招商 2 次）", "action": "double_biz"},
				{"label": "征召沿河水手（招募 200 名预备兵）", "action": "recruit_200"},
			]
		},
		{
			"id": "refugee_wave",
			"title": "乱世流民潮涌",
			"tag": "人口红利",
			"city_id": city_id,
			"body": "邻郡战火连绵，大批流民拖家带口逃往%s寻求庇护，如何安置将直接影响本城国力。" % city_name,
			"choices": [
				{"label": "择壮丁编入军籍（招募 260 名预备兵）", "action": "recruit_260"},
				{"label": "分田安居大力屯垦（连续开垦 2 次）", "action": "double_farm"},
				{"label": "开辟坊市活跃商贸（连续招商 2 次）", "action": "double_biz"},
			]
		},
		{
			"id": "warlord_spy",
			"title": "敌营细作落网",
			"tag": "谍战反制",
			"city_id": city_id,
			"body": "守军在%s城门擒获一名敌方密探，怀中藏有邻城布防图与联络暗号，如何处置？" % city_name,
			"choices": [
				{"label": "将计就计反间邻城（令一座邻接敌城陷入【军心涣散】）", "action": "sabotage_neighbor"},
				{"label": "顺藤摸瓜抄没潜伏物资（执行寻访）", "action": "search_talent"},
				{"label": "公开处决振奋军心（全军战前士气永久 +3）", "action": "morale_up"},
			]
		},
	]
	var unseen: Array[Dictionary] = []
	for ev in catalog:
		if not (str(ev.id) in game.seen_events):
			unseen.append(ev)
	if unseen.is_empty():
		game.seen_events.clear()
		unseen = catalog
	var picked: Dictionary = unseen[(int(game.bridge.get_year()) * 5 + month + owned.size() * 3) % unseen.size()]
	game.seen_events.append(str(picked.id))
	return picked

static func _exec_search_action(game: Node, city_id: int, actor_id: int) -> String:
	var bridge: Node = game.bridge
	var found_talent := [-1]
	var found_gold := [0]
	var listener := func(tag: String, a: int, b: int):
		if tag == "order.search_talent" and a == city_id:
			found_talent[0] = b
		elif tag == "order.search" and a == city_id:
			found_gold[0] = b
	EventBus.c_event_received.connect(listener)
	var code := CityManager.exec(CityManager.OrderCode.SEARCH, city_id, actor_id, 0)
	EventBus.c_event_received.disconnect(listener)
	if found_talent[0] >= 0:
		var p: Dictionary = bridge.get_person_info(found_talent[0])
		return "寻访大喜！招揽在野武将【%s】（武 %d / 智 %d）加入本城！" % [p.name, int(p.force), int(p.iq)]
	if code == 0 and found_gold[0] > 0:
		return "寻访完成：搜得隐匿军资 +%d 金充入府库。" % found_gold[0]
	return "本次寻访未能发现新人才或军资（体力不足或暂无收获）。"

static func resolve_event(game: Node, event: Dictionary, choice_idx: int) -> String:
	var choices: Array = event.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return ""
	var action: String = str(choices[choice_idx].get("action", "hold_steady"))
	var city_id: int = int(event.get("city_id", game.selected_city))
	var actor_id: int = game.actor_for_city(city_id)
	var bridge: Node = game.bridge
	var ruler: String = game.faction_name()
	var receipt := ""
	match action:
		"buy_horses", "buy_horses_15", "buy_horses_25":
			var qty := 25 if action == "buy_horses_25" else (15 if action == "buy_horses_15" else 20)
			var trait_note := ""
			if ruler == "董卓" or ruler == "马腾":
				qty += 5
				trait_note = "（%s特性额外 +5 匹）" % faction_trait(ruler).title
			var code: int = bridge.buy_horses(city_id, qty)
			receipt = "战马采购完成：购入 %d 匹战马%s。" % [qty, trait_note] if code == 0 else "府库资金不足，未能购入 %d 匹战马。" % qty
		"recruit_180", "recruit_200", "recruit_220", "recruit_240", "recruit_260":
			var num := int(action.trim_prefix("recruit_"))
			var trait_note := ""
			if ruler == "袁绍":
				num += 50
				trait_note = "（四世三公额外 +50 兵）"
			var r := CityManager.recruit(city_id, actor_id, num)
			receipt = "征募完成：实招 %d 名预备兵（花费 %d 金）%s。" % [int(r.people), int(r.gold), trait_note] if int(r.code) == 0 else "资金或体力不足，征募未完成。"
		"farm_boost", "double_farm":
			var times := 2 if action == "double_farm" else 1
			if ruler == "曹操":
				times += 1
			var done := 0
			for _i in range(times):
				if CityManager.exec(CityManager.OrderCode.ASSART, city_id, actor_id, 0) == 0:
					done += 1
			receipt = "农桑治理完成（共执行 %d 次开垦%s）。" % [done, " · 挟令屯田加成" if ruler == "曹操" and done > 1 else ""] if done > 0 else "资金或体力不足，未能完成开垦。"
		"biz_boost", "double_biz":
			var times := 2 if action == "double_biz" else 1
			if ruler == "曹操":
				times += 1
			var done := 0
			for _i in range(times):
				if CityManager.exec(CityManager.OrderCode.ATTRACT_BIZ, city_id, actor_id, 0) == 0:
					done += 1
			receipt = "商市整顿完成（共执行 %d 次招商%s）。" % [done, " · 挟令屯田加成" if ruler == "曹操" and done > 1 else ""] if done > 0 else "资金或体力不足，未能完成招商。"
		"farm_and_morale":
			var code := CityManager.exec(CityManager.OrderCode.ASSART, city_id, actor_id, 0)
			var m_add := 4 if ruler == "刘备" else 2
			game.event_morale_bonus = mini(25, game.event_morale_bonus + m_add)
			receipt = "施药安民完成：%s全军基础士气永久 +%d！" % ["本城农业提升，且" if code == 0 else "", m_add]
		"search_talent":
			receipt = _exec_search_action(game, city_id, actor_id)
			if ruler == "刘备":
				game.event_morale_bonus = mini(25, game.event_morale_bonus + 2)
				receipt += "（仁德聚义 · 士气 +2）"
		"bandit_clear":
			game.event_morale_bonus = mini(25, game.event_morale_bonus + 3)
			var loot := _exec_search_action(game, city_id, actor_id)
			receipt = "清剿流寇告捷：全军士气 +3！%s" % loot
		"sabotage_neighbor":
			var target_enemy := -1
			for nb: int in bridge.get_city_neighbors(city_id):
				if not game.owns_city(nb) and int(bridge.get_city_info(nb).get("belong", 0)) > 0:
					target_enemy = nb
					break
			if target_enemy >= 0:
				game.apply_sabotage(target_enemy, "军心涣散")
				receipt = "反间计大成！邻城【%s】陷入「军心涣散」（下次攻城我军开局士气 +12、战意 +30）！" % bridge.get_city_info(target_enemy).name
			else:
				game.event_morale_bonus = mini(25, game.event_morale_bonus + 3)
				receipt = "周边暂无敌城可施反间，改为斩谍祭旗：全军基础士气永久 +3！"
		"claim_relic":
			var rid := pick_unclaimed_relic(game, int(bridge.get_year()) * 13 + int(bridge.get_month()) + city_id)
			if rid != -99 and game.grant_relic(rid):
				var rname := relic_name(bridge, rid)
				game.log_chronicle("神兵", "季度奇遇发掘遗迹，获得传世神兵【%s】！" % rname)
				receipt = "遗迹发掘大捷：缴获神兵【%s】！神兵库共鸣已提升（当前 %d / 13 件）。" % [rname, game.captured_relics.size()]
			else:
				game.event_morale_bonus = mini(25, game.event_morale_bonus + 3)
				receipt = "13 件神兵已全部收录，改由全军士气永久 +3！"
		"morale_up", "morale_up_4":
			var add_m := 4 if action == "morale_up_4" else 3
			game.event_morale_bonus = mini(25, game.event_morale_bonus + add_m)
			receipt = "军心大振：全军战前基础士气永久 +%d（当前共鸣加成 +%d）。" % [add_m, game.relic_morale_bonus()]
		_:
			receipt = "已稳妥处理本次季度战局，保留当前资源。"
	game.pending_quarter_event.clear()
	game.save_campaign()
	return receipt
