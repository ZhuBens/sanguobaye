extends Node
class_name FormationSystem

enum FormationType {
	WEDGE,   ## 锋矢阵 (骑兵突击)
	SQUARE,  ## 方阵 (步兵稳固)
	LINE     ## 横阵 (弓兵齐射)
}

static func get_offsets(kind: FormationType, count: int) -> Array[Vector2i]:
	var offsets: Array[Vector2i] = []
	for i in range(count):
		if i == 0:
			offsets.append(Vector2i.ZERO)
			continue
		match kind:
			FormationType.WEDGE:
				var row := (i + 1) / 2
				var side := -1 if (i % 2 == 1) else 1
				offsets.append(Vector2i(-row, side * row))
			FormationType.SQUARE:
				offsets.append(Vector2i(-(i / 2), i % 2))
			FormationType.LINE:
				var s := -1 if (i % 2 == 1) else 1
				offsets.append(Vector2i(0, s * ((i + 1) / 2)))
	return offsets
