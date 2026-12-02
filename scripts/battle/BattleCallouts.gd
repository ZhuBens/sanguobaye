extends RefCounted
class_name BattleCallouts

static func play_opening(host: Node, battle_map: BattleMap) -> void:
	if battle_map == null or battle_map.pieces.is_empty():
		return
	var lead_atk: BattlePiece = battle_map.pieces[0]
	if lead_atk != null and lead_atk.visible:
		lead_atk.say_callout(CombatSystem.hero_callout(str(lead_atk.unit.get("name", "")), "open"), UITheme.JADE, 1.8)
	var def_idx: int = battle_map.attacker_count
	if def_idx < battle_map.pieces.size():
		var lead_def: BattlePiece = battle_map.pieces[def_idx]
		if lead_def != null and lead_def.visible:
			host.get_tree().create_timer(0.65, false).timeout.connect(func():
				if is_instance_valid(lead_def) and lead_def.visible:
					lead_def.say_callout(CombatSystem.hero_callout(str(lead_def.unit.get("name", "")), "open"), UITheme.RUST, 1.8)
			)

static func maybe_low_hp(piece: BattlePiece, remaining: int) -> void:
	if piece == null or remaining <= 0 or piece.low_hp_shouted:
		return
	if float(remaining) / float(maxi(1, piece.initial_arms)) <= 0.35:
		piece.low_hp_shouted = true
		piece.say_callout(CombatSystem.hero_callout(str(piece.unit.get("name", "")), "low"), UITheme.EMBER, 1.85)
