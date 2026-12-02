extends RefCounted
class_name StrategicMarchSystem

const ROUTE_NAMES := ["陆路", "山道", "桥梁", "浅滩", "水路"]
const ROUTE_COLORS := [
	Color(0.66, 0.58, 0.43, 0.44), Color(0.81, 0.64, 0.42, 0.62), Color(0.57, 0.78, 0.73, 0.72),
	Color(0.40, 0.77, 0.88, 0.87), Color(0.39, 0.58, 0.96, 0.86),
]
const ROUTE_RULES := [
	"各兵种可直接通行。", "骑兵和极兵需一月整队，其余兵种可直接通行。", "各兵种可经桥直接通行。",
	"骑兵、极兵和水军可直接通过，步弓等部队需一月备渡。",
	"水军可直接走水路，其余部队需一月安排船只。",
]

static func route_name(route: Dictionary) -> String:
	return ROUTE_NAMES[int(route.get("terrain", 0))]

static func move_hint(route: Dictionary) -> String:
	if bool(route.get("already_marched", false)):
		return "本队本月已移驻，下次月结后可再移驻。"
	var eta := "下次月结抵达" if int(route.get("months", 0)) > 0 else "立即抵达"
	return "%s · %s" % [route_name(route), eta]

static func order_text(bridge: Node, order: Dictionary) -> String:
	var source: Dictionary = bridge.get_city_info(int(order.source))
	var target: Dictionary = bridge.get_city_info(int(order.target))
	if bool(order.preparation):
		var state := "已备妥，可出征" if int(order.months) == 0 else "备路中 · 下次月结完成"
		return "%s → %s · %s" % [source.name, target.name, state]
	var actor: Dictionary = bridge.get_person_info(int(order.actor))
	return "%s · %s → %s · 下次月结抵达" % [actor.name, source.name, target.name]
