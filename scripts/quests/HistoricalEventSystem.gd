extends Node
class_name HistoricalEventSystem

signal event_triggered(ev: Dictionary)

var events: Array[Dictionary] = []
var triggered_ids: Dictionary = {}

func load_events(path: String = "res://data/events/historical_events.json") -> bool:
	events.clear()
	var data: Variant = ResourceManager.load_json_data(path)
	if typeof(data) != TYPE_ARRAY:
		return false
	for e in (data as Array):
		events.append(e)
	return events.size() > 0

func check_date(year: int, month: int) -> Array[Dictionary]:
	var fired: Array[Dictionary] = []
	for ev in events:
		var eid := String(ev.get("id", ""))
		if triggered_ids.has(eid):
			continue
		if int(ev.get("year", 0)) == year and int(ev.get("month", 0)) == month:
			triggered_ids[eid] = true
			fired.append(ev)
			event_triggered.emit(ev)
	return fired
