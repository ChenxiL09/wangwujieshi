class_name WorldSignpost
extends RefCounted

static func badge(c: CanvasItem, at: Vector2, style: String, time: float) -> void:
	var p = (at+Vector2(0,-47+sin(time*3)*2)).round()
	var color = Color({"up":"eb8b63","down":"79d3a6","gem":"ffe292","market":"f39963","museum":"9de0c5"}.get(style,"ffe292"))
	c.draw_rect(Rect2(p-Vector2(8,8),Vector2(16,16)),Color("253c37"))
	c.draw_rect(Rect2(p-Vector2(8,8),Vector2(16,16)),Color(color,.68),false)
	if style in ["up","down"]:
		var d = -1 if style == "up" else 1
		c.draw_colored_polygon(PackedVector2Array([p+Vector2(0,6*d),p+Vector2(5,-d),p+Vector2(2,-d),p+Vector2(2,-5*d),p+Vector2(-2,-5*d),p+Vector2(-2,-d),p-Vector2(5,d)]),color)
	elif style == "market":
		c.draw_rect(Rect2(p-Vector2(4,5),Vector2(8,9)),color)
		c.draw_line(p+Vector2(0,3),p+Vector2(0,6),color,1.5)
	else:
		c.draw_colored_polygon(PackedVector2Array([p-Vector2(0,5),p+Vector2(6,0),p+Vector2(0,6),p-Vector2(6,0)]),color)

static func signs(region: String) -> Array:
	if region == "market": return TownPlan.SIGNPOSTS
	if DistrictPlan.NAMES.has(region): return DistrictPlan.SIGNPOSTS[region]
	return HabitatPlan.SIGNPOSTS.get(region, [])

static func from_places(places: Array, wild: bool) -> Array:
	var result: Array = []
	for site in places:
		var entries: Array = []
		for target in places:
			if target.get("local", false) and target.get("selected","")!="boss": continue
			entries.append({"dir": site.door.direction_to(target.door), "label": target.title,
				"target_id": target.get("region", target.get("selected", "page:%d" % target.page)),
				"kind": "boss" if str(target.get("selected", "")).begins_with("boss") else ("safe" if target.has("region") else "resource"), "stars": 0, "point": target.door, "page": target.page})
		entries.sort_custom(func(a,b):return site.door.distance_squared_to(a.point)<site.door.distance_squared_to(b.point))
		result.append({"pos": site.door, "style": "wild" if wild else "town", "kind": "boss" if str(site.get("selected", "")).begins_with("boss") else ("safe" if site.has("region") else "resource"), "entries": entries})
	return result

static func draw(c: CanvasItem, sign: Dictionary, time: float) -> void:
	var p: Vector2 = sign.pos
	var danger: bool = sign.get("kind", "safe") == "boss"
	c.draw_rect(Rect2(p + Vector2(-2, -29), Vector2(4, 30)), Color("67422d"))
	for i in range(2):
		var y = -27 + i * 10
		var board = PackedVector2Array([p + Vector2(-21, y), p + Vector2(15, y), p + Vector2(22, y + 4), p + Vector2(15, y + 8), p + Vector2(-21, y + 8)])
		c.draw_colored_polygon(board, Color("ad7b4c") if i == 0 else Color("89603b"))
		c.draw_line(p + Vector2(-17, y + 2), p + Vector2(12, y + 2), Color("d8af71"), 1)
	if danger:
		c.draw_rect(Rect2(p + Vector2(-5, -15), Vector2(10, 3)), Color("b44336"))
		c.draw_circle(p - Vector2(0, 34), 5, Color("eee0bb"))
		for x in [-2, 2]: c.draw_rect(Rect2(p + Vector2(x, -35), Vector2(2, 2)), Color("4b3526"))
	elif sign.get("kind", "safe") == "resource":
		c.draw_line(p + Vector2(-9, -8), p + Vector2(-6, 1), Color("b5b8a2"), 2)
		c.draw_line(p + Vector2(-13, -8), p + Vector2(-3, -10), Color("b5b8a2"), 3)
	else:
		c.draw_circle(p + Vector2(17, -25 + sin(time) * 0.5), 3, Color("6aa562"))

static func shop(c: CanvasItem, site: Dictionary, time: float) -> void:
	var p: Vector2 = site.door - Vector2(0, 46)
	var font = ThemeDB.fallback_font
	var text: String = site.title.get_slice(" · ", 0)
	var width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 10
	c.draw_style_box(UITheme.box(UITheme.WOOD_DARK, 2, 0), Rect2(p - Vector2(width / 2, 9), Vector2(width, 15)))
	c.draw_string(font, p - Vector2(width / 2 - 5, -2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("eac98e"))
	var flag = p + Vector2(width / 2 + 6 + sin(time * 2.2) * 2, -7)
	c.draw_line(flag, flag + Vector2(0, 27), Color("5e412d"), 2)
	c.draw_rect(Rect2(flag, Vector2(13, 20)), Color("e3c797"))
	var colors = {1: "68ae83", 2: "769b8d", 4: "e3b64e", 7: "db9865", 8: "6e9a72", 11: "a3a9a4", 14: "b7463b"}
	c.draw_circle(flag + Vector2(6, 8), 4, Color(colors.get(site.page, "a87c47")))
	c.draw_rect(Rect2(flag + Vector2(3, 15), Vector2(7, 2)), Color("977144"))
