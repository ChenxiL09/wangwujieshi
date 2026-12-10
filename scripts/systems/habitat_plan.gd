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
const RITUALS = {"wild":"斩断封门赤竹", "wetland":"鸣响渡口沉钟", "meadow":"敲响高地风铃",
	"gobi":"剖开地心黑皮原石", "snow":"转正冰晶镜", "desert":"与黄金天平共鸣"}
const TRAILS = {
	"wild":[Vector2(1280,1640),Vector2(1190,1460),Vector2(880,1320),Vector2(795,1175),Vector2(925,1030),Vector2(892,844),Vector2(1280,822),Vector2(1280,650)],
	"wetland":[Vector2(1280,1640),Vector2(1450,1470),Vector2(1830,1330),Vector2(1960,1070),Vector2(1810,855),Vector2(1510,832),Vector2(1280,810)],
	"meadow":[Vector2(1280,1640),Vector2(1015,1230),Vector2(829,975),Vector2(1280,770),Vector2(1730,1120),Vector2(2120,1290)],
	"gobi":[Vector2(1280,1640),Vector2(930,1440),Vector2(752,1220),Vector2(757,922),Vector2(1000,829),Vector2(1400,836),Vector2(1810,1000),Vector2(2170,1310)],
	"snow":[Vector2(1280,1640),Vector2(1710,1425),Vector2(1850,1220),Vector2(1800,872),Vector2(1660,824),Vector2(1280,772),Vector2(1280,648)],
	"desert":[Vector2(1280,1640),Vector2(1280,1390),Vector2(1040,1060),Vector2(1110,909),Vector2(1280,820),Vector2(1280,618)]
}
const STAGE_PROP_OFFSETS = {"wild":[Vector2(-158,-127),Vector2(158,-127),Vector2(-158,137),Vector2(158,137)],
	"wetland":[Vector2(-175,40),Vector2(169,-55),Vector2(99,155)], "meadow":[Vector2(-203,0),Vector2(203,0),Vector2(0,-185),Vector2(0,184)],
	"gobi":[Vector2(-140,60),Vector2(142,55),Vector2(-80,-170)], "snow":[Vector2(-130,-80),Vector2(130,-80),Vector2(-130,120),Vector2(130,120)],
	"desert":[Vector2(0,-180),Vector2(215,20),Vector2(-215,20)]}
const SECRETS = {"wild":"竹溪水帘", "wetland":"退潮沉石台", "meadow":"风丘遗窖", "gobi":"十字裂岩", "snow":"背风冰泉", "desert":"半埋商队碑"}
const HAZARDS = {"wild":"悬垂蜂巢","wetland":"沼气浮泡","meadow":"滚木堆","gobi":"火晶簇","snow":"松动冰锥","desert":"风化盐柱"}
const SEED_SITES = {"wild": [Vector2(1010,1450),Vector2(1840,990)], "meadow": [Vector2(1010,1450),Vector2(1840,990)],
	"snow": [Vector2(1010,1450),Vector2(1840,990)], "gobi": [Vector2(1010,1450),Vector2(1840,990)],
	"desert": [Vector2(1010,1450),Vector2(1840,990)], "wetland": [Vector2(1010,1450),Vector2(1840,990)]}
const EXITS = {"wild": ["market", "meadow"], "meadow": ["wild", "snow", "gobi"], "snow": ["meadow"], "gobi": ["meadow", "desert"], "desert": ["gobi"], "wetland": ["harbor"]}
static var SITES: Dictionary = _sites()
static var PLACES: Dictionary = _places()
static var SIGNPOSTS: Dictionary = _signposts()
static var props: Dictionary = {}

static func spawn(region: String, from_region: String = "") -> Vector2:
	var index = EXITS[region].find(from_region)
	return Vector2(2200, 1320) if index == 2 else (Vector2(1280, 1280) if index == 1 else Vector2(1280, 1600))

static func ritual_sites(region: String) -> Array:
	match region:
		"wild": return [Vector2(1212, 747), BOSS_GATE, Vector2(1348, 747)]
		"wetland": return [Vector2(1220, 756), BOSS_GATE, Vector2(1340, 756)]
		"meadow": return [Vector2(875, 965), Vector2(1720, 1075), BOSS_GATE]
		"snow": return [Vector2(1150, 710), BOSS_GATE, Vector2(1410, 710)]
		_: return [BOSS_GATE]

static func stage_props(region: String) -> Array:
	return STAGE_PROP_OFFSETS[region].map(func(p): return BOSS_CENTER + p)

static func in_arena(region: String, p: Vector2) -> bool:
	var offset = (p - BOSS_CENTER).abs()
	if region == "wild": return maxf(offset.x, offset.y) <= 280 and offset.x + offset.y <= 437
	if region == "wetland": return Rect2(997, 158, 566, 494).has_point(p)
	if region == "gobi": return (offset * Vector2(.89, 1.18)).length() <= 320
	return offset.length() <= 328

static func secret_sites(region: String) -> Array:
	return [Vector2(724 + REGIONS.find(region) * 19, 1120), Vector2(1768 + REGIONS.find(region) * 15, 700)]

const RIVER_CACHE = Vector2(2052,1518)
const RIVER_CACHE_NAME = "半沉石兽 · 旧商路暗窖"

static func hazards(region: String) -> Array:
	return [Vector2(913,1310),Vector2(1795+REGIONS.find(region)*13,924)]

static func _sites() -> Dictionary:
	var result = {}
	for region in REGIONS:
		var list: Array = []
		for i in range(22):
			var p = Vector2(800 + i * 180, 1430 + i % 2 * 100) if i < 5 else Vector2(650 + (i % 2) * 1220 + (i % 3) * 70, 1100 - (i / 2 - 2) * 45)
			if region == "wild" and i == 6: p = Vector2(1160, 1437)
			if region == "wild" and i == 8: p = Vector2(1370, 1352)
			if region == "snow" and Rect2(430,958,370,126).has_point(p): p.x = 858 + i % 3 * 35
			if region == "wetland" and Rect2(430,930,470,75).has_point(p): p.x = 928 + i % 3 * 25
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
		var timber = Vector2(872,1030) if region == "snow" else Vector2(690,1010)
		for entry in [["林间木材",timber,"wood"], ["深岩矿脉",Vector2(810,720),"ore"], ["前哨浆果",Vector2(1450,1460),"fruit"], ["生态深水钓台",Vector2(1870,980),"fish"]]: list.append(entry)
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
	var bridge = {"wild":"放倒过溪巨竹", "wetland":"解缆渡船", "meadow":"放下风车吊桥", "gobi":"修复矿道吊梯", "snow":"架设冰湖栈道", "desert":"打开绿洲石闸"}
	result.append({"title": bridge[region], "door": SHORTCUT, "page": 13, "owner": "永久打开前哨近路", "selected": "shortcut", "local": true})
	result.append({"title": RITUALS[region], "door": BOSS_GATE, "page": 13, "owner": "唤醒领主", "selected": "boss", "local": true})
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
	for i in range(53 if region == "meadow" else 108):
		var p = Vector2(200 + posmod(i * 277 + REGIONS.find(region) * 83, 2130), 540 + posmod(i * 157, 1080))
		if not ground(p, region) or p.distance_to(BOSS_CENTER) < 390: continue
		if places(region).any(func(site): return site.door.distance_to(p) < 90): continue
		if SITES[region].any(func(site): return site.distance_to(p) < 60): continue
		if SEED_SITES[region].any(func(site): return site.distance_to(p) < 70): continue
		if (TRAILS[region] + ritual_sites(region) + secret_sites(region)).any(func(site): return site.distance_to(p) < 95): continue
		if region == "wild" and p.distance_to(RIVER_CACHE) < 70: continue
		result.append({"pos": p, "radius": 12.0 + i % 3 * 5, "kind": "rock" if i % 3 == 0 or region in ["gobi", "desert"] else "tree"})
	props[region] = result
	return result

static func ground(p: Vector2, region: String = "wild") -> bool:
	if Rect2(160,1240,2240,440).has_point(p) or in_arena(region, p): return true
	if Rect2(1090,646,380,243).has_point(p) or Rect2(720,780,1150,120).has_point(p): return true
	var west = Rect2(420,520,600,810).has_point(p)
	var east = Rect2(1540,520,600,810).has_point(p)
	match region:
		"wild":
			var stream = p.y - (1180 + sin((p.x - 780) / 180.0) * 76)
			if absf(stream) < 37 and (p.x < 835 or p.x > 920) and (p.x < 1800 or p.x > 1850): return false
		"wetland":
			if Rect2(430, 930, 470, 75).has_point(p) or Rect2(1650,1130,455,72).has_point(p): return false
			return west or east or Rect2(1380, 922, 420, 108).has_point(p)
		"meadow":
			return Rect2(384,560,1790,744).has_point(p) and (p.y > 910 or p.x < 1020 or p.x > 1500)
		"gobi":
			if Rect2(1020,905,520,334).has_point(p): return p.x < 1080 or p.x > 1480
		"snow":
			if Rect2(430,958,370,126).has_point(p): return false
			return west or east or Rect2(920,1154,744,88).has_point(p)
		"desert":
			if (p - Vector2(1280,1120)).length() < 141: return false
			return west or east or Rect2(1020,875,520,126).has_point(p) or Rect2(1020,1001,98,240).has_point(p)
	return west or east

static func walkable(region: String, p: Vector2, shortcut_open: bool = false) -> bool:
	if shortcut_open and Rect2(1220,880,120,420).has_point(p): return true
	if not ground(p, region): return false
	for prop in obstacles(region):
		if p.distance_squared_to(prop.pos) < prop.radius * prop.radius: return false
	return true
