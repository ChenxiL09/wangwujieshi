class_name DistrictPlan
extends RefCounted

const SCALE = 1.25
const SIZE = Vector2(960, 640)
const NAMES = {"ranch": "西郊农庄", "civic": "镇务街", "harbor": "临川港区"}
const ARRIVAL = {
	"ranch": Vector2(360, 457), "civic": Vector2(343, 449), "civic:harbor": Vector2(563, 422),
	"harbor": Vector2(384, 70), "harbor:sea": Vector2(382, 405),
	"harbor:civic": Vector2(79, 55), "harbor:wetland": Vector2(689, 164)
}
const ENTRIES = {
	"ranch": [
		["回临川镇", Vector2(360, 483), 0, ">market", "沿南门回镇"],
		["农庄事务屋", Vector2(347, 142), 3, "", "买种、扩建与耕种"],
		["西郊牧场", Vector2(626, 169), 16, "", "喂养、育种和畜产品"]],
	"civic": [
		["回中心街", Vector2(344, 483), 0, ">market", "沿石桥回镇"],
		["去临川港区", Vector2(563, 478), 12, ">harbor", "沿河滨大道去码头"],
		["镇务所", Vector2(146, 226), 18, "", "竞选与镇务建设"],
		["镇志馆", Vector2(418, 211), 21, "", "作物、家畜和万物图鉴"],
		["农贸合作社", Vector2(667, 195), 20, "", "农产出货与收购"],
		["居民告示栏", Vector2(420, 315), 17, "", "委托发布与统一交付"]],
	"harbor": [
		["回中心街", Vector2(382, 30), 0, ">market", "沿北大道回镇"],
		["去镇务街", Vector2(67, 26), 18, ">civic", "沿西侧巷道去镇务街"],
		["临川航运商会", Vector2(224, 158), 12, "cargo", "领取各条航线的货单"],
		["青湾船坞", Vector2(586, 176), 12, "yard", "购船、改装和维修"],
		["临川码头 · 登船", Vector2(382, 435), 12, "", "选择目的海域"],
		["去芦湾湿地", Vector2(718, 156), 13, ">wetland", "沿芦苇岸出港"]]
}
const BELLS = {"market":Vector2(473,200),"ranch":Vector2(551,485),"civic":Vector2(390,433),"harbor":Vector2(450,409)}
const FESTIVAL_SPOTS = {"auction":Vector2(470,348),"feast":Vector2(141,300),"contest":Vector2(481,311),"lantern":Vector2(511,464)}
const SOCIAL_SPOTS = {
	"beds":["ranch",Vector2(275,392)],"tea":["market",Vector2(154,300)],"well":["market",Vector2(378,281)],
	"dock":["harbor",Vector2(465,500)],"yard":["harbor",Vector2(713,219)],"shore":["market",Vector2(432,429)],
	"archive":["civic",Vector2(491,284)],"notice":["civic",Vector2(512,354)],"north":["market",Vector2(357,176)],
	"workshop":["market",Vector2(577,427)],"clinic":["market",Vector2(601,297)],"office":["civic",Vector2(225,248)],
	"jade":["market",Vector2(107,169)],"relic":["market",Vector2(268,173)]}
const BLOCKS = {
	"ranch": [Rect2(171, 19, 260, 116), Rect2(477, 25, 245, 125), Rect2(2, 64, 109, 81),
		Rect2(400, 173, 300, 9), Rect2(391, 174, 13, 72), Rect2(393, 269, 14, 101),
		Rect2(404, 360, 115, 10), Rect2(556, 360, 159, 10), Rect2(697, 174, 15, 196),
		Rect2(0, 414, 333, 41), Rect2(394, 415, 374, 35)],
	"civic": [Rect2(0, 2, 281, 196), Rect2(306, 7, 230, 192), Rect2(557, 0, 211, 186),
		Rect2(212, 267, 97, 54), Rect2(518, 233, 154, 72), Rect2(20, 337, 113, 96),
		Rect2(133, 385, 135, 58), Rect2(425, 371, 114, 76)],
	"harbor": [Rect2(114, 18, 217, 134), Rect2(437, 10, 248, 143), Rect2(0, 179, 105, 84),
		Rect2(580, 186, 113, 78), Rect2(223, 181, 52, 56), Rect2(477, 181, 65, 56)]
}
static var land = {
	"ranch": PackedVector2Array([Vector2(333,500), Vector2(398,500), Vector2(394,424), Vector2(641,401), Vector2(729,369), Vector2(717,274), Vector2(720,167), Vector2(671,78), Vector2(472,58), Vector2(239,99), Vector2(103,79), Vector2(47,180), Vector2(23,364), Vector2(98,397), Vector2(333,407)]),
	"civic": PackedVector2Array([Vector2(296,507), Vector2(395,507), Vector2(395,434), Vector2(507,423), Vector2(521,477), Vector2(522,506), Vector2(611,506), Vector2(624,440), Vector2(652,377), Vector2(733,303), Vector2(753,256), Vector2(734,164), Vector2(641,142), Vector2(510,183), Vector2(323,186), Vector2(294,113), Vector2(278,176), Vector2(191,177), Vector2(124,187), Vector2(24,224), Vector2(51,312), Vector2(88,332), Vector2(175,366), Vector2(269,368), Vector2(296,427)]),
	"harbor": PackedVector2Array([Vector2(289,506), Vector2(475,506), Vector2(449,332), Vector2(658,333), Vector2(759,306), Vector2(755,172), Vector2(730,113), Vector2(686,74), Vector2(682,91), Vector2(708,150), Vector2(664,173), Vector2(452,158), Vector2(411,119), Vector2(410,13), Vector2(355,13), Vector2(350,112), Vector2(331,147), Vector2(182,157), Vector2(121,134), Vector2(109,68), Vector2(104,17), Vector2(39,17), Vector2(69,83), Vector2(55,130), Vector2(10,155), Vector2(16,312), Vector2(90,328), Vector2(319,330)])
}

static func spawn(region: String, origin: String = "") -> Vector2:
	return ARRIVAL.get(region + ":" + origin, ARRIVAL[region]) * SCALE

static func light_phase(minute: float) -> int:
	return int(minute >= 540) + int(minute >= 990) + int(minute >= 1170)

static func light_tint(minute: float) -> Color:
	var tones = [Color("f2d3a5"), Color("fff9eb"), Color("ffd19a"), Color("7089bc")]
	var times = [390.0, 565.0, 1055.0, 1210.0]
	for i in range(3):
		if minute < times[i+1]:
			var weight = smoothstep(times[i],times[i+1],minute)
			return tones[i].lerp(tones[i+1],weight)
	return tones[3]

static func shift(minute: float) -> int:
	return int(minute >= 540) + int(minute >= 990)

static func street_event(state: Dictionary) -> int:
	return posmod(int(state.day)+floori((float(state.life.minute)-360)/110.0),3)

static func stop_for(person: Dictionary, minute: float, weather: String) -> Array:
	if weather in ["降雨","暴雨"] and person.id == "captain" and minute >= 540: return SOCIAL_SPOTS.tea
	if weather in ["降雨","暴雨"] and person.id == "herbalist" and minute < 540: return SOCIAL_SPOTS.clinic
	return SOCIAL_SPOTS[person.stops[shift(minute)]]

static func plot(index: int) -> Rect2:
	return Rect2(Vector2(42 + (index % 4) * 68, 194 + floori(index / 4.0) * 56) * SCALE, Vector2(57, 44) * SCALE)

static func places(region: String) -> Array:
	var result: Array = []
	for entry in ENTRIES[region]:
		var action: String = entry[3]
		var place = {"title": entry[0], "door": entry[1] * SCALE, "page": entry[2], "owner": entry[4]}
		if action.begins_with(">"): place["region"] = action.substr(1)
		elif not action.is_empty(): place["selected"] = action
		result.append(place)
	if region == "ranch":
		for i in range(12):
			result.append({"title": "%02d 号地块" % (i + 1), "door": plot(i).get_center(), "page": 3, "owner": "开垦、种植与收获",
				"selected": "plot:%d" % i, "local": true})
	return result

static func walkable(region: String, position: Vector2) -> bool:
	var point = position / SCALE
	if not Geometry2D.is_point_in_polygon(point, land[region]): return false
	return not BLOCKS[region].any(func(block): return block.has_point(point))

static var SIGNPOSTS: Dictionary = _signposts()

static func _signposts() -> Dictionary:
	var result = {}
	for region in NAMES:
		result[region] = WorldSignpost.from_places(places(region).filter(func(p): return not p.get("local", false)), false)
		for sign in result[region]:
			var p: Vector2 = sign.pos
			for shift in [Vector2(14, 0), Vector2(-14, 0), Vector2(0, 14), Vector2(0, -14), Vector2.ZERO]:
				if walkable(region, p + shift):
					sign.pos = p + shift
					break
	return result
