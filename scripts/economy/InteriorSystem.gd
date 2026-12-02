extends Node
class_name InteriorSystem

enum AutoPolicy { MANUAL, BALANCED, COMMERCE, FOOD, MILITARY, CIVIC }

const POLICY_NAMES := ["手动", "均衡发展", "商业增收", "粮草生产", "前线整军", "安定地方"]
const POLICY_HINTS := [
	"只执行你手动下达的命令。",
	"每月择一项开垦或招商，优先发展完成度低的一项。",
	"每月招商一次，逐步提高每月税收。",
	"每月开垦一次，在 1、4、7、10 月获得更多收成。",
	"优先给驻城武将补兵。骑兵缺马时，先用超过 50 的府库资金购马，每月最多 30 匹。其余月份按需征兵。",
	"遇到旱涝预警优先治理，防灾低于 60 时补足。其余月份优先把民忠提高到 70。"
]

const ACTION_NAMES := {1: "assart", 2: "attract_biz", 4: "govern", 5: "inspect", 24: "conscript", 25: "distribute"}
const TREASURY_RESERVE := 50
const MONTHLY_HORSE_LIMIT := 30

static func run_auto_interior(city_id: int, actor_id: int, policy: int, notify := true) -> String:
	if not CityManager.can_issue_order(city_id, actor_id):
		return "no_commander"
	var bridge := GameManager.bridge
	var actor: Dictionary = bridge.get_person_info(actor_id)
	if int(actor.station) != city_id:
		return "no_commander"
	var city: Dictionary = bridge.get_city_info(city_id)
	var order := _choose_order(city, actor, policy)
	if order == 0:
		return "idle"
	var needs_horses := ArmyManager.uses_horses(int(actor.arms_type)) and int(city.horses) == 0
	if order == CityManager.OrderCode.DISTRIBUTE and needs_horses:
		return _buy_remounts(city_id, city, actor, notify)
	var amount := 300 if order == CityManager.OrderCode.CONSCRIPTION or order == CityManager.OrderCode.DISTRIBUTE else 0
	var result := CityManager.exec(order, city_id, actor_id, amount, notify)
	if result == 3:
		return "insufficient_money"
	return ACTION_NAMES[order] if result == 0 else "idle"

static func _buy_remounts(city_id: int, city: Dictionary, actor: Dictionary, notify: bool) -> String:
	var bridge := GameManager.bridge
	var affordable := floori(maxi(0, int(city.money) - TREASURY_RESERVE) / float(bridge.get_horse_price()))
	var needed := mini(int(city.mothball_arms), int(actor.max_arms) - int(actor.arms))
	var count := mini(MONTHLY_HORSE_LIMIT, mini(needed, affordable))
	if count == 0 or bridge.buy_horses(city_id, count) != 0:
		return "unfunded_horses"
	if notify:
		GameManager.commit_strategy_action(false, "buy_horses")
		EventBus.story_updated.emit(bridge.get_story_info())
	return "buy_horses"

static func _choose_order(city: Dictionary, actor: Dictionary, policy: int) -> int:
	var orders := CityManager.OrderCode
	match policy:
		AutoPolicy.BALANCED:
			var farm_ratio := float(city.farming) / maxi(1, city.farming_limit)
			var trade_ratio := float(city.commerce) / maxi(1, city.commerce_limit)
			if farm_ratio < trade_ratio:
				return orders.ASSART
			if trade_ratio < 1.0:
				return orders.ATTRACT_BIZ
		AutoPolicy.COMMERCE:
			return orders.ATTRACT_BIZ if int(city.commerce) < int(city.commerce_limit) else 0
		AutoPolicy.FOOD:
			return orders.ASSART if int(city.farming) < int(city.farming_limit) else 0
		AutoPolicy.MILITARY:
			if int(city.mothball_arms) > 0 and int(actor.arms) < int(actor.max_arms):
				return orders.DISTRIBUTE
			if int(city.mothball_arms) < 600:
				return orders.CONSCRIPTION
		AutoPolicy.CIVIC:
			if int(city.state) == CityManager.CivicState.REBELLION:
				return orders.INSPECT
			if int(city.state) > CityManager.CivicState.NORMAL or int(city.avoid_calamity) < 60:
				return orders.GOVERN
			if int(city.people_devotion) < 70:
				return orders.INSPECT
	return 0
