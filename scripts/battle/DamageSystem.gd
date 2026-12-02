extends Node
class_name DamageSystem

## P4: 独立伤害计算 (近战/远程 + 兵种克制 + 地形防御 + 士气修正)

static func compute_damage(atk: UnitData, def: UnitData, atk_morale: int,
						   def_terrain: IsoMapSystem.Terrain, restraint_mult: float) -> int:
	var base := (float(atk.attack) / maxf(10.0, float(def.defense))) * (float(atk.hp) * 0.14)
	var ter_def := 1.0
	match def_terrain:
		IsoMapSystem.Terrain.FOREST: ter_def = 1.15
		IsoMapSystem.Terrain.MOUNTAIN: ter_def = 1.30
		IsoMapSystem.Terrain.CITY: ter_def = 1.45
		IsoMapSystem.Terrain.RIVER: ter_def = 0.80

	var morale_mult := 1.15 if atk_morale >= 85 else (0.75 if atk_morale <= 30 else 1.0)
	var final_dmg := int((base * restraint_mult * morale_mult) / ter_def) + 10
	return maxi(1, final_dmg)
