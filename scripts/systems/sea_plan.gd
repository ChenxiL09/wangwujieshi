class_name SeaPlan
extends RefCounted

const SIZE = Vector2(2400, 1800)
const SCALE = 3.125
const SPAWN = Vector2(265, 1500)
const HOMEWARD = Vector2(142, 1590)
const ROUTES = ["coast","reef","abyss","star"]
const POINTS = {
	"star": [["沉星古灯塔",Vector2(125,165)],["星渊宝藏货栈",Vector2(613,276)],["陨光泊位",Vector2(208,328)],["星渊鱼群",Vector2(407,429)],["黄金海路沉船",Vector2(504,144)]],
	"coast": [["落霞灯塔", Vector2(214, 210)], ["青蒲岛货栈", Vector2(546, 243)], ["竹湾背风泊位", Vector2(269, 175)], ["浅湾鱼群", Vector2(306, 284)], ["旧商船沉点", Vector2(410, 330)]],
	"reef": [["珊瑚信标", Vector2(155, 163)], ["花礁驿栈", Vector2(487, 239)], ["暖潮泊位", Vector2(223, 122)], ["珊瑚鱼群", Vector2(221, 295)], ["沉水石门", Vector2(365, 348)]],
	"abyss": [["雾角灯塔", Vector2(266, 165)], ["鸣潮驿", Vector2(526, 270)], ["白浪泊位", Vector2(264, 107)], ["冷流鱼群", Vector2(367, 192)], ["静潮沉船", Vector2(383, 265)]]
}
const DANGERS = {
	"coast": [Rect2(143, 142, 42, 57), Rect2(591, 251, 53, 65)],
	"reef": [Rect2(232, 91, 63, 63), Rect2(464, 348, 87, 64)],
	"abyss": [Rect2(323, 313, 133, 94), Rect2(561, 132, 135, 82)],
	"star": [Rect2(285,220,75,92),Rect2(567,363,85,75)]
}
const RITUALS = {"coast":"黑帆警戒浮标","reef":"沉水古钟","abyss":"雾角灯塔紫焰","star":"浮空陨石阵眼"}
const RITUAL_POINTS = {"coast":[Vector2(176,366),Vector2(331,399),Vector2(472,309)],"reef":[Vector2(310,337),Vector2(365,348),Vector2(400,306)],
	"abyss":[Vector2(266,167)],"star":[Vector2(151,406),Vector2(419,364),Vector2(506,218)]}
const SALVAGE_EXTRA = {"coast":[Vector2(212,425),Vector2(526,407)],"reef":[Vector2(187,315),Vector2(542,315)],
	"abyss":[Vector2(210,276),Vector2(505,333)],"star":[Vector2(246,114),Vector2(617,404)]}
const ARENAS = {"coast":Vector2(410,375),"reef":Vector2(365,290),"abyss":Vector2(345,206),"star":Vector2(423,249)}
static var shores = {
	"coast": [PackedVector2Array([Vector2(0,0),Vector2(300,0),Vector2(345,23),Vector2(350,52),Vector2(279,93),Vector2(259,115),Vector2(270,151),Vector2(223,163),Vector2(192,160),Vector2(180,145),Vector2(145,145),Vector2(111,160),Vector2(62,160),Vector2(0,135)]),
		PackedVector2Array([Vector2(768,127),Vector2(716,136),Vector2(683,154),Vector2(636,178),Vector2(621,205),Vector2(643,231),Vector2(645,261),Vector2(660,288),Vector2(702,311),Vector2(768,308)])],
	"reef": [PackedVector2Array([Vector2(103,39),Vector2(164,44),Vector2(208,52),Vector2(246,70),Vector2(234,108),Vector2(196,133),Vector2(135,145),Vector2(89,130),Vector2(56,108),Vector2(64,82)]),
		PackedVector2Array([Vector2(768,133),Vector2(665,133),Vector2(622,162),Vector2(564,203),Vector2(554,223),Vector2(558,258),Vector2(618,291),Vector2(683,296),Vector2(768,273)])],
	"abyss": [PackedVector2Array([Vector2(10,87),Vector2(77,30),Vector2(138,10),Vector2(199,17),Vector2(239,83),Vector2(251,111),Vector2(234,147),Vector2(181,158),Vector2(97,170),Vector2(41,125)]),
		PackedVector2Array([Vector2(768,200),Vector2(707,174),Vector2(666,190),Vector2(619,227),Vector2(600,253),Vector2(632,294),Vector2(691,319),Vector2(768,331)])],
	"star": [PackedVector2Array([Vector2(0,0),Vector2(420,0),Vector2(371,37),Vector2(271,68),Vector2(198,48),Vector2(75,83),Vector2(0,72)]),
		PackedVector2Array([Vector2(658,57),Vector2(707,47),Vector2(747,81),Vector2(715,120),Vector2(668,107)]),
		PackedVector2Array([Vector2(768,516),Vector2(658,482),Vector2(567,519),Vector2(492,576),Vector2(768,576)])]
}

static func walkable(route: String, at: Vector2) -> bool:
	if not Rect2(Vector2(22, 24), SIZE - Vector2(44, 50)).has_point(at): return false
	for shore in shores[route]:
		if Geometry2D.is_point_in_polygon(at / SCALE, shore): return false
	return true

static func hazards(route: String, at: Vector2) -> bool:
	return DANGERS[route].any(func(zone): return zone.has_point(at / SCALE))

static func arena(route: String) -> Vector2:
	return ARENAS[route] * SCALE

static func ritual_points(route: String) -> Array:
	return RITUAL_POINTS[route].map(func(p): return p * SCALE)

static func salvage_points(route: String) -> Array:
	return ([POINTS[route][4][1]] + SALVAGE_EXTRA[route]).map(func(p): return p * SCALE)

static func current(route: String, at: Vector2, minute: float) -> Vector2:
	var offset = at - arena(route)
	match route:
		"coast": return Vector2(12, -6) + Vector2(sin(at.y / 170), cos(at.x / 210)) * 7
		"reef": return Vector2(26, 7) * sin(minute * .022)
		"abyss": return offset.normalized().orthogonal() * (36 + sin(at.y / 150) * 22) - offset.normalized() * 9
		"star":
			var ring = absf(offset.length() - 390)
			return offset.normalized().orthogonal() * (146 if ring < 97 else 15)
	return Vector2.ZERO

static func places(route: String, day: int) -> Array:
	var result = [{"title": "沿航道返回临川港", "owner": "船舱货物安全入库", "door": HOMEWARD, "page": 12, "region": "harbor"}]
	var activity = ["survey", "cargo", "anchor", "fish", "treasure"]
	var descriptions = ["勘测航标", "交付商会货物", "补给与维修", "海上垂钓", "打捞沉船遗物"]
	for i in range(activity.size()):
		var entry = POINTS[route][i]
		result.append({"title": entry[0], "door": entry[1] * SCALE, "owner": descriptions[i], "page": 13 if i >= 3 else 19, "selected": activity[i]})
	var rescue = [Vector2(485, 104), Vector2(573, 399), Vector2(399, 428)][posmod(day + ["coast", "reef", "abyss"].find(route), 3)]
	result.append({"title": "求援信号", "door": rescue * SCALE, "owner": "接引遇险渔船", "page": 19, "selected": "rescue"})
	return result
