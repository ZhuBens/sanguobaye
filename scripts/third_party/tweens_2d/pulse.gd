extends RefCounted

# Adapted from add_pulse in Tweens2D by Bauke Regnerus (MIT, see LICENSE.txt).
# https://github.com/Baukereg/godot-tweens-2d/blob/f91492ec511f9239241c1aa957a256597a66bf88/files/tweens_2d.gd
static func append_pulse(tween: Tween, target: Control, amount: float, duration: float) -> void:
	var default_scale := target.scale
	var half_duration := duration * 0.5
	tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_property(target, "scale", default_scale * amount, half_duration)
	tween.tween_property(target, "scale", default_scale, half_duration)
