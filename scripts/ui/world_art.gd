class_name WorldArt
extends RefCounted

static var landscapes: Dictionary = {}

static func draw(c: CanvasItem, region: String, time: float, state: Dictionary) -> void:
	if region in HabitatPlan.REGIONS:
		_wild_ground(c, region, time, state.life)
		return
	if DistrictPlan.NAMES.has(region):
		_landscape(c, region, DistrictPlan.SIZE, Color("526b62"))
		_public_works(c, region, state.civic.projects)
		if region == "ranch": _fields(c, state.farm, time)
		return
	match region:
		"sea": _sea(c, time, state.life.route)
		"home": _home(c, time, state.life)

static func _landscape(c: CanvasItem, name: String, size: Vector2, edge: Color) -> void:
	if not landscapes.has(name): landscapes[name] = load("res://assets/world/" + name + ".png")
	c.draw_rect(Rect2(Vector2(-200, -200), size + Vector2(400, 400)), edge)
	c.draw_texture_rect(landscapes[name], Rect2(Vector2.ZERO, size), false)

static func _fields(c: CanvasItem, farm: Dictionary, time: float) -> void:
	for i in range(farm.plots.size()):
		var plot: Dictionary = farm.plots[i]
		var bed = DistrictPlan.plot(i)
		var unlocked = i < farm.unlocked
		if plot.soil.is_empty():
			var border = Color("e1c58b84") if unlocked else Color("5e704861")
			c.draw_rect(bed, border, false, 1.5)
			for n in range(4):
				var grass = bed.position + Vector2(6 + n * 16, 19 + posmod(i * 3 + n * 9, 28))
				c.draw_line(grass, grass + Vector2(-2, -5), Color("7a8441"), 2)
			continue
		var color = Color(FarmSystem.SOILS[plot.soil].color)
		c.draw_rect(Rect2(bed.position + Vector2(0, 3), bed.size), color.darkened(0.3))
		c.draw_rect(bed, color)
		for n in range(3):
			var start = bed.position + Vector2(4, 9 + n * 16)
			c.draw_line(start, start + Vector2(bed.size.x - 8, 0), color.darkened(0.21), 2)
			c.draw_line(start + Vector2(0, 2), start + Vector2(bed.size.x - 8, 2), color.lightened(0.15), 1)
			if plot.crop.is_empty(): continue
			for column in range(3):
				var point = start + Vector2(10 + column * 21, 4)
				var growth = clampf(plot.progress / maxf(1, plot.days_needed), 0, 1)
				if plot.crop == "wheat":
					var height = 4 + growth * 12
					c.draw_line(point, point + Vector2(-1, -height), Color("849450"), 2)
					c.draw_circle(point + Vector2(-1, -height), 2.2, Color("f1cb67") if plot.mature else Color("a9bd62"))
				else:
					CreatureArt.draw(c, point, {"species": plot.crop}, time + column, 0.18 + growth * 0.21)
		if plot.mature: c.draw_circle(bed.position + Vector2(bed.size.x - 5, 3), 3, Color("ffe18a"))

static func _public_works(c: CanvasItem, region: String, built: Array) -> void:
	if region == "ranch" and "irrigation" in built:
		var edges = PackedVector2Array([Vector2(31, 184), Vector2(31, 356), Vector2(318, 356), Vector2(318, 184)])
		for i in range(edges.size()): edges[i] *= DistrictPlan.SCALE
		c.draw_polyline(edges, Color("555c46"), 8, true)
		c.draw_polyline(edges, Color("72c4be"), 4, true)
	if region == "harbor" and "beacon" in built:
		for p in [Vector2(349, 401), Vector2(417, 401), Vector2(346, 482), Vector2(424, 482)]:
			var point: Vector2 = p * DistrictPlan.SCALE
			c.draw_line(point, point - Vector2(0, 18), Color("6a5241"), 4)
			c.draw_circle(point - Vector2(0, 18), 8, Color("ffdc8c6f"))
			c.draw_circle(point - Vector2(0, 18), 4, Color("ffe3a1"))
	if region == "civic":
		for work in [["market", Vector2(606, 200), Vector2(704, 198)], ["neighbors", Vector2(419, 314), Vector2(452, 312)]]:
			if work[0] not in built: continue
			var left: Vector2 = work[1] * DistrictPlan.SCALE
			var right: Vector2 = work[2] * DistrictPlan.SCALE
			for post in [left, right]: c.draw_line(post, post - Vector2(0, 41), Color("674d35"), 3)
			for i in range(7):
				var p = left.lerp(right, i / 7.0) - Vector2(0, 40 - sin(i * PI / 7) * 6)
				c.draw_colored_polygon(PackedVector2Array([p, p + Vector2(7, 2), p + Vector2(4, 8)]), Color("eaa169") if i % 2 else Color("6caa96"))

static func _sea(c: CanvasItem, time: float, route: String) -> void:
	_landscape(c, "sea-" + ("abyss" if route=="star" else route), SeaPlan.SIZE, Color("28546a"))
	for i in range(120):
		var point = Vector2(34 + (i * 79) % 1084, 35 + (i * 57) % 692) + Vector2(sin(time + i) * 5, 0)
		if not SeaPlan.walkable(route, point): continue
		c.draw_line(point, point + Vector2(5 + i % 12, 0), Color(0.84, 0.99, 0.93, 0.17 + sin(time * 1.5 + i) * 0.1))
	for zone in SeaPlan.DANGERS["abyss" if route=="star" else route]:
		var box = Rect2(zone.position * SeaPlan.SCALE, zone.size * SeaPlan.SCALE)
		c.draw_rect(box, Color("dc8b5a25"))
		for i in range(6):
			var p = box.position + Vector2(box.size.x * (i % 3 + 1) / 4, box.size.y * (i / 3.0 + 0.65) / 2.6)
			c.draw_arc(p, 5 + sin(time * 2 + i) * 1.5, 0, PI, 12, Color("f1bb92"), 1.8, true)

static func _home(c: CanvasItem, time: float, data: Dictionary) -> void:
	c.draw_rect(Rect2(-200, -200, 1168, 912), Color("455a50"))
	var house = LifeCatalog.find("houses", data.house)
	var room = home_room(data)
	var manor = house.get("area", 18) >= 100
	c.draw_rect(room.grow(6), Color("5a4537"))
	c.draw_rect(room, Color("a99b80") if manor else Color("b58e62"))
	for row in range(22):
		var y = room.position.y + row * 18
		if y > room.end.y: break
		c.draw_line(Vector2(room.position.x, y), Vector2(room.end.x, y), Color("9a774f"), 1)
		for col in range(8):
			var x = room.position.x + col * 86 + row % 2 * 40
			if x < room.end.x: c.draw_line(Vector2(x, y), Vector2(x, minf(room.end.y, y + 18)), Color("a47e51"), 1)
	for row in range(17):
		for col in range(19):
			var p = room.position + Vector2(col * 36 + row % 2 * 14, row * 18 + 6)
			if room.has_point(p + Vector2(20, 0)):
				c.draw_line(p, p + Vector2(18 + (col * 13 + row) % 10, 0), Color("d3b07c55"), 1)
	c.draw_rect(Rect2(room.position + Vector2(0, 45), Vector2(room.size.x, 9)), Color("67462e"))
	c.draw_rect(Rect2(room.position + Vector2(0, 45), Vector2(room.size.x, 2)), Color("dab887"))
	c.draw_rect(Rect2(room.position, Vector2(room.size.x, 50)), Color("ccd8cb") if manor else Color("e3cfa0"))
	if manor:
		var aquarium_room = Rect2(room.position + Vector2(91, 56), Vector2(328, 187))
		c.draw_rect(aquarium_room, Color("91a49b"))
		c.draw_rect(aquarium_room.grow(2), Color("c4d2bd"), false, 3)
		for i in range(8): c.draw_line(aquarium_room.position + Vector2(i * 42, 0), aquarium_room.position + Vector2(i * 42, 187), Color("a8b9ac"), 1)
	var bed = room.position + Vector2(20, 65)
	c.draw_rect(Rect2(bed, Vector2(57, 78)), Color("715540"))
	c.draw_rect(Rect2(bed + Vector2(4, 4), Vector2(49, 65)), Color("8aa6a1"))
	c.draw_rect(Rect2(bed + Vector2(8, 6), Vector2(40, 15)), Color("e6ddbc"))
	c.draw_rect(Rect2(room.position + Vector2(120, 10), Vector2(47, 34)), Color("658e93"))
	c.draw_rect(Rect2(room.position + Vector2(142, 10), Vector2(3, 34)), Color("b49165"))
	c.draw_rect(Rect2(room.position + Vector2(120, 25), Vector2(47, 3)), Color("b49165"))
	c.draw_rect(Rect2(room.position + Vector2(118, 44), Vector2(51, 4)), Color("8d674b"))
	c.draw_colored_polygon(PackedVector2Array([room.position + Vector2(120, 51), room.position + Vector2(166, 51), room.position + Vector2(230, 150), room.position + Vector2(157, 150)]), Color(1.0, 0.9, 0.61, 0.09))
	# Every rental has a furnished living corner; larger homes get more room to display collections.
	var table = room.position + Vector2(room.size.x - 95, room.size.y - 135)
	c.draw_rect(Rect2(table - Vector2(25, 15), Vector2(106, 100)), Color("957b5d"))
	c.draw_rect(Rect2(table - Vector2(20, 10), Vector2(96, 90)), Color("ae9c78"))
	c.draw_rect(Rect2(table - Vector2(16, 6), Vector2(88, 82)), Color("baa383"), false, 2)
	c.draw_rect(Rect2(table + Vector2(3, 30), Vector2(5, 15)), Color("684e3d"))
	c.draw_rect(Rect2(table + Vector2(42, 30), Vector2(5, 15)), Color("684e3d"))
	c.draw_rect(Rect2(table, Vector2(51, 37)), Color("795940"))
	c.draw_rect(Rect2(table + Vector2(2, 2), Vector2(47, 28)), Color("c4a175"))
	c.draw_rect(Rect2(table + Vector2(20, 10), Vector2(9, 7)), Color("e1d7b4"))
	c.draw_rect(Rect2(table + Vector2(22, 11), Vector2(5, 3)), Color("857650"))
	var shelf = room.position + Vector2(room.size.x - 74, 13)
	c.draw_rect(Rect2(shelf, Vector2(57, 59)), Color("715642"))
	for i in range(10):
		c.draw_rect(Rect2(shelf + Vector2(5 + i % 5 * 10, 6 + int(i / 5) * 25), Vector2(7, 19)), Color(["a9775e", "91a3a0", "b5a16d", "c8b991", "78947d"][i % 5]))
	_planter(c, room.position + Vector2(23, room.size.y - 20))
	_planter(c, room.position + Vector2(room.size.x - 20, room.size.y - 20))
	c.draw_rect(Rect2(367, room.end.y - 12, 34, 10), Color("725640"))
	c.draw_rect(Rect2(373, room.end.y - 11, 22, 3), Color("d2bb87"))
	if house.get("area", 18) >= 48:
		c.draw_rect(Rect2(room.position + Vector2(20, 163), Vector2(55, 40)), Color("a8826c"))
		c.draw_rect(Rect2(room.position + Vector2(24, 167), Vector2(47, 32)), Color("d1baa0"))
		c.draw_rect(Rect2(room.position + Vector2(30, 172), Vector2(35, 22)), Color("b9aa8a"))
	var shop: Dictionary=data.get("showcase",{})
	for i in range(ShowcaseSystem.CAPACITY[int(shop.get("level",1))]):
		var at=room.position+Vector2(90+i%5*44,room.size.y-48-int(i/5)*44)
		c.draw_rect(Rect2(at,Vector2(35,26)),Color("795037"))
		c.draw_rect(Rect2(at+Vector2(2,2),Vector2(31,18)),Color("c4b789"))
		c.draw_rect(Rect2(at+Vector2(3,3),Vector2(29,15)),Color("b9d1bb80"))
		if i<shop.get("slots",[]).size(): CreatureArt.draw(c,at+Vector2(17,17),shop.slots[i].item,time,.35)
	for i in range(data.tanks.size()):
		var at = room.position + Vector2(100 + i % 4 * 78, 65 + int(i / 4) * 60)
		c.draw_rect(Rect2(at, Vector2(67, 43)), Color("6e6150"))
		c.draw_rect(Rect2(at + Vector2(3, 3), Vector2(61, 32)), Color("72aaa7") if data.tanks[i].water == "fresh" else Color("6b92ac"))
		c.draw_rect(Rect2(at + Vector2(4, 32), Vector2(59, 3)), Color("b6ad7e"))
		for plant in range(3):
			var x = 8 + plant * 19
			c.draw_rect(Rect2(at + Vector2(x, 22 - plant % 2 * 7), Vector2(2, 12 + plant % 2 * 7)), Color("4d876f"))
			c.draw_rect(Rect2(at + Vector2(x - 2, 25), Vector2(6, 2)), Color("8bb48a"))
		for b in range(4):
			var bubble = at + Vector2(10 + b * 14, 31 - fposmod(time * 7 + b * 5, 26))
			c.draw_circle(bubble, 1.2, Color("cfefdf9b"), false, 1)
		c.draw_rect(Rect2(at + Vector2(5, 5), Vector2(54, 1)), Color("b8d6c5"))
		c.draw_rect(Rect2(at + Vector2(5, 6), Vector2(2, 18)), Color(0.8, 0.93, 0.83, 0.4))
		for f in range(data.tanks[i].fish.size()):
			CreatureArt.draw(c, at + Vector2(18 + f * 16 + sin(time + f) * 5, 25), data.tanks[i].fish[f], time, 0.35)
	for i in range(data.decor.size()):
		var at = room.position + Vector2(40 + i % 6 * 70, room.size.y - 65 - int(i / 6) * 35)
		if data.decor[i].id == "rug": c.draw_rect(Rect2(at, Vector2(53, 26)), Color("c6a6a0"))
		else: CreatureArt.draw(c, at, data.decor[i], time, 0.7)
	for i in range(data.pets.size()):
		var at = room.get_center() + Vector2(sin(time * 0.3 + i * 2) * 70, 40 + cos(time * 0.2 + i) * 30)
		CreatureArt.draw(c, at, data.pets[i], time + i, 0.65)

static func home_room(data: Dictionary) -> Rect2:
	var area = LifeCatalog.find("houses", data.house).get("area", 18)
	return Rect2(208, 120, 352, 305) if area < 30 else (Rect2(117, 84, 534, 350) if area < 100 else Rect2(50, 61, 668, 389))

static func _planter(c: CanvasItem, p: Vector2) -> void:
	c.draw_rect(Rect2(p + Vector2(-8, -10), Vector2(17, 11)), Color("956d51"))
	c.draw_rect(Rect2(p + Vector2(-9, -11), Vector2(19, 3)), Color("bd9970"))
	for i in range(4):
		var x = -7 + i * 4
		c.draw_rect(Rect2(p + Vector2(x, -19 - i % 2 * 3), Vector2(3, 11)), Color("668b55"))
		c.draw_rect(Rect2(p + Vector2(x - 1, -21 - i % 2 * 3), Vector2(5, 4)), Color("e0a0a2") if i % 2 else Color("e7c37d"))

static func sea_markers(c: CanvasItem, sites: Array, time: float, escort: bool) -> void:
	var colors = {"survey": "f6d78a", "cargo": "aedfc5", "anchor": "a4dde4", "fish": "afe8da", "treasure": "e6c69f", "rescue": "ff9a79"}
	for site in sites:
		var point: Vector2 = site.door
		var kind: String = site.get("selected", "")
		var color = Color(colors.get(kind, "f1d895"))
		c.draw_arc(point, 11 + fmod(time * 4, 6), 0, TAU, 26, Color(color, 0.46), 1.4, true)
		if kind == "fish":
			c.draw_arc(point + Vector2(5, -1), 6, 0, TAU, 14, color, 1.5, true)
			continue
		if kind == "rescue" and escort: continue
		if kind == "rescue": CreatureArt.boat(c, point, 1, Vector2.LEFT, time, 0.62)
		c.draw_line(point, point - Vector2(0, 32), Color("3b5f5c"), 2.5)
		var tip = point - Vector2(0, 32)
		c.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(15, 5), tip + Vector2(0, 10)]), color)

static var ground_tiles: Dictionary = {}
static var ground_masks: Dictionary = {}

static func _wild_ground(c: CanvasItem, region: String, time: float, data: Dictionary) -> void:
	var colors = {"wild":"405b3b", "meadow":"728853", "snow":"b8ced2", "gobi":"a16a4c", "desert":"c7a66a", "wetland":"50766b"}
	var base = Color(colors[region])
	if not ground_tiles.has(region):
		var image = Image.create(256, 256, false, Image.FORMAT_RGBA8)
		image.fill(base)
		for y in range(0, 256, 4):
			for x in range(0, 256, 4):
				var n = posmod(x * 7919 + y * 104729 + x * y * 31, 13)
				image.fill_rect(Rect2i(x, y, 2 + n % 2, 1 + n % 3), base.lightened(n * .012) if n % 2 else base.darkened(n * .01))
		ground_tiles[region] = ImageTexture.create_from_image(image)
	c.draw_texture_rect(ground_tiles[region], Rect2(Vector2.ZERO, HabitatPlan.SIZE), true)
	var image_id: String = HabitatPlan.IMAGES[region]
	if not landscapes.has(image_id): landscapes[image_id] = load("res://assets/world/" + image_id + ".png")
	var texture: Texture2D = landscapes[image_id]
	# Preserve original source pixels inside the outpost; border foliage joins the procedural terrain.
	var at = Vector2(512, 670)
	c.draw_texture_rect(texture, Rect2(at, texture.get_size()), false, Color(1, 1, 1, .40))
	if not ground_masks.has(region):
		var mask=Image.create(2560,1760,false,Image.FORMAT_RGBA8)
		mask.fill(Color.TRANSPARENT)
		var cliff=base.darkened(.48)
		for y in range(0,1760,16):
			for x in range(0,2560,16):
				if HabitatPlan.ground(Vector2(x+8,y+8)):continue
				mask.fill_rect(Rect2i(x,y,16,16),cliff)
				if (x+y)%48==0:mask.fill_rect(Rect2i(x+2,y+5,10,2),cliff.lightened(.07))
		ground_masks[region]=ImageTexture.create_from_image(mask)
	c.draw_texture(ground_masks[region],Vector2.ZERO)
	var road = PackedVector2Array(HabitatPlan.ROADS)
	c.draw_polyline(road, base.darkened(.25), 54, false)
	c.draw_polyline(road, base.lightened(.24), 40, false)
	for i in range(1, road.size()):
		var length = road[i - 1].distance_to(road[i])
		for n in range(0, int(length), 20):
			var p = road[i - 1].lerp(road[i], n / maxf(1, length))
			c.draw_rect(Rect2(p.round() - Vector2(7, 3), Vector2(14, 6)), base.lightened(.36), false, 1)
	for i in range(7):
		var p = Vector2(784 if i % 2 == 0 else 1776, 590 + i * 150)
		c.draw_rect(Rect2(p - Vector2(4, 15), Vector2(8, 15)), Color("777b6b"))
		c.draw_rect(Rect2(p - Vector2(7, 19), Vector2(14, 5)), Color("b3a177"))
		if data.minute > 1050 or data.get("rain", false): c.draw_circle(p - Vector2(0, 14), 18, Color("ffd98b24"))
	var open: bool = data.shortcuts.get(region, false)
	var bridge = Rect2(1220, 900, 120, 400)
	c.draw_rect(bridge, Color("354d50") if not open else Color("98704c"))
	if open:
		for y in range(910, 1300, 16): c.draw_line(Vector2(1220,y), Vector2(1340,y), Color("4f382a"), 2)
	c.draw_circle(HabitatPlan.BOSS_CENTER, 360, base.darkened(.15))
	c.draw_arc(HabitatPlan.BOSS_CENTER, 352, 0, TAU, 96, Color("b9a46e"), 4)
	for i in range(180):
		var p=HabitatPlan.BOSS_CENTER+Vector2(posmod(i*173,650)-325,posmod(i*283,650)-325)
		if p.distance_to(HabitatPlan.BOSS_CENTER)<335:c.draw_rect(Rect2(p,Vector2(3+i%4,2)),base.lightened(.08))
	for i in range(8):
		var p=HabitatPlan.BOSS_CENTER+Vector2.from_angle(i*TAU/8)*280
		c.draw_arc(p,12,0,TAU,12,Color("c1ab6a66"),2)
	for x in [-48, 48]:
		var p = HabitatPlan.BOSS_GATE + Vector2(x, 0)
		c.draw_rect(Rect2(p - Vector2(8, 62), Vector2(16, 62)), Color("64665c"))
		c.draw_circle(p - Vector2(0, 66), 10, Color("dc9154"))

static func obstacle(c: CanvasItem, prop: Dictionary, region: String, time: float) -> void:
	var p: Vector2 = prop.pos
	var r: float = prop.radius
	c.draw_set_transform(p, 0, Vector2(1, .3))
	c.draw_circle(Vector2.ZERO, r + 4, Color("1f2f304d"))
	c.draw_set_transform(Vector2.ZERO)
	if prop.kind == "rock":
		var color = Color("ac7352") if region == "gobi" else Color("92988a")
		c.draw_colored_polygon(PackedVector2Array([p+Vector2(-r,0),p+Vector2(-r+3,-r*2),p+Vector2(3,-r*2.7),p+Vector2(r,-r),p+Vector2(r,0)]), color.darkened(.25))
		c.draw_line(p+Vector2(-r+6,-r*2),p+Vector2(3,-r*2.4),color.lightened(.2),3)
	else:
		c.draw_rect(Rect2(p-Vector2(4,56),Vector2(8,56)),Color("75513b"))
		var green = Color("668377") if region == "snow" else Color("466f46")
		for i in range(3):
			var tip = p + Vector2(sin(time+i)*.5,-78+i*16)
			c.draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-25-i*5,28),tip+Vector2(25+i*5,28)]),green.lightened(i*.035))

static func campfire(c: CanvasItem, at: Vector2, lit: bool, time: float) -> void:
	c.draw_line(at + Vector2(-10,2),at + Vector2(9,-4),Color("73503b"),5)
	c.draw_line(at + Vector2(-9,-4),at + Vector2(10,2),Color("a1744c"),4)
	if not lit: return
	c.draw_circle(at - Vector2(0,8),28,Color("ffbf5024"))
	for i in range(3):
		var p = at + Vector2((i-1)*4, -10-abs(sin(time*5+i))*7)
		c.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-10),p+Vector2(-5,8),p+Vector2(5,8)]),Color("f4bf5c") if i == 1 else Color("db793f"))

static func revival_works(c: CanvasItem, region: String, state: Dictionary, time: float) -> void:
	var bundles: Dictionary=state.life.revival_bundles
	if bundles.get("forest",{}).get("complete",false) and region in ["market","ranch","wild"]:
		var p: Vector2={"market":Vector2(193,397),"ranch":DistrictPlan.spawn("ranch"),"wild":HabitatPlan.CAMPFIRES[0]+Vector2(65,30)}[region]
		for x in [-10,10]: c.draw_circle(p+Vector2(x,2),5,Color("443b2b"))
		c.draw_rect(Rect2(p-Vector2(16,15),Vector2(32,16)),Color("9a7448"))
	if bundles.get("farm",{}).get("complete",false) and region=="ranch":
		c.draw_line(Vector2(40,220),Vector2(40,470),Color("73bfc0"),8)
		for row in range(3): c.draw_line(Vector2(40,250+row*70),Vector2(390,250+row*70),Color("79a9a1"),3)
		var p=Vector2(57,230)
		c.draw_arc(p,21,0,TAU,24,Color("a48a5e"),4)
		for i in range(8): c.draw_line(p,p+Vector2.from_angle(time*.5+i*TAU/8)*21,Color("9b7b4e"),2)
	if bundles.get("forge",{}).get("complete",false) and region=="market":
		var p=Vector2(615,400)
		c.draw_rect(Rect2(p-Vector2(15,42),Vector2(30,42)),Color("77746b"))
		c.draw_rect(Rect2(p-Vector2(9,19),Vector2(18,16)),Color("ec9b4c"))
		c.draw_circle(p-Vector2(0,13),21,Color("ffa86028"))
	if bundles.get("lantern",{}).get("complete",false) and region=="market":
		for i in range(12):
			var p=Vector2(75+i*43,433)
			c.draw_line(p,p-Vector2(0,30),Color("795336"),2)
			c.draw_rect(Rect2(p-Vector2(4,32),Vector2(8,11)),Color("c64f3c"))
			if state.life.minute>=1080: c.draw_circle(p-Vector2(0,27),15,Color("ffca772d"))
	if bundles.get("voyage",{}).get("complete",false) and region=="harbor":
		var p=Vector2(610,390)
		c.draw_rect(Rect2(p-Vector2(13,75),Vector2(26,75)),Color("c3b997"))
		c.draw_rect(Rect2(p-Vector2(18,82),Vector2(36,12)),Color("6e8172"))
		c.draw_circle(p-Vector2(0,78),6,Color("ffe9a9"))
	if bundles.get("wild",{}).get("complete",false) and region=="market":
		var p=Vector2(418,285)
		c.draw_rect(Rect2(p-Vector2(15,48),Vector2(30,48)),Color("b68c42"))
		c.draw_rect(Rect2(p-Vector2(18,5),Vector2(36,8)),Color("dec178"))
		c.draw_string(ThemeDB.fallback_font,p-Vector2(10,25),"镇岳",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("fff1ba"))
