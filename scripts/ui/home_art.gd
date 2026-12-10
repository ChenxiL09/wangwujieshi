class_name HomeArt
extends RefCounted

const PALETTES = {
	"wood":["543d30","b58a59","d9b27c","86664d","d5c3aa","ab694a"],
	"bamboo":["35493c","78866a","a6a97b","52654a","bac99c","7b965d"],
	"coral":["293e4a","6d9898","9fc3b4","466c72","c7c7a4","dd8e71"],
	"frost":["43506b","849caf","b4c9d2","576982","cbd9df","92c8cf"],
	"gilt":["594136","b38956","dac08a","895837","ddbb82","cb7750"],
	"astral":["2a2e52","4b5477","7e83a3","383858","a09bc5","dcaa8d"]
}
const FURNITURE = {
	"bed":Rect2(39,50,283,301),"show":Rect2(405,85,272,256),"work":Rect2(744,22,313,319),
	"tea":Rect2(1099,102,327,199),"nest":Rect2(48,483,264,202),"cabinet":Rect2(405,387,272,320),
	"lamp":Rect2(831,393,137,313),"screen":Rect2(1101,403,326,292),"hearth":Rect2(69,753,221,314),
	"plant":Rect2(394,746,292,318),"rug":Rect2(739,821,324,187),"rack":Rect2(1113,766,305,283)
}
static var furniture: Texture2D
static var scapes: Texture2D

static func ground(c: CanvasItem, state: Dictionary, time: float) -> void:
	var data: Dictionary = state.life
	var palette: Array = PALETTES.get(data.home_layout.theme,PALETTES.wood)
	var bounds = HomePlan.area(data)
	c.draw_rect(Rect2(-400,-400,HomePlan.BOUNDS[HomePlan.tier(data)].x+800,HomePlan.BOUNDS[HomePlan.tier(data)].y+800),Color("253a37"))
	c.draw_rect(bounds.grow(10),Color(palette[0]).darkened(.25))
	for room in HomePlan.rooms(data):
		var rect: Rect2 = room[2]
		var green: bool = room[0]=="yard"
		var watery: bool = room[0]=="aqua"
		var wood = Color("657b51") if green else (Color("498280") if watery else Color(palette[1]))
		var bright = Color("809064") if green else (Color("77a399") if watery else Color(palette[2]))
		c.draw_rect(rect,wood)
		_floor(c,rect,wood,bright,green or watery)
		c.draw_rect(rect.grow(-4),Color(bright,.48),false,2)
		c.draw_rect(rect.grow(-9),Color(wood.darkened(.25),.34),false,1)
		var plaque = rect.position+Vector2(18,31 if rect.position.y==bounds.position.y else 15)
		if green:
			_garden(c,rect,time)
		elif watery:
			if state.life.minute>=1170 and state.life.tanks.any(func(tank):return "stars" in EstateSystem.aquarium_synergies(tank)):
				c.draw_rect(rect.grow(-6),Color(.34,.67,.96,.18+.045*sin(time*1.4)))
			for i in range(5):
				var x = rect.position.x+39+i*(rect.size.x-78)/4.0
				c.draw_line(Vector2(x,rect.position.y+66),Vector2(x+22,rect.end.y-18),Color("bce4cc20"),2.0)
		if rect.position.y==bounds.position.y: _wall(c,rect,state,time,palette,watery)
		_room_name(c,plaque,room[1],palette)
	for index in HomePlan.walls(data).size():
		var partition: Rect2 = HomePlan.walls(data)[index]
		c.draw_rect(partition.grow(1),Color(palette[0]).darkened(.16))
		if partition.size.x>partition.size.y:
			c.draw_rect(Rect2(partition.position-Vector2(0,13),Vector2(partition.size.x,17)),Color(palette[0]))
			c.draw_line(partition.position-Vector2(0,12),Vector2(partition.end.x,partition.position.y-12),Color(palette[3]),2)
		else: c.draw_line(partition.position+Vector2(4,0),Vector2(partition.position.x+4,partition.end.y),Color(palette[3]),2)
	var door = HomePlan.spawn(data)+Vector2(0,32)
	c.draw_rect(Rect2(door-Vector2(25,6),Vector2(50,13)),Color("3d352c"))
	c.draw_line(door-Vector2(19,1),door+Vector2(19,-1),Color("d4a269"),3)
	for site in HomePlan.stations(data).slice(0,2):
		var at: Vector2 = site.door-Vector2(0,18)
		c.draw_rect(Rect2(at-Vector2(13,0),Vector2(26,18)),Color("6c4b35"))
		c.draw_rect(Rect2(at-Vector2(14,3),Vector2(28,6)),Color("bc8c5c"))
		c.draw_rect(Rect2(at-Vector2(7,8),Vector2(14,7)),Color("e0bb7c"))

static func _room_name(c: CanvasItem, at: Vector2, title: String, colors: Array) -> void:
	var font = ThemeDB.fallback_font
	var width = font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x
	var plaque = Rect2(at-Vector2(5,12),Vector2(width+10,15))
	c.draw_rect(plaque,Color(colors[0]))
	c.draw_rect(plaque.grow(-1),Color("b19460"),false,1)
	c.draw_string(font,at,title,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("f0d7a2"))

static func _floor(c: CanvasItem, rect: Rect2, base: Color, light: Color, tile: bool) -> void:
	for row in range(ceili(rect.size.y/16.0)):
		var y = rect.position.y+16*row
		var step = 32 if tile else 80
		c.draw_line(Vector2(rect.position.x,y),Vector2(rect.end.x,y),Color(base.darkened(.21),.64),1)
		for x in range(int(rect.position.x)+row%2*(step/2),int(rect.end.x)-8,step):
			var width = minf(step-4,rect.end.x-x)
			c.draw_rect(Rect2(x+1,y+3,width,minf(11,rect.end.y-y-4)),Color(light,.05+.12*posmod(x*9+row*31,17)/17.0))
			for k in range(2):
				var grain = minf(width-2,9+posmod(x+row*5+k*33,30))
				c.draw_line(Vector2(x+4+k*5,y+7+k*4),Vector2(x+4+k*5+grain,y+7+k*4),Color(light,.26),1)

static func _wall(c: CanvasItem, room: Rect2, state: Dictionary, time: float, palette: Array, watery: bool) -> void:
	var wall = Rect2(room.position,Vector2(room.size.x,34))
	c.draw_rect(wall,Color(palette[4]).darkened(.10))
	for x in range(int(wall.position.x)+8,int(wall.end.x),29):
		c.draw_line(Vector2(x,wall.position.y),Vector2(x,wall.end.y),Color(Color(palette[3]),.35),1)
	c.draw_line(Vector2(wall.position.x,wall.end.y),wall.end,Color(palette[0]),6)
	var window = Rect2(room.position+Vector2(room.size.x*.48-33,4),Vector2(66,28))
	var rain = state.today_weather in ["降雨","暴雨"]
	var night = float(state.life.minute)>=1170
	var sky = Color("2c365a") if night else (Color("6c8c96") if rain else Color("add4d0"))
	c.draw_rect(window.grow(4),Color("654b3a"))
	c.draw_rect(window,sky if not watery else Color("3b727b"))
	if night:
		c.draw_circle(window.position+Vector2(47,8),5,Color("f3d7ac"))
		for i in range(6):
			c.draw_circle(window.position+Vector2(5+i*9,22+sin(i)*2),1.8,Color("dd8571"))
	elif rain:
		for i in range(15):
			var p = window.position+Vector2(2+posmod(i*21,60),fposmod(time*13+i*7,24))
			c.draw_line(p,p+Vector2(-1,5),Color("c1d6c68e"),1)
	elif state.life.minute<630:
		var points = PackedVector2Array([window.position+Vector2(2,25),window.end,window.end+Vector2(92,130),window.end+Vector2(19,130)])
		c.draw_colored_polygon(points,Color("ffeac038"))
		for i in range(12):
			var y = fposmod(time*9+i*16,116)
			var p = window.end+Vector2(y*.55+i%6*4-38,y+5)
			c.draw_rect(Rect2(p.round(),Vector2(2,2)),Color("fff2cb68"))
	for j in [-1,0,1]:
		var x = window.get_center().x+j*18
		c.draw_line(Vector2(x,window.position.y),Vector2(x,window.end.y),Color("a5835b"),2)
	c.draw_line(window.position+Vector2(0,16),Vector2(window.end.x,window.position.y+16),Color("a5835b"),2)
	c.draw_line(window.end-Vector2(window.size.x+4,0),window.end+Vector2(4,0),Color("d5ae79"),4)

static func _garden(c: CanvasItem, rect: Rect2, time: float) -> void:
	var pond = rect.position+Vector2(rect.size.x*.64,rect.size.y*.62)
	c.draw_set_transform(pond,0,Vector2(1,.58))
	c.draw_circle(Vector2.ZERO,54,Color("a2a587"))
	c.draw_circle(Vector2.ZERO,48,Color("497b80"))
	c.draw_circle(Vector2.ZERO,43,Color("629c95"))
	for i in range(4): c.draw_arc(Vector2.ZERO,12+i*8+sin(time+i)*2,0,PI*1.5,20,Color("abe0c380"),1.15,true)
	c.draw_set_transform(Vector2.ZERO)
	for i in range(6):
		var p = rect.position+Vector2(22+i*32,28+i%2*9)
		c.draw_rect(Rect2(p,Vector2(28,24)),Color("576f4a"))
		c.draw_circle(p+Vector2(12,7),9,Color("869853"))
		c.draw_circle(p+Vector2(13,6),4,Color("d9b883" if i%2==0 else "c28e82"))

static func fixture(c: CanvasItem, entry: Dictionary, state: Dictionary, time: float, ripple: float = 0.0) -> void:
	var box: Rect2 = entry.box
	var form: String = entry.form
	var p = box.position
	var item: Dictionary = entry.item
	if form in ["tank","panorama"]:
		aquarium(c,box,item,time,ripple,false)
		return
	var sprite = "tea" if form=="bench" else form
	if FURNITURE.has(sprite): _sprite(c,box,sprite,int(entry.turn))
	else:
		c.draw_rect(Rect2(p+Vector2(3,7),box.size),Color("221f2152"))
		c.draw_rect(box,Color("795336"))
		c.draw_rect(box.grow(-3),Color("a78053"))
		c.draw_rect(Rect2(p+Vector2(2,2),Vector2(box.size.x-4,4)),Color("d4ad72"))
	match form:
		"bed":
			if entry.uid=="bed" and state.life.home_layout.bed_day==state.day:
				var head = box.position+Vector2(box.size.x/2,26)
				c.draw_circle(head-Vector2(0,3),7,Color("46372b"))
				c.draw_circle(head,5,Color("d4a87c"))
		"show","relic","crest":
			if not item.is_empty(): CreatureArt.draw(c,box.get_center()+Vector2(0,-3 if form=="show" else 8),item,time,.46)
		"honor": _honor_wall(c,box,state,time)
		"rack":
			for i in LifeCatalog.all("weapons").size():
				var weapon: Dictionary = LifeCatalog.all("weapons")[i]
				if not state.life.combat.get("weapons",{}).has(weapon.id): continue
				var at = p+Vector2(16+i*20,16)
				CreatureArt.weapon(c,at,weapon.id,.57,state.life.combat.get("lantern_dye",false))
		"dummy":
			var at = box.get_center()
			c.draw_line(at+Vector2(0,12),at-Vector2(0,25),Color("704d3d"),6)
			c.draw_circle(at-Vector2(0,20),10,Color("c7a276"))
			c.draw_line(at-Vector2(15,10),at+Vector2(15,-10),Color("966b45"),4)
		"scope":
			var at = box.get_center()
			c.draw_line(at-Vector2(0,9),at+Vector2(-7,11),Color("7e5139"),3)
			c.draw_line(at-Vector2(0,9),at+Vector2(8,11),Color("7e5139"),3)
			c.draw_line(at+Vector2(-11,-6),at+Vector2(13,-23),Color("d3ab66"),8,true)
			c.draw_circle(at+Vector2(13,-22),5,Color("b8dabd"))
		"feeder":
			c.draw_rect(box.grow(-7),Color("587d73"))
			c.draw_circle(box.get_center(),4,Color("eddeaa"))

static func _sprite(c: CanvasItem, box: Rect2, id: String, turn: int) -> void:
	if furniture==null: furniture = load("res://assets/world/estate-furniture.png")
	var src: Rect2 = FURNITURE[id]
	var span = box.size if id=="rug" else Vector2(box.size.x,box.size.x*src.size.y/src.size.x)
	if id=="bed": span = Vector2(box.size.x,box.size.y+7)
	if id=="lamp": span = Vector2(24,56)
	if id=="rack": span.y = minf(span.y,64)
	var anchor = Vector2(box.get_center().x-span.x*.5,box.end.y-span.y)
	if turn>=2:
		c.draw_set_transform(anchor+Vector2(span.x,0),0,Vector2(-1,1))
		c.draw_texture_rect_region(furniture,Rect2(Vector2.ZERO,span),src)
		c.draw_set_transform(Vector2.ZERO)
	else: c.draw_texture_rect_region(furniture,Rect2(anchor,span),src)

static func lamplight(c: CanvasItem, fixtures: Array, state: Dictionary, time: float) -> void:
	var night = smoothstep(990,1200,float(state.life.minute))
	if state.today_weather in ["降雨","暴雨"]: night = maxf(.65,night)
	if night<=.02: return
	for entry in fixtures:
		var aquarium_glow = entry.form=="panorama" and "stars" in EstateSystem.aquarium_synergies(entry.item)
		if not aquarium_glow and entry.form not in ["lamp","hearth","work"]: continue
		var p: Vector2 = entry.box.get_center()-Vector2(0,15) if not aquarium_glow else entry.box.get_center()+Vector2(0,8)
		var color = Color("66a7d9") if aquarium_glow else Color("ffa968")
		for i in range(5): c.draw_circle(p,12+i*(13 if aquarium_glow else 5),Color(color,night*(.043+.013*sin(time*5+i))),true,-1,true)

static func _honor_wall(c: CanvasItem, box: Rect2, state: Dictionary, time: float) -> void:
	var record: Dictionary = state.life.home_layout.honors
	for i in range(10):
		var at = box.position+Vector2(14+i%5*44,13+floori(i/5.0)*23)
		var id: String = HabitatPlan.REGIONS[i] if i<6 else SeaPlan.ROUTES[i-6]
		var seen = record.has(("land:" if i<6 else "sea:")+id)
		seen = seen or (state.life.get("unique_rewards",{}).has("mark:"+id) if i<6 else state.voyage.sea_marks.has(id))
		c.draw_rect(Rect2(at-Vector2(8,8),Vector2(17,16)),Color("4d3f34"))
		if seen:
			c.draw_circle(at,7,Color("cca968" if i<6 else "7bc4be"))
			c.draw_circle(at-Vector2(.5,1),3.8,Color("f4df93" if i<6 else "c3e1cb"),false,1.4)
			var mascot: String = ["tiger","griffin","monitor","dragon","scorpion","triceratops"][i] if i<6 else ["compass","crown","clock","orb"][i-6]
			CreatureArt.draw(c,at+Vector2(5,6),{"species":mascot},0,.34)
			c.draw_circle(at+Vector2(sin(time+i)*5,-6),1,Color("f7e8ad"))

static func aquarium(c: CanvasItem, box: Rect2, tank: Dictionary, time: float, ripple: float = 0.0, immersive: bool = false) -> void:
	var scape = int(tank.get("scape",0))%4
	var palettes = [["427e79","75a78b","bbe0be"],["326f85","7c9d9e","eabb92"],["28485d","547779","d5b48c"],["293a6c","48668f","a6ead8"]]
	var shades: Array = palettes[scape]
	var buffs = EstateSystem.aquarium_synergies(tank) if tank.has("fish") else []
	var aqua = box.grow(-4)
	c.draw_rect(box.grow(2),Color("514038"))
	if scapes==null: scapes = load("res://assets/world/estate-aquascapes.png")
	var cell = scapes.get_size()*.5
	var source = Rect2(Vector2(scape%2,floori(scape/2.0))*cell+Vector2.ONE,cell-Vector2(2,2))
	c.draw_texture_rect_region(scapes,aqua,source)
	var sand = Rect2(Vector2(aqua.position.x,aqua.end.y-maxf(5,aqua.size.y*.16)),Vector2(aqua.size.x,maxf(5,aqua.size.y*.16)))
	for i in range(clampi(int(aqua.size.x/39),3,23)):
		var x = aqua.position.x+8+i*(aqua.size.x-16)/maxi(2,int(aqua.size.x/39)-1)
		var height = fposmod(time*(10+i%4*3)+i*i*36,aqua.size.y-6)
		c.draw_circle(Vector2(x+sin(time+i)*3,aqua.end.y-height-3),1+i%3*(1.25 if immersive else .44),Color(Color(shades[2]),.55),false,1.0,true)
	for i in range(4):
		var x = aqua.position.x+fposmod(time*8+i*aqua.size.x*.27,aqua.size.x)
		var ray = PackedVector2Array([Vector2(x,aqua.position.y),Vector2(minf(x+15,aqua.end.x),aqua.position.y),Vector2(minf(x+aqua.size.y*.26,aqua.end.x),sand.position.y)])
		c.draw_colored_polygon(ray,Color(Color(shades[2]),.035+.018*sin(time*.7+i)))
	for i in tank.get("fish",[]).size():
		var fish: Dictionary = tank.fish[i]
		var species: String = fish.species
		var base = .87 if species in ["pearl","pearl_clam","nautilus","catfish"] else (.41 if species in ["carp","lotus","koi_star","tang"] else .57)
		var wave = sin(time*(.38+i%3*.11)+i*2.38)
		var pos = aqua.position+Vector2(aqua.size.x*(.50+wave*(.33+.05*maxf(0,ripple))),aqua.size.y*(base+sin(time*(1.3 if ripple>0 else .52)+i)*.08))
		if ripple<0:
			var feed_at = aqua.position+Vector2(aqua.size.x*(.5+(i%3-1)*.08),aqua.size.y*.36+6*i%5)
			pos = pos.lerp(feed_at,clampf(-ripple*.42,0,1))
		var zoom = (1.4 if immersive else (.55 if box.size.x>120 else .32)) * clampf(float(fish.size)/maxf(1.0,float(fish.get("base_size",fish.size))),.85,1.5)
		if species in ["comet","abyss","jelly"]:
			for j in range(4): c.draw_circle(pos+Vector2(j*3-3,-3),3.0-j*.4,Color("88e4db55"),true,-1,true)
		CreatureArt.draw(c,pos,fish,time+i,zoom,cos(time*.41+i*2.38)<0)
	if "dragons" in buffs or "stars" in buffs:
		var glow = Color("ffd391") if "dragons" in buffs else Color("a1d3ff")
		c.draw_rect(aqua,Color(glow,.10))
		c.draw_rect(aqua.grow(-1),Color(glow,.66),false,2)
	if tank.get("pearl_ready",false): c.draw_circle(sand.get_center()-Vector2(0,3),4.5,Color("ffffcc"))
	c.draw_line(aqua.position,aqua.position+Vector2(aqua.size.x,0),Color("d1e5cf"),2)
	c.draw_line(aqua.position+Vector2(1,2),aqua.position+Vector2(1,aqua.size.y-2),Color("b6e1cb82"),2)

