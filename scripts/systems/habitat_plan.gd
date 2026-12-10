class_name HabitatPlan
extends RefCounted

const VERSION = 3
const SCALE = 1.0
const SIZE = Vector2(2560, 1760)
const REGIONS = ["wild", "meadow", "snow", "gobi", "desert", "wetland"]
const NAMES = {"wild": "竹影林", "meadow": "风铃草原", "snow": "雪松岭", "gobi": "赤石戈壁", "desert": "金沙海", "wetland": "芦湾湿地"}
const IMAGES = {"wild": "forest", "meadow": "meadow", "snow": "snow", "gobi": "gobi", "desert": "desert", "wetland": "wetland"}
const CAMPFIRES = [Vector2(1280, 1510), Vector2(1280, 850)]
const SHORTCUT = Vector2(1280, 890)
const BOSS_GATE = Vector2(1280, 748)
const ARENA = Rect2(640, 48, 1280, 960)
const BOSS_CENTER = Vector2(1280, 400)
const SEED_SITES = {"wild": [Vector2(1010,1450),Vector2(1840,990)], "meadow": [Vector2(1010,1450),Vector2(1840,990)],
	"snow": [Vector2(1010,1450),Vector2(1840,990)], "gobi": [Vector2(1010,1450),Vector2(1840,990)],
	"desert": [Vector2(1010,1450),Vector2(1840,990)], "wetland": [Vector2(1010,1450),Vector2(1840,990)]}
const EXITS = {"wild": ["market", "meadow"], "meadow": ["wild", "snow", "gobi"], "snow": ["meadow"], "gobi": ["meadow", "desert"], "desert": ["gobi"], "wetland": ["harbor"]}
const ROADS = [Vector2(1280,1640), Vector2(1280,1300), Vector2(800,1260), Vector2(800,820), Vector2(1040,820), Vector2(1280,820),
	Vector2(1520,820), Vector2(1760,820), Vector2(1760,1260), Vector2(1280,1300)]
static var SITES: Dictionary = _sites()
static var PLACES: Dictionary = _places()
static var SIGNPOSTS: Dictionary = _signposts()
static var props: Dictionary = {}

static func spawn(region: String, from_region: String = "") -> Vector2:
	var index = EXITS[region].find(from_region)
	return Vector2(2200, 1320) if index == 2 else (Vector2(1280, 1280) if index == 1 else Vector2(1280, 1600))

static func _sites() -> Dictionary:
	var result = {}
	for region in REGIONS:
		var list: Array = []
		for i in range(22):
			var p = Vector2(800 + i * 180, 1430 + i % 2 * 100) if i < 5 else Vector2(650 + (i % 2) * 1220 + (i % 3) * 70, 1100 - (i / 2 - 2) * 45)
			list.append(p)
		result[region] = list
	return result

static func _places() -> Dictionary:
	var result = {}
	for region in REGIONS:
		var list: Array = []
		for i in range(EXITS[region].size()):
			var id: String = EXITS[region][i]
			list.append(["去" + NAMES.get(id, "临川港区" if id == "harbor" else "临川中心街"), Vector2(2200, 1320) if i == 2 else Vector2(1280, 1650 if i == 0 else 1260), id])
		for entry in [["林间木材",Vector2(690,1010),"wood"], ["深岩矿脉",Vector2(810,720),"ore"], ["前哨浆果",Vector2(1450,1460),"fruit"], ["生态深水钓台",Vector2(1870,980),"fish"]]: list.append(entry)
		result[region] = list
	return result

static func places(region: String) -> Array:
	var result: Array = []
	for entry in PLACES[region]:
		var id: String = entry[2]
		var site = {"title": entry[0], "door": entry[1], "page": 13, "owner": "按 E 互动"}
		if id in REGIONS or id in ["market", "harbor"]: site["region"] = id
		else: site["selected"] = id
		result.append(site)
	for i in range(2):
		result.append({"title": "入口猎人篝火" if i == 0 else "领主前庭篝火", "door": CAMPFIRES[i], "page": 13, "owner": "休整 · 托运 · 传送", "selected": "camp:%d" % i, "local": true})
	result.append({"title": "独木桥机关 · 从北侧放下", "door": SHORTCUT, "page": 13, "owner": "永久打开前哨近路", "selected": "shortcut", "local": true})
	result.append({"title": "领主秘境石门", "door": BOSS_GATE, "page": 13, "owner": "领主挑战", "selected": "boss", "local": true})
	return result

static func _signposts() -> Dictionary:
	var result = {}
	for region in REGIONS:
		result[region] = WorldSignpost.from_places(places(region).filter(func(p): return not p.get("local", false) or p.get("selected", "") == "boss"), true)
		for sign in result[region]: sign.pos += Vector2(20, 0)
		for sign in result[region]:
			for e in sign.entries:
				if e.target_id == "boss": e.stars = REGIONS.find(region) + 1
	return result

static func obstacles(region: String) -> Array:
	if props.has(region): return props[region]
	var result: Array = []
	for i in range(108):
		var p = Vector2(200 + posmod(i * 277 + REGIONS.find(region) * 83, 2130), 540 + posmod(i * 157, 1080))
		if not ground(p) or p.distance_to(BOSS_CENTER) < 390: continue
		if places(region).any(func(site): return site.door.distance_to(p) < 90): continue
		if SITES[region].any(func(site): return site.distance_to(p) < 60): continue
		if SEED_SITES[region].any(func(site): return site.distance_to(p) < 70): continue
		if ROADS.any(func(site): return site.distance_to(p) < 95): continue
		result.append({"pos": p, "radius": 12.0 + i % 3 * 5, "kind": "rock" if i % 3 == 0 or region in ["gobi", "desert"] else "tree"})
	props[region] = result
	return result

static func ground(p: Vector2) -> bool:
	return Rect2(160,1240,2240,440).has_point(p) or Rect2(420,520,600,810).has_point(p) or Rect2(1540,520,600,810).has_point(p) or Rect2(720,780,1120,120).has_point(p) or Rect2(1200,700,160,150).has_point(p) or p.distance_to(BOSS_CENTER) <= 360

static func walkable(region: String, p: Vector2, shortcut_open: bool = false) -> bool:
	if shortcut_open and Rect2(1220,880,120,420).has_point(p): return true
	if not ground(p): return false
	for prop in obstacles(region):
		if p.distance_squared_to(prop.pos) < prop.radius * prop.radius: return false
	return true
