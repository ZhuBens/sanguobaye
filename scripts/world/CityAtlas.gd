extends RefCounted
class_name CityAtlas

enum Terrain { MOUNTAIN, PLAIN, RIVER, LAKE, COAST }
enum Tier { OUTPOST, HUB, CORE }

const TERRAIN_NAMES := ["山地", "平原", "滨河", "湖滨", "沿海"]
const TIER_NAMES := ["普通据点", "区域重镇", "核心城池"]

# Map design classifications shared across the four campaign periods.
const PROFILES := {
	"西凉": Vector2i(Terrain.MOUNTAIN, Tier.HUB),
	"北平": Vector2i(Terrain.PLAIN, Tier.HUB),
	"襄平": Vector2i(Terrain.COAST, Tier.OUTPOST),
	"安定": Vector2i(Terrain.MOUNTAIN, Tier.OUTPOST),
	"晋阳": Vector2i(Terrain.MOUNTAIN, Tier.HUB),
	"平原": Vector2i(Terrain.PLAIN, Tier.OUTPOST),
	"南皮": Vector2i(Terrain.PLAIN, Tier.HUB),
	"北海": Vector2i(Terrain.COAST, Tier.HUB),
	"天水": Vector2i(Terrain.MOUNTAIN, Tier.HUB),
	"河内": Vector2i(Terrain.RIVER, Tier.OUTPOST),
	"长安": Vector2i(Terrain.PLAIN, Tier.CORE),
	"邺": Vector2i(Terrain.PLAIN, Tier.CORE),
	"濮阳": Vector2i(Terrain.RIVER, Tier.HUB),
	"徐州": Vector2i(Terrain.PLAIN, Tier.HUB),
	"汉中": Vector2i(Terrain.MOUNTAIN, Tier.CORE),
	"洛阳": Vector2i(Terrain.RIVER, Tier.CORE),
	"许昌": Vector2i(Terrain.PLAIN, Tier.CORE),
	"小沛": Vector2i(Terrain.PLAIN, Tier.OUTPOST),
	"下邳": Vector2i(Terrain.RIVER, Tier.OUTPOST),
	"梓潼": Vector2i(Terrain.MOUNTAIN, Tier.OUTPOST),
	"宛城": Vector2i(Terrain.PLAIN, Tier.HUB),
	"寿春": Vector2i(Terrain.RIVER, Tier.HUB),
	"建业": Vector2i(Terrain.RIVER, Tier.CORE),
	"吴": Vector2i(Terrain.LAKE, Tier.OUTPOST),
	"成都": Vector2i(Terrain.PLAIN, Tier.CORE),
	"棉竹": Vector2i(Terrain.MOUNTAIN, Tier.OUTPOST),
	"襄阳": Vector2i(Terrain.RIVER, Tier.CORE),
	"江夏": Vector2i(Terrain.RIVER, Tier.HUB),
	"庐江": Vector2i(Terrain.LAKE, Tier.OUTPOST),
	"会稽": Vector2i(Terrain.COAST, Tier.HUB),
	"云南": Vector2i(Terrain.MOUNTAIN, Tier.OUTPOST),
	"巴郡": Vector2i(Terrain.RIVER, Tier.HUB),
	"武陵": Vector2i(Terrain.LAKE, Tier.OUTPOST),
	"长沙": Vector2i(Terrain.RIVER, Tier.HUB),
	"柴桑": Vector2i(Terrain.LAKE, Tier.HUB),
	"零陵": Vector2i(Terrain.MOUNTAIN, Tier.OUTPOST),
	"桂阳": Vector2i(Terrain.MOUNTAIN, Tier.OUTPOST),
	"建宁": Vector2i(Terrain.MOUNTAIN, Tier.HUB),
}

# Small adjustments to put waterfront gates next to the artwork's banks.
const BANK_OFFSETS := {
	"襄平": Vector2(-12, 1),
	"北海": Vector2(45, 0),
	"吴": Vector2(13, 1),
	"会稽": Vector2(47, 8),
	"武陵": Vector2(-14, 8),
	"柴桑": Vector2(-32, -10),
}

const MODEL_ATLAS := preload("res://assets/codex/strategy_models.png")
const SPRITES := preload("res://assets/buildings/strategic_city_atlas.png")
const REGIONS := [
	Rect2(34, 46, 354, 329), Rect2(458, 114, 332, 242), Rect2(870, 113, 349, 261),
	Rect2(11, 428, 382, 360), Rect2(432, 503, 384, 258), Rect2(857, 495, 386, 289),
	Rect2(11, 836, 385, 386), Rect2(431, 855, 386, 353), Rect2(850, 839, 394, 401),
]

static func profile_for(city_name: String) -> Vector2i:
	return PROFILES.get(city_name, Vector2i(Terrain.PLAIN, Tier.OUTPOST))

static func description(profile: Vector2i) -> String:
	return "%s  ·  %s" % [TERRAIN_NAMES[profile.x], TIER_NAMES[profile.y]]

static func model(index: int) -> AtlasTexture:
	var art := AtlasTexture.new()
	art.atlas = MODEL_ATLAS
	var cell := MODEL_ATLAS.get_size() * 0.5
	var offset := Vector2(index % 2, floori(index / 2.0)) * cell
	art.region = Rect2(offset + Vector2(23, 42), cell - Vector2(46, 82))
	art.filter_clip = true
	return art

static func art_for(profile: Vector2i) -> AtlasTexture:
	if profile.y == Tier.CORE:
		return model(0 if profile.x in [Terrain.MOUNTAIN, Terrain.PLAIN] else 1)
	var art := AtlasTexture.new()
	art.atlas = SPRITES
	art.region = REGIONS[profile.y * 3 + mini(profile.x, Terrain.RIVER)]
	art.filter_clip = true
	return art
