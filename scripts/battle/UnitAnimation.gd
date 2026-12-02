extends Node
class_name UnitAnimation

static func play_idle(u: UnitBase) -> void:
	u.scale = Vector2.ONE

static func play_attack(u: UnitBase, target_pos: Vector2) -> void:
	var orig := u.position
	var dir := (target_pos - orig).normalized() * 14.0
	var tw := u.create_tween()
	tw.tween_property(u, "position", orig + dir, 0.08)
	tw.tween_property(u, "position", orig, 0.12)
