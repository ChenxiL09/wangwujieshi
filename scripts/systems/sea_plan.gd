class_name SeaPlan
extends RefCounted

const SIZE = Vector2(1152, 768)
const SCALE = 1.5
const SPAWN = Vector2(146, 610)
const POINTS = {
	"star": [["沉星古灯塔",Vector2(266,165)],["星渊宝藏货栈",Vector2(526,270)],["陨光泊位",Vector2(264,107)],["星渊鱼群",Vector2(367,192)],["黄金海路沉船",Vector2(383,265)]],
	"coast": [["落霞灯塔", Vector2(214, 210)], ["青蒲岛货栈", Vector2(546, 243)], ["竹湾背风泊位", Vector2(269, 175)], ["浅湾鱼群", Vector2(306, 284)], ["旧商船沉点", Vector2(410, 330)]],
	"reef": [["珊瑚信标", Vector2(155, 163)], ["花礁驿栈", Vector2(487, 239)], ["暖潮泊位", Vector2(223, 122)], ["珊瑚鱼群", Vector2(221, 295)], ["沉水石门", Vector2(365, 348)]],
	"abyss": [["雾角灯塔", Vector2(266, 165)], ["鸣潮驿", Vector2(526, 270)], ["白浪泊位", Vector2(264, 107)], ["冷流鱼群", Vector2(367, 192)], ["静潮沉船", Vector2(383, 265)]]
}
const DANGERS = {
	"coast": [Rect2(143, 142, 42, 57), Rect2(591, 251, 53, 65)],
	"reef": [Rect2(232, 91, 63, 63), Rect2(464, 348, 87, 64)],
	"abyss": [Rect2(323, 313, 133, 94), Rect2(561, 132, 135, 82)]
}
static var shores = {
	"coast": [PackedVector2Array([Vector2(0,0),Vector2(300,0),Vector2(345,23),Vector2(350,52),Vector2(279,93),Vector2(259,115),Vector2(270,151),Vector2(223,163),Vector2(192,160),Vector2(180,145),Vector2(145,145),Vector2(111,160),Vector2(62,160),Vector2(0,135)]),
		PackedVector2Array([Vector2(768,127),Vector2(716,136),Vector2(683,154),Vector2(636,178),Vector2(621,205),Vector2(643,231),Vector2(645,261),Vector2(660,288),Vector2(702,311),Vector2(768,308)])],
	"reef": [PackedVector2Array([Vector2(103,39),Vector2(164,44),Vector2(208,52),Vector2(246,70),Vector2(234,108),Vector2(196,133),Vector2(135,145),Vector2(89,130),Vector2(56,108),Vector2(64,82)]),
		PackedVector2Array([Vector2(768,133),Vector2(665,133),Vector2(622,162),Vector2(564,203),Vector2(554,223),Vector2(558,258),Vector2(618,291),Vector2(683,296),Vector2(768,273)])],
	"abyss": [PackedVector2Array([Vector2(10,87),Vector2(77,30),Vector2(138,10),Vector2(199,17),Vector2(239,83),Vector2(251,111),Vector2(234,147),Vector2(181,158),Vector2(97,170),Vector2(41,125)]),
		PackedVector2Array([Vector2(768,200),Vector2(707,174),Vector2(666,190),Vector2(619,227),Vector2(600,253),Vector2(632,294),Vector2(691,319),Vector2(768,331)])]
}

static func walkable(route: String, at: Vector2) -> bool:
	if not Rect2(Vector2(22, 24), SIZE - Vector2(44, 50)).has_point(at): return false
	for shore in shores["abyss" if route=="star" else route]:
		if Geometry2D.is_point_in_polygon(at / SCALE, shore): return false
	return true

static func hazards(route: String, at: Vector2) -> bool:
	return DANGERS["abyss" if route=="star" else route].any(func(zone): return zone.has_point(at / SCALE))

static func places(route: String, day: int) -> Array:
	var result = [{"title": "沿航道返回临川港", "owner": "返航并结算救援", "door": Vector2(110, 661), "page": 12, "region": "harbor"}]
	var activity = ["survey", "cargo", "anchor", "fish", "treasure"]
	var descriptions = ["勘测航标", "交付商会货物", "补给与维修", "海上垂钓", "打捞沉船遗物"]
	for i in range(activity.size()):
		var entry = POINTS["abyss" if route=="star" else route][i]
		result.append({"title": entry[0], "door": entry[1] * SCALE, "owner": descriptions[i], "page": 13 if i >= 3 else 19, "selected": activity[i]})
	var rescue = [Vector2(485, 104), Vector2(573, 399), Vector2(399, 428)][posmod(day + ["coast", "reef", "abyss"].find(route), 3)]
	result.append({"title": "求援信号", "door": rescue * SCALE, "owner": "接引遇险渔船", "page": 19, "selected": "rescue"})
	return result
