extends RefCounted
class_name RulerPortraits

const SHEETS := [
	preload("res://assets/characters/rulers_a.jpg"),
	preload("res://assets/characters/rulers_b.jpg"),
	preload("res://assets/characters/rulers_c.jpg"),
]

# Left to right, top to bottom in each sheet.
const RULERS := [
	["董卓", "曹操", "刘备", "孙权",
	 "吕布", "孙坚", "马腾", "张鲁",
	 "袁绍", "袁术", "孙策", "曹丕"],
	["陶谦", "孔融", "刘岱", "张杨",
	 "韩馥", "王匡", "刘表", "刘焉",
	 "公孙瓒", "公孙度", "李傕", "张邈"],
	["张绣", "韩玄", "刘璋",
	 "刘度", "赵范", "金旋",
	 "公孙康", "刘禅", "孟获"],
]

static func for_ruler(ruler: String) -> AtlasTexture:
	for sheet in range(RULERS.size()):
		var index: int = RULERS[sheet].find(ruler)
		if index < 0:
			continue
		var columns := 3 if sheet == 2 else 4
		var texture: Texture2D = SHEETS[sheet]
		var cell := texture.get_size() / Vector2(columns, 3)
		@warning_ignore("integer_division")
		var position := Vector2(index % columns, index / columns)
		var portrait := AtlasTexture.new()
		portrait.atlas = texture
		portrait.region = Rect2(position * cell, cell).grow(-6)
		portrait.filter_clip = true
		return portrait
	return null
