extends RefCounted
class_name ArchiveArt

const ATLAS := preload("res://assets/codex/campaign_archive.png")
const RULERS := {"曹操": 0, "刘备": 1, "孙权": 2}
const RULER_GUIDES := {
	"曹操": "经营连成一片的后方，再沿陆路向前线转运粮兵。出征前查看边城兵力，防止主力离城后留下空防。",
	"刘备": "兵力有限时，先选一条战线。让步兵攻门、弓兵支援，接管新城后再决定留兵或继续出征。",
	"孙权": "水网附近先查行军路线。需要备渡的部队要提前安排，已经连通的城池可为前线调粮。",
}

static func panel(index: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = ATLAS
	var size := ATLAS.get_size() / Vector2(3, 2)
	var cell := Vector2(index % 3, floori(index / 3.0))
	texture.region = Rect2(cell * size + Vector2(2, 2), size - Vector2(4, 4))
	texture.filter_clip = true
	return texture

static func ruler(ruler_name: String) -> Texture2D:
	return panel(int(RULERS[ruler_name])) if RULERS.has(ruler_name) else RulerPortraits.for_ruler(ruler_name)

static func city(profile: Vector2i) -> Texture2D:
	return panel(5 if profile.x in [CityAtlas.Terrain.RIVER, CityAtlas.Terrain.LAKE, CityAtlas.Terrain.COAST] else 4)

static func illustration(asset: Texture2D, dimensions: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = asset
	image.custom_minimum_size = dimensions
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image
