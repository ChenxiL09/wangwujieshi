class_name CreatureArt
extends RefCounted

static var textures: Dictionary = {}
const SHIPS = [
	[Rect2(76, 23, 159, 341), Rect2(398, 14, 203, 355), Rect2(761, 2, 232, 373)],
	[Rect2(13, 440, 267, 252), Rect2(325, 408, 324, 284), Rect2(678, 406, 402, 287)],
	[Rect2(91, 741, 163, 319), Rect2(396, 732, 193, 330), Rect2(753, 723, 238, 347)],
	[Rect2(29, 1134, 263, 258), Rect2(324, 1111, 318, 285), Rect2(680, 1103, 396, 293)]
]

static func boat(c: CanvasItem, point: Vector2, level: int, facing: Vector2, time: float, scale: float = 1.0) -> void:
	if not textures.has("ships"): textures["ships"] = load("res://assets/world/ships.png")
	var row = (1 if facing.x < 0 else 3) if absf(facing.x) > absf(facing.y) else (2 if facing.y < 0 else 0)
	var source: Rect2 = SHIPS[row][clampi(level - 1, 0, 2)]
	var span = (source.size * (71.0 / 330) * scale).round()
	var at = (point + Vector2(-span.x / 2, -span.y * 0.8 + roundi(sin(time * 2.3) * 2))).round()
	c.draw_texture_rect_region(textures.ships, Rect2(at, span), source)

static func draw(c: CanvasItem, at: Vector2, item: Dictionary, time: float = 0, zoom: float = 1, right: bool = false, stretch: Vector2 = Vector2.ONE, silhouette: bool = false) -> void:
	if item.get("weapon",false):
		weapon(c,at,item.get("species","katana"),zoom,item.get("lantern_dye",false))
		return
	if item.get("shape") == "boat":
		boat(c, at - Vector2(0, 7 * zoom), item.get("level", 1), Vector2.RIGHT, time, zoom * 0.82)
		return
	var species = str(item.get("species", item.get("id", "")))
	var crop = LifeCatalog.art(species)
	var shadow_at = at.round()
	c.draw_set_transform(shadow_at, 0, Vector2(zoom, zoom * 0.26))
	if not silhouette and not item.get("unknown", false): c.draw_circle(Vector2.ZERO, 14, Color(0.1, 0.15, 0.1, 0.18))
	var bob = roundi(sin(time * 4.0) * (1.5 if item.get("shape", "") == "fish" else 0.7))
	c.draw_set_transform(shadow_at + Vector2(0, bob), 0, Vector2(-zoom if right else zoom, zoom) * stretch)
	if crop.has("atlas"):
		_draw_icon(c, crop, item, time)
	else:
		var shape = str(item.get("shape", "treasure"))
		var color = Color(item.get("color", "b7b792"))
		if shape == "wheat":
			var gold = Color("7d8669") if item.get("unknown", false) else Color("edbd59")
			for i in [-1, 0, 1]:
				var p = Vector2(i * 8, -32 + abs(i) * 5)
				c.draw_line(Vector2.ZERO, p, gold.darkened(0.28), 2.4)
				for grain in range(4):
					c.draw_circle(p + Vector2((1 if grain % 2 == 0 else -1) * 2.4, grain * 3.1), 2.7, gold)
		elif shape in ["tool", "trap", "food", "house"]:
			_object(c, shape, species, color, time)
		else:
			_misc(c, shape, color)
	c.draw_set_transform(Vector2.ZERO)

static func _draw_icon(c: CanvasItem, info: Dictionary, item: Dictionary, time: float) -> void:
	var key: String = info.atlas
	if not textures.has(key): textures[key] = load("res://assets/world/" + key + ".png")
	var atlas: Texture2D = textures[key]
	var box: Array = info.art_box
	var source = Rect2(box[0], box[1], box[2], box[3])
	var fit = minf(56.0 / source.size.x, 43.0 / source.size.y)
	var span = (source.size * fit).round()
	var rect = Rect2(Vector2(-span.x / 2, -span.y), span)
	var variant: String = item.get("variant", "原色")
	var shade = Color.WHITE
	if item.get("unknown", false): shade = Color("414c526f") if not item.get("hidden", false) else Color("14373e")
	elif variant == "樱粉": shade = Color("ffd1ed")
	elif variant == "白化": shade = Color("f4f7e8")
	elif variant == "星辉": shade = Color("d6e0ff")
	atlas.draw_rect_region(c.get_canvas_item(), rect, source, shade)
	if not item.get("unknown", false) and info.get("shape") == "fish" and (int(info.rarity) == 4 or variant == "星辉"):
		_prism(c, atlas, rect, source, time)

static func _prism(c: CanvasItem, atlas: Texture2D, rect: Rect2, source: Rect2, time: float) -> void:
	# The strips use the fish texture's alpha, so the moving color stays on its fins and scales.
	var phase = fposmod(time * 0.48, 1.4) - 0.4
	for i in range(6):
		var start = clampf(phase + i * 0.064, 0.0, 1.0)
		var end = clampf(phase + (i + 1) * 0.064, 0.0, 1.0)
		if end <= start: continue
		var width = end - start
		var dst = Rect2(rect.position + Vector2(rect.size.x * start, 0), Vector2(rect.size.x * width, rect.size.y))
		var src = Rect2(source.position + Vector2(source.size.x * start, 0), Vector2(source.size.x * width, source.size.y))
		var tone = Color.from_hsv(fposmod(0.49 + i * 0.13 + time * 0.15, 1.0), 0.74, 1.0, 0.58)
		atlas.draw_rect_region(c.get_canvas_item(), dst, src, tone, false, false)
	for i in range(5):
		var p = rect.get_center() + Vector2(cos(time * 1.2 + i * 1.6) * rect.size.x * 0.44, sin(time * 1.2 + i * 1.6) * rect.size.y * 0.46)
		var color = Color.from_hsv(fposmod(time * 0.24 + i * 0.20, 1.0), 0.65, 1.0, 0.9)
		var radius = 2.0 + 1.3 * sin(time * 4.0 + i * 2.0)
		c.draw_line(p - Vector2(radius, 0), p + Vector2(radius, 0), color, 1.3, true)
		c.draw_line(p - Vector2(0, radius), p + Vector2(0, radius), color, 1.3, true)
		c.draw_circle(p, 0.7, Color.WHITE)

static func _misc(c: CanvasItem, shape: String, color: Color) -> void:
	if shape == "fruit":
		c.draw_circle(Vector2(-7, -14), 9, color.darkened(0.32))
		c.draw_circle(Vector2(5, -9), 8, color.darkened(0.32))
		c.draw_circle(Vector2(-7, -15), 7, color)
		c.draw_circle(Vector2(5, -10), 6, color.lightened(0.12))
		c.draw_colored_polygon(PackedVector2Array([Vector2(0,-18), Vector2(2,-30), Vector2(14,-27), Vector2(7,-21)]), Color("719466"))
	else:
		c.draw_rect(Rect2(-14, -26, 28, 26), color.darkened(0.4))
		c.draw_rect(Rect2(-12, -25, 24, 22), color)
		c.draw_rect(Rect2(-12, -14, 24, 3), Color("ebd78c"))
		c.draw_rect(Rect2(-3, -16, 6, 7), Color("b0783e"))

static func _object(c: CanvasItem, shape: String, species: String, color: Color, time: float) -> void:
	match shape:
		"tool":
			if species == "weapon":
				c.draw_arc(Vector2(-8, -16), 17, -PI / 2, PI / 2, 14, Color("9c774f"), 3)
				c.draw_line(Vector2(-8, -33), Vector2(-8, 1), Color("d2bd87"), 1)
				c.draw_line(Vector2(-17, -16), Vector2(20, -16), Color("937c5a"), 2)
				c.draw_colored_polygon(PackedVector2Array([Vector2(20, -20), Vector2(25, -16), Vector2(20, -12)]), color)
			else:
				c.draw_line(Vector2(-12, 2), Vector2(7, -30), Color("98764e"), 4)
				c.draw_line(Vector2(-11, 1), Vector2(8, -30), Color("c6a070"), 1)
				if species == "axe":
					c.draw_rect(Rect2(-5, -31, 18, 7), color.darkened(0.3))
					c.draw_rect(Rect2(-7, -32, 10, 15), color)
					c.draw_rect(Rect2(-8, -32, 2, 15), color.lightened(0.25))
				elif species == "pickaxe":
					c.draw_colored_polygon(PackedVector2Array([Vector2(-11, -34), Vector2(13, -30), Vector2(21, -17), Vector2(10, -25), Vector2(-11, -30)]), color)
				elif species == "rod":
					c.draw_line(Vector2(8, -30), Vector2(21, -3), Color("d3d4b6"), 1)
					c.draw_rect(Rect2(20, -6, 3, 5), Color("b8705e"))
				else:
					c.draw_arc(Vector2(7, -29), 13, 0, TAU, 16, color, 2)
					for i in range(4): c.draw_line(Vector2(-3 + i * 6, -37), Vector2(-3 + i * 6, -21), color.darkened(0.1), 1)
					for i in range(3): c.draw_line(Vector2(-4, -35 + i * 6), Vector2(18, -35 + i * 6), color.darkened(0.1), 1)
		"trap":
			var trim = Color("a1875d") if species == "trap1" else (Color("819db1") if species == "trap2" else Color("b29ac4"))
			c.draw_rect(Rect2(-14, -26, 28, 25), trim.darkened(0.2))
			c.draw_rect(Rect2(-12, -24, 24, 20), Color("d4c6a4"))
			for i in range(4): c.draw_rect(Rect2(-10 + i * 7, -25, 2, 24), trim)
			c.draw_rect(Rect2(-6, -32, 12, 7), trim, false, 2)
			c.draw_rect(Rect2(-15, -4, 30, 4), trim)
		"food":
			c.draw_rect(Rect2(-17, -10, 34, 7), Color("9ca29b"))
			c.draw_rect(Rect2(-15, -12, 30, 8), Color("e7dfc0"))
			c.draw_rect(Rect2(-11, -16, 22, 6), color)
			for i in range(5): c.draw_rect(Rect2(-10 + i * 4, -19 + i % 2 * 3, 5, 5), Color("8b9f5f") if i % 2 else Color("e6c187"))
			for i in range(2): c.draw_line(Vector2(-5 + i * 9, -23), Vector2(-7 + i * 9 + sin(time * 2) * 2, -31), Color(0.9, 0.87, 0.73, 0.7), 1)
		"house":
			c.draw_rect(Rect2(-17, -22, 34, 24), Color("b79b73"))
			c.draw_rect(Rect2(-15, -21, 30, 22), Color("dec9a0"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(-22, -22), Vector2(0, -39), Vector2(22, -22)]), color.darkened(0.2))
			c.draw_colored_polygon(PackedVector2Array([Vector2(-18, -24), Vector2(0, -37), Vector2(18, -24)]), color)
			c.draw_rect(Rect2(-3, -12, 8, 14), Color("886448"))
			for x in [-12, 8]: c.draw_rect(Rect2(x, -17, 6, 8), Color("789c9c"))

static func weapon(c: CanvasItem, at: Vector2, id: String, zoom: float = 1, lantern_dye: bool = false) -> void:
	var silver = Color("f8c478") if lantern_dye else Color("ccd9cf")
	var lacquer = Color("bd5748") if lantern_dye else Color("9a7046")
	if id == "hammer":
		c.draw_line(at,at+Vector2(8,-32)*zoom,lacquer,4*zoom)
		c.draw_rect(Rect2(at+Vector2(-5,-35)*zoom,Vector2(26,13)*zoom),silver if lantern_dye else Color("8c9993"))
	elif id == "bow":
		c.draw_arc(at-Vector2(5,18)*zoom,18*zoom,-PI/2,PI/2,16,lacquer if lantern_dye else Color("bc9561"),3*zoom)
		c.draw_line(at+Vector2(-5,-36)*zoom,at+Vector2(-5,0)*zoom,silver,zoom)
	elif id == "gun":
		c.draw_rect(Rect2(at+Vector2(-7,-20)*zoom,Vector2(30,10)*zoom),silver if lantern_dye else Color("a98d59"))
		c.draw_rect(Rect2(at+Vector2(-6,-12)*zoom,Vector2(8,13)*zoom),Color("765136"))
	else:
		for i in range(2 if id == "daggers" else 1):
			var p = at+Vector2(i*11,-i*6)*zoom
			c.draw_line(p,p+Vector2(14,-34 if id=="katana" else -23)*zoom,silver,3*zoom)
			c.draw_line(p+Vector2(-2,-5)*zoom,p+Vector2(7,-2)*zoom,Color("c29851"),3*zoom)
			c.draw_line(p,p+Vector2(-3,6)*zoom,lacquer if lantern_dye else Color("5e744d"),3*zoom)
