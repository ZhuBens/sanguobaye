extends Resource
class_name General

@export var id: int = 0
@export var general_name: String = ""
@export var faction_id: int = 0
@export var level: int = 1
@export var experience: int = 0
@export var force: int = 50      ## 武力
@export var iq: int = 50         ## 智力
@export var command: int = 50    ## 统率
@export var politics: int = 50   ## 政治
@export var charm: int = 50      ## 魅力
@export var devotion: int = 80   ## 忠诚
@export var arms_type: int = 1
@export var arms: int = 100
@export var skills: Array[int] = []
@export var equipment: Array[int] = []
@export var status: String = "normal"
@export var relations: Dictionary = {} # other_general_id -> "ally" | "rival" | "sworn"

func get_max_arms() -> int:
	return level * 100 + command * 10 + force * 5

func gain_experience(exp_amount: int, max_level: int = 20) -> bool:
	experience += exp_amount
	var leveled := false
	while experience >= 100 and level < max_level:
		experience -= 100
		level += 1
		force = mini(100, force + 1)
		iq = mini(100, iq + 1)
		command = mini(100, command + 1)
		leveled = true
	return leveled
