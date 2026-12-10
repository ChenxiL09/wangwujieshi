class_name WorldArt
extends RefCounted

static var landscapes: Dictionary = {}
const MARKET_LIGHTS = [Vector2(85,231),Vector2(107,232),Vector2(142,231),Vector2(174,231),Vector2(552,267),Vector2(583,267),Vector2(565,237),
	Vector2(347,358),Vector2(446,358),Vector2(365,380),Vector2(423,380),Vector2(503,375),Vector2(597,370)]
const LANDMARKS = {"forest":Vector2(193,397),"farm":Vector2(57,230),"forge":Vector2(615,400),"lantern":Vector2(342,433),
	"voyage":Vector2(610,390),"wild":Vector2(418,285)}

static func town_street(c: CanvasItem, region: String, places: Array, state: Dictionary, time: float, museum_ready: bool) -> void:
	var minute = float(state.life.minute)
	var level = CivicSystem.prosperity(state)
	var bell: Vector2 = DistrictPlan.BELLS[region]
	c.draw_line(bell-Vector2(12,0),bell-Vector2(12,31),Color("70523b"),5)
	c.draw_line(bell+Vector2(12,0),bell+Vector2(12,-31),Color("70523b"),5)
	c.draw_line(bell-Vector2(17,33),bell+Vector2(17,-33),Color("776749"),6)
	c.draw_colored_polygon(PackedVector2Array([bell-Vector2(6,24),bell+Vector2(6,-24),bell+Vector2(10,-7),bell+Vector2(-10,-7)]),Color("dbad64"))
	c.draw_circle(bell-Vector2(0,6),3,Color("f3d08c"))
	for site in places:
		if site.get("local",false) or (site.has("region") and site.region != "home"): continue
		_street_state(c,site,state,time,museum_ready)
	var origin = {"market":Vector2(382,277),"ranch":Vector2(430,486),"civic":Vector2(405,450),"harbor":Vector2(452,385)}[region]
	if region == "market" and minute < 540:
		for i in range(18):
			var p = Vector2(24+fposmod(i*53+time*7,670), 509+sin(time+i)*10)
			c.draw_line(p,p+Vector2(35+i%11,0),Color(.91,.92,.79,.10+i%4*.027),5.0,true)
		for i in range(5):
			var p = Vector2(97,292)-Vector2(1,23+fposmod(time*9+i*10,45))
			c.draw_circle(p+Vector2(i*4,0),5+i*.7,Color("eee5bd40"))
	if region == "market" and minute >= 990:
		for i in range(17):
			var p = Vector2(fposmod(110+i*71+time*8,670),169+fposmod(i*71-time*9,280))
			c.draw_rect(Rect2(p.round(),Vector2(2,2)),Color(1,.78,.43,.40+sin(time+i)*.11))
	if level >= 2:
		for i in range(level+1):
			var p = origin+Vector2(26+i*26,22+(i%2)*10)
			_planter(c,p)
	if level >= 3 or _festival_here(state,region):
		for i in range(9):
			var p = origin+Vector2((i-4)*27,-71+sin(i*.4)*11)
			var near = p+Vector2(27,-2)
			if i<8: c.draw_line(p,near,Color("66513f"),1)
			var flag = Color(["bc7353","e0b965","62958b"][i%3])
			c.draw_colored_polygon(PackedVector2Array([p,p+Vector2(14,0),p+Vector2(6+sin(time*3+i)*3,16)]),flag)
	if level >= 5 and region in ["market","harbor"] and state.life.get("mount_unlocked",false):
		var p = Vector2(fposmod(time*31,850)-70,105)
		c.draw_polyline(PackedVector2Array([p-Vector2(32,7),p-Vector2(9,-6),p,p+Vector2(14,5),p+Vector2(37,-8)]),Color("3a45477b"),5,true)
	if region in ["market","harbor"] and FestivalSystem.open_now(state,"lantern"):
		for i in range(12):
			var p = Vector2(fposmod(i*71+time*6,840),490+sin(i+time*.6)*12)
			c.draw_arc(p,10+i%4,0,TAU,16,Color("edb87558"),1.2,true)
			c.draw_rect(Rect2(p-Vector2(4,5),Vector2(8,7)),Color("e7b16b"))
		if region == "harbor":
			CreatureArt.boat(c,Vector2(653+sin(time*.16)*37,455),2,Vector2.RIGHT,time,1.1)
			for i in range(2):
				var at = Vector2(518+i*63+sin(time*.5-i)*16,388+i*8)
				CreatureArt.draw(c,at,{"species":"camel"},time+i,1.12,true)
	var scene = DistrictPlan.street_event(state)
	if region == "market" and scene == 0:
		var beat = fposmod(time,4.8)
		for i in range(8 if beat < .8 else 0):
			var t = beat * (18+i%4*5)
			var spark = Vector2(533+t*cos(i*2.36),391-t*(.2+i*.14)+t*t*.024)
			c.draw_line(spark,spark-Vector2(2,3),Color(Color("ffbb68"),1-beat),2,true)
	if region in ["market","harbor"] and scene == 1:
		for i in range(3):
			var t = fposmod(time*24+i*29,235)
			var bird = Vector2(450+t,482-t*.28+i*10)
			var wing = sin(time*7-i)*5-3
			c.draw_polyline(PackedVector2Array([bird+Vector2(-9,wing),bird-Vector2(3,3),bird,bird+Vector2(9,wing)]),Color("eee8ce"),2.25,true)
	if region == "market" and minute >= 540 and minute < 990 and state.today_weather not in ["降雨","暴雨"]:
		var cat = Vector2(383+cos(time*1.8)*27,272+sin(time*1.8)*9)
		c.draw_rect(Rect2(cat-Vector2(5,4),Vector2(11,4)),Color("c68557"))
		c.draw_rect(Rect2(cat+Vector2(3,-7),Vector2(5,5)),Color("d79b65"))
		c.draw_line(cat-Vector2(3,2),cat-Vector2(11,7),Color("c68557"),2)
		for i in range(2): c.draw_rect(Rect2(cat+Vector2(4+i*3,-9),Vector2(2,3)),Color("d79b65"))

static func _festival_here(state: Dictionary, region: String) -> bool:
	for id in FestivalSystem.EVENTS:
		if FestivalSystem.EVENTS[id][3] == region and FestivalSystem.scheduled(id,int(state.day)): return true
	return false

static func _street_state(c: CanvasItem, site: Dictionary, state: Dictionary, time: float, museum_ready: bool) -> void:
	var style = ""
	var minute = float(state.life.minute)
	var page = int(site.page)
	if page == 4:
		var change = float(state.market.grain_index.get("daily_change",0))
		if absf(change) > .045: style = "up" if change > 0 else "down"
	elif page == 1 and state.jade_stall.any(func(stone): return not stone.get("sold",false) and stone.get("rarity",0) >= 4): style = "gem"
	elif page == 2 and state.get("antique_cases",[]).any(func(item):
		return not item.sold and item.review.is_empty() and LifeCatalog.find("treasures",item.id).get("rarity",0) >= 4): style = "gem"
	elif page == 7 and minute >= 990 and state.life.night_market.settled != state.day: style = "market"
	elif page == 10 and minute >= 990 and state.life.showcase.settled != state.day: style = "market"
	elif page == 21 and museum_ready: style = "museum"
	if not style.is_empty(): WorldSignpost.badge(c,site.door,style,time)

static func town_lights(c: CanvasItem, region: String, places: Array, state: Dictionary, time: float) -> void:
	var minute = float(state.life.minute)
	var night = smoothstep(995,1190,minute)
	if night < .01: return
	for i in range(places.size()):
		var site: Dictionary = places[i]
		if site.get("local",false) or (site.has("region") and site.region != "home"): continue
		if region == "market" and site.page in [7,8,11,14]: continue
		var lit = clampf((minute-998-i*8)/134,0,1)
		_pool(c,site.door-Vector2(12,29), Color("ffb965"), lit*(.74+.1*sin(time*2+i*.71)),25)
	if region == "market":
		for i in range(MARKET_LIGHTS.size()):
			var tint = Color("ff764b") if i in [7,8] else Color("ffc86e")
			_pool(c,MARKET_LIGHTS[i],tint,night*(.82+sin(time*2.1+i)*.11),26 if i in [7,8,12] else 18)
		for i in range(11):
			var x = 40+i*60+sin(time+i)*6
			var y = 492+i%3*7
			c.draw_line(Vector2(x,y),Vector2(x+20,y),Color(1,.64,.25,night*.21),2,true)
	if FestivalSystem.open_now(state,"lantern") and region == "harbor":
		for i in range(11):
			var p = Vector2(fposmod(i*71+time*6,840),490+sin(i+time*.6)*12)
			_pool(c,p,Color("ff9d54"),night*.88,21)

static func _pool(c: CanvasItem, p: Vector2, color: Color, strength: float, radius: float) -> void:
	for band in range(7,0,-1):
		c.draw_circle(p,radius*(.18+band*.13),Color(color,strength*(.073-band*.006)),true,-1,true)
	c.draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),Color(color,strength*.39))

static func auction_table(c: CanvasItem, at: Vector2, outdoor: bool) -> void:
	var rug = Rect2(at+Vector2(-45,16),Vector2(90,45))
	c.draw_rect(rug,Color("5b3024"))
	c.draw_rect(rug.grow(-3),Color("9f543a"))
	c.draw_rect(rug.grow(-5),Color("d4a168"),false,1.2)
	c.draw_rect(Rect2(at+Vector2(-29,-8),Vector2(58,31)),Color("54372c"))
	c.draw_rect(Rect2(at+Vector2(-25,1),Vector2(50,16)),Color("8b573d"))
	c.draw_rect(Rect2(at+Vector2(-21,4),Vector2(42,11)),Color("b67a4b"),false,1)
	c.draw_rect(Rect2(at+Vector2(-34,-12),Vector2(68,11)),Color("a86743"))
	c.draw_line(at+Vector2(-34,-12),at+Vector2(34,-12),Color("e1b06f"),2.2)
	if outdoor:
		for side in [-1,1]:
			var p = at+Vector2(side*52,7)
			c.draw_line(p,p-Vector2(0,39),Color("70503a"),4)
			c.draw_rect(Rect2(p-Vector2(6,34),Vector2(12,13)),Color("b04f39"))
			c.draw_rect(Rect2(p-Vector2(3,31),Vector2(6,7)),Color("f2c47a"))

static func draw(c: CanvasItem, region: String, time: float, state: Dictionary) -> void:
	if region in HabitatPlan.REGIONS:
		_wild_ground(c, region, time, state.life)
		return
	if DistrictPlan.NAMES.has(region):
		_landscape(c, region, DistrictPlan.SIZE, Color("526b62"))
		_public_works(c, region, state.civic.projects)
		if region == "ranch": _fields(c, state.farm, time, int(state.day))
		return
	match region:
		"sea": _sea(c, time, state.life.route)
		"home": HomeArt.ground(c,state,time)

static func _landscape(c: CanvasItem, name: String, size: Vector2, edge: Color) -> void:
	if not landscapes.has(name): landscapes[name] = load("res://assets/world/" + name + ".png")
	c.draw_rect(Rect2(Vector2(-200, -200), size + Vector2(400, 400)), edge)
	c.draw_texture_rect(landscapes[name], Rect2(Vector2.ZERO, size), false)

static func _fields(c: CanvasItem, farm: Dictionary, time: float, day: int) -> void:
	for i in range(farm.plots.size()):
		var plot: Dictionary = farm.plots[i]
		var bed = DistrictPlan.plot(i)
		var watered: bool = int(plot.get("watered",0)) == day
		var unlocked = i < farm.unlocked
		if plot.soil.is_empty():
			var border = Color("e1c58b84") if unlocked else Color("5e704861")
			c.draw_rect(bed, border, false, 1.5)
			for n in range(4):
				var grass = bed.position + Vector2(6 + n * 16, 19 + posmod(i * 3 + n * 9, 28))
				c.draw_line(grass, grass + Vector2(-2, -5), Color("7a8441"), 2)
			continue
		var color = Color(FarmSystem.SOILS[plot.soil].color)
		if watered: color = color.darkened(.24)
		c.draw_rect(Rect2(bed.position + Vector2(0, 3), bed.size), color.darkened(0.3))
		c.draw_rect(bed, color)
		if watered:
			for drop in range(4): c.draw_circle(bed.position+Vector2(drop*13+12,7),1.5,Color("aed8d0"))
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
	var base = Color({"coast":"437f8d","reef":"345d78","abyss":"23434f","star":"141f3a"}[route])
	var foam = Color({"coast":"b0e5ce","reef":"8bdac9","abyss":"6d9f9e","star":"bac3ff"}[route])
	c.draw_rect(Rect2(Vector2.ZERO,SeaPlan.SIZE),base)
	if route != "star":
		var asset = "sea-"+route
		if not landscapes.has(asset): landscapes[asset] = load("res://assets/world/"+asset+".png")
		c.draw_texture_rect(landscapes[asset],Rect2(Vector2.ZERO,Vector2(2400,1600)),false,Color(1,1,1,.39))
	for shore in SeaPlan.shores[route]:
		var edge: PackedVector2Array = shore.duplicate()
		for i in range(edge.size()): edge[i] *= SeaPlan.SCALE
		c.draw_colored_polygon(edge, base.lerp(Color("57705b"),.68) if route != "star" else Color("392d4a"))
		edge.append(edge[0])
		c.draw_polyline(edge,Color(foam,.44),6,true)
	for i in range(228):
		var point = Vector2(34 + (i * 179) % 2310, 35 + (i * 157) % 1690) + Vector2(sin(time + i) * 7, 0)
		var color = Color(foam, .18 + sin(time * 1.5 + i) * .10)
		c.draw_line(point, point + Vector2(6 + i % 18, 0), color, 1.6)
		if route == "star" and i % 3 == 0: c.draw_circle(point, (1.0+(i%5)*.35), Color(foam,.52))
	if route == "star":
		for i in range(4): c.draw_arc(SeaPlan.arena(route),330+i*35,time*.10+i*.7,time*.10+i*.7+TAU*.87,125,Color(foam,.27-i*.04),2,true)
	for zone in SeaPlan.DANGERS[route]:
		var box = Rect2(zone.position * SeaPlan.SCALE, zone.size * SeaPlan.SCALE)
		c.draw_rect(box, Color("dc8b5a19"))
		for i in range(6):
			var p = box.position + Vector2(box.size.x * (i % 3 + 1) / 4, box.size.y * (i / 3.0 + 0.65) / 2.6)
			c.draw_arc(p, 12 + sin(time * 2 + i) * 3, 0, PI, 14, Color("e1b58a"), 1.8, true)
	for p in SeaPlan.ritual_points(route):
		_altar_prop(c,p,route,foam,true)
	for i in range(7):
		var point = SeaPlan.POINTS[route][3][1] * SeaPlan.SCALE + Vector2(34 * sin(time*.75+i),16*cos(time*.7+i*2))
		c.draw_arc(point,6+sin(time*3+i)*2,PI,TAU,12,Color(foam,.59),1.6,true)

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
		if kind.begins_with("salvage:"):
			c.draw_arc(point,25+sin(time*5)*4,0,TAU,36,Color("9cf3d1"),2.1,true)
			c.draw_arc(point,41,0,TAU,36,Color("79dfa565"),1.6,true)
			c.draw_colored_polygon(PackedVector2Array([point-Vector2(18,3),point-Vector2(10,10),point+Vector2(17,-7),point+Vector2(12,5)]),Color("376860"))
			continue
		if kind == "sea_trader":
			CreatureArt.boat(c, site.door, 2, Vector2.RIGHT, time, .95)
			for x in [-13,11]: c.draw_circle(site.door+Vector2(x,-33),6,Color("f88360"))
			continue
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
	c.draw_texture_rect(texture, Rect2(Vector2.ZERO, HabitatPlan.SIZE), false, Color(1,1,1,.76))
	if not ground_masks.has(region):
		var mask=Image.create(2560,1760,false,Image.FORMAT_RGBA8)
		mask.fill(Color.TRANSPARENT)
		var cliff = Color({"wild":"183d388e","wetland":"1a585997","meadow":"53683880","snow":"5b799989","gobi":"69382c8d","desert":"8a563393"}[region])
		for y in range(0,1760,16):
			for x in range(0,2560,16):
				if HabitatPlan.ground(Vector2(x+8,y+8), region):continue
				mask.fill_rect(Rect2i(x,y,16,16),cliff)
				if (x+y)%48==0:mask.fill_rect(Rect2i(x+2,y+5,10,2),Color(cliff.lightened(.07),.50))
		ground_masks[region]=ImageTexture.create_from_image(mask)
	c.draw_texture(ground_masks[region],Vector2.ZERO)
	var road = PackedVector2Array(HabitatPlan.TRAILS[region])
	var path_color = Color("ad9c72") if region in ["wild","wetland"] else base.lightened(.20)
	c.draw_polyline(road, Color(base.darkened(.24),.37), 46, true)
	c.draw_polyline(road, Color(path_color,.57), 36, true)
	for i in range(1, road.size()):
		var length = road[i - 1].distance_to(road[i])
		for n in range(0, int(length), 19):
			var p = road[i - 1].lerp(road[i], n / maxf(1, length))
			var d = road[i-1].direction_to(road[i]).orthogonal()
			var offset = d * sin(n * .17 + i) * 9
			var footprint = Rect2((p+offset).round()-Vector2(5,2),Vector2(9+n%8,4))
			c.draw_rect(footprint,Color(path_color.lightened(.22),.39))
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
	_arena(c, region, time, data, base)

static func _arena(c: CanvasItem, region: String, time: float, data: Dictionary, base: Color) -> void:
	var center = HabitatPlan.BOSS_CENTER
	var boss: Dictionary = data.get("bosses", {}).get(region, {})
	var phase_two: bool = boss.get("active",false) and boss.get("phase",1) == 2
	var edge = Color({"wild":"a26848","wetland":"74ab9d","meadow":"a8bb9a","gobi":"f48248","snow":"6cacba","desert":"c49b4b"}[region])
	var floor_tint = base.darkened(.26).lerp(edge.darkened(.43), .61 if phase_two else .27)
	var outline = PackedVector2Array()
	var vertices = 4 if region == "wetland" else (8 if region == "wild" else 28)
	for i in range(vertices):
		var point = Vector2.from_angle(i * TAU / vertices + (PI / 8 if region == "wild" else PI / 4))
		outline.append(center + point * (Vector2(393,345) if region == "wetland" else (Vector2(355,267) if region == "gobi" else Vector2(300,300))))
	c.draw_colored_polygon(outline, Color(floor_tint,.92))
	outline.append(outline[0])
	c.draw_polyline(outline, edge.darkened(.36), 11, true)
	c.draw_polyline(outline, Color(edge, .85), 2, true)
	for y in range(-250,261,24):
		for x in range(-280,281,49):
			var p = center + Vector2(x+posmod(y,48)*.5,y)
			var stamp = posmod(x*17+y*41,19)
			if Geometry2D.is_point_in_polygon(p+Vector2(19,9),outline) and Geometry2D.is_point_in_polygon(p-Vector2(19,9),outline):
				var rect = Rect2(p-Vector2(23,10),Vector2(44,19))
				var hue = Color(floor_tint.lightened(stamp*.013),.20+stamp*.012)
				c.draw_rect(rect,hue)
				c.draw_line(rect.position,rect.position+Vector2(rect.size.x,0),Color(edge,.14),1)
				c.draw_rect(Rect2(p+Vector2(stamp-9,3),Vector2(5,1)),Color(edge,.20))
	for i in range(3):
		var ring = PackedVector2Array()
		for point in outline: ring.append(center.lerp(point, .20 + i * .18))
		c.draw_polyline(ring, Color(edge, .22 - i * .038), 2, true)
	for i in range(180):
		var p = center + Vector2(posmod(i*173,650)-325,posmod(i*283,650)-325)
		if not Geometry2D.is_point_in_polygon(p, outline): continue
		c.draw_rect(Rect2(p,Vector2(3+i%8,2)), Color(edge, .28))
	for i in range(8):
		var p = center + Vector2.from_angle(i * TAU / 8.0) * 254
		c.draw_rect(Rect2(p - Vector2(11,8),Vector2(22,16)), Color(edge,.25),false,2)
		if phase_two: c.draw_circle(p, 32 + 5 * sin(i+time*3), Color(edge,.19))
	for i in range(HabitatPlan.ritual_sites(region).size()):
		var p: Vector2 = HabitatPlan.ritual_sites(region)[i]
		var lit: bool = i in data.get("boss_rituals",{}).get(region,[])
		if region == "wild": _bamboo(c, p, lit, time)
		else: _altar_prop(c, p, region, edge if lit else edge.darkened(.35), lit)
	var points = HabitatPlan.stage_props(region)
	for i in range(points.size()):
		var p: Vector2 = points[i]
		if i in boss.get("columns", []):
			c.draw_line(p, p + Vector2(38,-12), edge.darkened(.42), 7, true)
		elif region == "wild": _bamboo(c,p,false,time)
		else: _altar_prop(c,p,region,edge,phase_two and (region != "snow" or boss.get("overloaded",false)))
	if region == "wild":
		for i in range(15):
			var p = center + Vector2.from_angle((i + .5) * TAU / 15.0) * (308 + (i % 3) * 5)
			_bamboo(c, p, false, time)
		var gold = Color(edge.lightened(.29),.58)
		for i in range(8):
			var d = Vector2.from_angle(i*TAU/8.0)
			var p = center+d*92
			var side = d.orthogonal()
			c.draw_polyline(PackedVector2Array([p+side*14,p+d*22+side*12,p+d*34,p+d*22-side*12,p-side*14]),gold,2,true)
		for i in range(2):
			c.draw_arc(center,49+i*9,0,TAU,48,gold,2,true)
	if phase_two:
		for i in range(28):
			var p = center + Vector2.from_angle(i * TAU / 28 + time * .06) * (250 + 25 * sin(time + i))
			c.draw_line(p, p + Vector2(4, -9), Color(edge.lightened(.22), .42), 2, true)

static func _bamboo(c: CanvasItem, p: Vector2, cut: bool, time: float) -> void:
	var height = 21.0 if cut else 77.0
	var top = p + Vector2(2 * sin(time * 1.6 + p.x) - 10, -height)
	c.draw_line(p, top, Color("211f1b"), 17, true)
	c.draw_line(p + Vector2(-2,0), top + Vector2(-2,0), Color("735c39") if cut else Color("7f4c35"), 9, true)
	for i in range(1, 4 if not cut else 2):
		var joint = p.lerp(top, i * .22)
		c.draw_line(joint - Vector2(8,0), joint + Vector2(7,0), Color("d2905a"), 2, true)
	if not cut:
		var mark = top.lerp(p, .43)
		c.draw_colored_polygon(PackedVector2Array([mark-Vector2(11,7),mark+Vector2(10,-15),mark+Vector2(12,8),mark+Vector2(-7,17)]),Color("d46a48"))
		c.draw_circle(mark, 15, Color("ff986631"), true, -1, true)
		for i in range(5):
			var d = Vector2((-1 if i%2 == 0 else 1)*(17+i*3),-12+sin(time*1.4+i)*3)
			var root = top.lerp(p,.08+i*.095)
			var tip = root + d
			c.draw_line(root,tip,Color("302d25"),2)
			c.draw_colored_polygon(PackedVector2Array([root,tip+Vector2(3,-4),tip+d*.44,tip+Vector2(0,4)]),Color("4c5431").lightened(i*.022))

static func _altar_prop(c: CanvasItem, p: Vector2, region: String, color: Color, lit: bool) -> void:
	var r = 17.0 if region in ["gobi","snow"] else 12.0
	var h = 39 if region in ["snow","meadow","desert"] else 24
	c.draw_colored_polygon(PackedVector2Array([p-Vector2(r,0),p-Vector2(r*.66,h*.62),p-Vector2(0,h),p+Vector2(r*.70,-h*.74),p+Vector2(r,0)]),color.darkened(.30))
	c.draw_line(p-Vector2(0,h),p+Vector2(-4,-7),color.lightened(.27),2.3,true)
	if lit:
		c.draw_circle(p-Vector2(0,h*.62), 22, Color(color.lightened(.25),.25),true,-1,true)
		c.draw_arc(p, r*1.55, 0, TAU, 24, Color(color.lightened(.32),.8),2,true)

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

static func portal(c: CanvasItem, at: Vector2, locked: bool, near: bool, time: float) -> void:
	var tone = Color("8f6b4b") if not locked else Color("6e685b")
	for x in [-17,17]:
		var p = at + Vector2(x,0)
		c.draw_rect(Rect2(p-Vector2(4,39),Vector2(8,39)),tone)
		c.draw_rect(Rect2(p-Vector2(4,39),Vector2(2,38)),tone.lightened(.28))
	c.draw_colored_polygon(PackedVector2Array([at-Vector2(24,35),at-Vector2(20,45),at+Vector2(20,-45),at+Vector2(24,-35)]),tone.darkened(.26))
	c.draw_line(at+Vector2(-20,-44),at+Vector2(20,-44),tone.lightened(.42),1.6)
	if locked:
		c.draw_line(at+Vector2(-20,-10),at+Vector2(20,-22),Color("a46b56"),5)
	elif near:
		for i in range(3):
			var glow = .38 + .22 * sin(time*5+i)
			var p = at + Vector2(0,i*7-4)
			c.draw_polyline(PackedVector2Array([p+Vector2(-7,3),p-Vector2(0,2),p+Vector2(7,3)]),Color(1,.87,.57,glow),2,true)

static func festival(c: CanvasItem, at: Vector2, life: Dictionary, time: float) -> void:
	var flags = PackedVector2Array()
	for i in range(11):
		var p = at+Vector2((i-5)*31,-105+18*sin(i*PI/10))
		flags.append(p)
		var glow = .23+.10*sin(time*3+i)
		c.draw_circle(p+Vector2(0,9),22,Color(1,.64,.24,glow),true,-1,true)
		c.draw_rect(Rect2(p-Vector2(7,-2),Vector2(14,16)),Color("b76a42"))
		c.draw_rect(Rect2(p-Vector2(4,-4),Vector2(8,12)),Color("f0bd69"))
	c.draw_polyline(flags,Color("7d4c35"),1.9,true)
	for i in range(mini(life.pets.size(),4)):
		CreatureArt.draw(c,at+Vector2(31*(i-1.5),24+(i%2)*9),life.pets[i],time,.67)
	for i in range(3):
		PixelArt.person(c,at+Vector2((i-1)*68,41),Vector2.UP,time*4,i)

static func revival_works(c: CanvasItem, region: String, state: Dictionary, time: float) -> void:
	var bundles: Dictionary=state.life.revival_bundles
	if bundles.get("forest",{}).get("complete",false) and region in ["market","ranch","wild"]:
		var p: Vector2={"market":LANDMARKS.forest,"ranch":DistrictPlan.spawn("ranch"),"wild":HabitatPlan.CAMPFIRES[0]+Vector2(65,30)}[region]
		for x in [-10,10]: c.draw_circle(p+Vector2(x,2),5,Color("443b2b"))
		c.draw_rect(Rect2(p-Vector2(16,15),Vector2(32,16)),Color("9a7448"))
	if bundles.get("farm",{}).get("complete",false) and region=="ranch":
		c.draw_line(Vector2(40,220),Vector2(40,470),Color("73bfc0"),8)
		for row in range(3): c.draw_line(Vector2(40,250+row*70),Vector2(390,250+row*70),Color("79a9a1"),3)
		var p: Vector2=LANDMARKS.farm
		c.draw_arc(p,21,0,TAU,24,Color("a48a5e"),4)
		for i in range(8): c.draw_line(p,p+Vector2.from_angle(time*.5+i*TAU/8)*21,Color("9b7b4e"),2)
	if bundles.get("forge",{}).get("complete",false) and region=="market":
		var p: Vector2=LANDMARKS.forge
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
		var p: Vector2=LANDMARKS.voyage
		c.draw_rect(Rect2(p-Vector2(13,75),Vector2(26,75)),Color("c3b997"))
		c.draw_rect(Rect2(p-Vector2(18,82),Vector2(36,12)),Color("6e8172"))
		c.draw_circle(p-Vector2(0,78),6,Color("ffe9a9"))
	if bundles.get("wild",{}).get("complete",false) and region=="market":
		var p: Vector2=LANDMARKS.wild
		c.draw_rect(Rect2(p-Vector2(15,48),Vector2(30,48)),Color("b68c42"))
		c.draw_rect(Rect2(p-Vector2(18,5),Vector2(36,8)),Color("dec178"))
		c.draw_string(ThemeDB.fallback_font,p-Vector2(10,25),"镇岳",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("fff1ba"))
