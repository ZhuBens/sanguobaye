extends RefCounted
class_name RulerRank

const METRICS := ["cities", "food", "troops", "horses"]
const LABELS := ["城池", "粮草", "兵力", "马匹"]
const UNITS := ["座", "", "人", "匹"]
# A row lists the minimum controlled cities, stored grain, soldiers and horses.
const REQUIREMENTS := [
	[0, 0, 0, 0],
	[1, 600, 450, 60],
	[3, 1600, 1100, 150],
	[5, 3500, 2400, 300],
	[8, 6500, 4500, 550],
	[12, 11000, 7800, 900],
	[17, 17500, 12500, 1400],
	[23, 26000, 19000, 2100],
	[30, 39000, 28000, 3000],
	[38, 55000, 40000, 4200],
]
static func max_level() -> int:
	return REQUIREMENTS.size()

static func qualified_level(resources: Dictionary, current_level: int) -> int:
	var reached := current_level
	for index in range(current_level, max_level()):
		if requirements_met(resources, index + 1) < METRICS.size():
			break
		reached = index + 1
	return reached

static func requirements_met(resources: Dictionary, level: int) -> int:
	var met := 0
	for index in range(METRICS.size()):
		met += int(int(resources[METRICS[index]]) >= int(REQUIREMENTS[level - 1][index]))
	return met
