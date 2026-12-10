class_name TownPlan
extends RefCounted
## Coordinates match the complete town painting at two image pixels per world unit.

const VERSION = 2
const SIZE = Vector2(724, 543)
const SPAWN = Vector2(307, 198)
const EAST_SPAWN = Vector2(485, 278)
const HOME_RETURN = Vector2(684, 188)
const WILD_RETURN = Vector2(35, 176)
const HARBOR_GATE = Vector2(399, 472)
const CIVIC_GATE = Vector2(320, 169)
const CASINO_SIGN = Vector2(397, 361)
const NOTICE = Vector2(333, 269)
const PLACES = [
	{"title": "原石铺", "owner": "老周", "door": Vector2(130, 166), "page": 1},
	{"title": "古玩斋", "owner": "林掌柜", "door": Vector2(250, 166), "page": 2},
	{"title": "粮食商会", "owner": "苏闻", "door": Vector2(400, 166), "page": 4},
	{"title": "万物客栈 · 宅契", "owner": "永久买断与宅院扩建", "door": Vector2(561, 170), "page": 9},
	{"title": "去西郊农庄", "owner": "独立耕地与牧场", "door": Vector2(186, 401), "page": 3, "region": "ranch"},
	{"title": "市闻告示", "owner": "今日消息与生活手账", "door": NOTICE + Vector2(0, 12), "page": 5},
	{"title": "春来饭店", "owner": "临街热饭与小菜", "door": Vector2(112, 297), "page": 7},
	{"title": "杏林医院", "owner": "问诊与治疗", "door": Vector2(570, 298), "page": 8},
	{"title": "星火铁匠铺", "owner": "工具、强化与制作", "door": Vector2(543, 416), "page": 11},
	{"title": "百货杂铺", "owner": "补给与收购", "door": Vector2(299, 416), "page": 6},
	{"title": "不夜赌坊", "owner": "娱乐筹码与牌桌", "door": Vector2(396, 416), "page": 14},
	{"title": "万物行 · 祖传老铺", "owner": "宠物、水族馆与收藏", "door": Vector2(685, 172), "page": 10, "region": "home"},
	{"title": "去竹影林", "owner": "沿西侧林道出镇", "door": Vector2(24, 176), "page": 13, "region": "wild"},
	{"title": "临川港区 · 去码头", "owner": "沿南桥到航运商会、船坞和登船码头", "door": HARBOR_GATE, "page": 12, "region": "harbor"},
	{"title": "去镇务街", "owner": "镇务所、农贸合作社与镇志馆", "door": CIVIC_GATE, "page": 18, "region": "civic"}
]
const SMALL_PROPS = [Rect2(346, 231, 54, 29), Rect2(438, 208, 19, 26), Rect2(324, 259, 18, 13)]
static var buildings = [
	PackedVector2Array([Vector2(24,219), Vector2(64,192), Vector2(90,181), Vector2(173,181), Vector2(228,210), Vector2(241,242), Vector2(231,281), Vector2(200,296), Vector2(53,294), Vector2(24,274)]),
	PackedVector2Array([Vector2(505,229), Vector2(528,195), Vector2(550,184), Vector2(632,183), Vector2(669,223), Vector2(665,270), Vector2(652,292), Vector2(520,291), Vector2(507,276)]),
	PackedVector2Array([Vector2(218,340), Vector2(241,312), Vector2(302,309), Vector2(324,339), Vector2(326,406), Vector2(218,407)]),
	PackedVector2Array([Vector2(333,339), Vector2(356,310), Vector2(436,305), Vector2(460,333), Vector2(463,407), Vector2(333,407)]),
	PackedVector2Array([Vector2(490,346), Vector2(513,318), Vector2(609,310), Vector2(654,339), Vector2(655,407), Vector2(491,407)]),
	PackedVector2Array([Vector2(28,334), Vector2(53,309), Vector2(147,310), Vector2(173,333), Vector2(173,420), Vector2(27,421)])
]
static var pond = PackedVector2Array([Vector2(700,249), Vector2(724,247), Vector2(724,412), Vector2(686,399), Vector2(658,364), Vector2(659,325), Vector2(665,309), Vector2(656,294), Vector2(684,281)])

static func walkable(p: Vector2) -> bool:
	if Rect2(385, 440, 43, 41).has_point(p) or Rect2(351, 475, 87, 27).has_point(p): return true
	if not Rect2(18, 160, 688, 285).has_point(p): return false
	if Geometry2D.is_point_in_polygon(p, pond) and not Rect2(648, 285, 55, 22).has_point(p): return false
	for block in SMALL_PROPS:
		if block.has_point(p): return false
	for block in buildings:
		if Geometry2D.is_point_in_polygon(p, block): return false
	return true

static func draw(c: CanvasItem, texture: Texture2D) -> void:
	c.draw_rect(Rect2(-500, -500, 1724, 1543), Color("27655e"))
	c.draw_texture_rect(texture, Rect2(Vector2.ZERO, SIZE), false)
	c.draw_rect(Rect2(CASINO_SIGN - Vector2(52, 9), Vector2(104, 17)), Color("67412f"))
	c.draw_rect(Rect2(CASINO_SIGN - Vector2(50, 7), Vector2(100, 13)), Color("efd8aa"))
	for x in [-12, 11]: c.draw_rect(Rect2(NOTICE + Vector2(x, -7), Vector2(2, 17)), Color("69482e"))
	c.draw_rect(Rect2(NOTICE - Vector2(17, 22), Vector2(34, 23)), Color("67472f"))
	c.draw_rect(Rect2(NOTICE - Vector2(14, 19), Vector2(28, 17)), Color("f2dba4"))
	for line in range(3): c.draw_rect(Rect2(NOTICE + Vector2(-9, -14 + line * 4), Vector2(18 - line * 3, 1)), Color("a0784d"))

static var SIGNPOSTS: Array = _signposts()

static func _signposts() -> Array:
	var result = WorldSignpost.from_places(PLACES, false).slice(0, 4)
	var positions = [Vector2(332, 193), Vector2(54, 176), Vector2(194, 398), Vector2(405, 432)]
	for i in range(result.size()): result[i].pos = positions[i]
	return result
