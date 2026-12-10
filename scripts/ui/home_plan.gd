class_name HomePlan
extends RefCounted

const CELL = 16
const ROOMS = {
	1:[["loft","后阁",Rect2(208,112,352,144)],["hall","万物行前铺",Rect2(208,256,352,176)]],
	2:[["loft","起居茶室",Rect2(96,96,288,256)],["work","私家工坊",Rect2(384,96,288,256)],
		["yard","小天井",Rect2(672,96,192,256)],["hall","万物行前厅",Rect2(96,352,768,208)]],
	3:[["loft","起居茶室",Rect2(64,64,256,288)],["honor","山海战绩",Rect2(320,64,272,288)],
		["aqua","水族长廊",Rect2(592,64,496,288)],["hall","万物双排展厅",Rect2(64,352,656,288)],
		["yard","灵泉小院",Rect2(720,352,368,288)]],
	4:[["loft","后宅与工坊",Rect2(64,64,304,304)],["honor","观星露台",Rect2(368,64,288,304)],
		["aqua","全景海底隧道",Rect2(656,64,624,304)],["hall","私家万宝馆",Rect2(64,368,768,416)],
		["yard","珍兽生态园",Rect2(832,368,448,416)]]
}
const BOUNDS = [Vector2.ZERO,Vector2(768,512),Vector2(960,640),Vector2(1152,720),Vector2(1344,864)]
const SIZES = {"bed":Vector2(48,64),"tea":Vector2(64,32),"work":Vector2(64,32),"rack":Vector2(112,32),
	"honor":Vector2(208,48),"tank":Vector2(64,48),"panorama":Vector2(320,96),"show":Vector2(48,32),
	"rug":Vector2(64,32),"screen":Vector2(64,16),"crest":Vector2(48,24),"nest":Vector2(48,32),
	"plant":Vector2(32,32),"hearth":Vector2(64,32),"bench":Vector2(64,32),"lamp":Vector2(32,32),
	"cabinet":Vector2(48,32),"dummy":Vector2(32,32),"feeder":Vector2(32,32)}

static func tier(data: Dictionary) -> int:
	return int(LifeCatalog.find("houses",data.house).get("tier",1))

static func rooms(data: Dictionary) -> Array:
	return ROOMS[tier(data)]

static func area(data: Dictionary) -> Rect2:
	var bounds: Rect2 = rooms(data)[0][2]
	for room in rooms(data): bounds = bounds.merge(room[2])
	return bounds

static func floor_bounds(data: Dictionary) -> Rect2:
	var outer = area(data)
	return Rect2(outer.position+Vector2(12,37),outer.size-Vector2(24,49))

static func passages(data: Dictionary) -> Array:
	var spots = stations(data)
	var outer = area(data)
	for room in rooms(data):
		var r: Rect2 = room[2]
		if r.position.y==outer.position.y: spots.append({"door":Vector2(r.get_center().x,r.end.y)})
		if r.position.x>outer.position.x: spots.append({"door":Vector2(r.position.x,r.get_center().y)})
	return spots

static func room_at(data: Dictionary, id: String) -> Rect2:
	for room in rooms(data):
		if room[0]==id: return room[2]
	return rooms(data)[0][2]

static func spawn(data: Dictionary) -> Vector2:
	var hall = room_at(data,"hall")
	return Vector2(hall.get_center().x,hall.end.y-32)

static func stations(data: Dictionary) -> Array:
	var hall = room_at(data,"hall")
	return [
		{"title":"万物行展台与行囊","owner":"前铺 · 晚市开市","door":hall.position+Vector2(109,hall.size.y-86),"page":0},
		{"title":"居家生活 · 宅邸账册","owner":"装修、购置和照看","door":hall.end-Vector2(110,84),"page":10},
		{"title":"出门","owner":"返回临川中心街","door":spawn(data)+Vector2(0,16),"page":0,"region":"market"}
	]

static func walls(data: Dictionary) -> Array[Rect2]:
	var dividers: Array[Rect2] = []
	var outer = area(data)
	for room in rooms(data):
		var r: Rect2 = room[2]
		var middle = r.get_center()
		if r.position.x>outer.position.x:
			dividers.append(Rect2(r.position-Vector2(4,0),Vector2(8,r.size.y*.5-28)))
			dividers.append(Rect2(Vector2(r.position.x-4,middle.y+28),Vector2(8,r.size.y*.5-28)))
	var split = rooms(data)[0][2].end.y
	for room in rooms(data):
		var r: Rect2 = room[2]
		if r.position.y != outer.position.y: continue
		dividers.append(Rect2(Vector2(r.position.x,split-4),Vector2(r.size.x*.5-28,8)))
		dividers.append(Rect2(Vector2(r.get_center().x+28,split-4),Vector2(r.size.x*.5-28,8)))
	return dividers

static func _furnishing(uid: String, form: String, name: String, room: Rect2, offset: Vector2, item: Dictionary = {}) -> Dictionary:
	return {"uid":uid,"form":form,"name":name,"at":room.position+offset,"zone":room,"item":item,"turn":0,
		"solid":form not in ["rug","nest"],"move":true}

static func fixtures(data: Dictionary) -> Array:
	var items = []
	var level = tier(data)
	var loft = room_at(data,"loft")
	var hall = room_at(data,"hall")
	var pantry = room_at(data,"work" if level==2 else "loft")
	var water = room_at(data,"aqua" if level>=3 else ("work" if level==2 else "loft"))
	var garden = room_at(data,"yard" if level>=2 else "loft")
	items.append(_furnishing("bed","bed","后阁木床" if level==1 else "拔步床",loft,Vector2(32,40)))
	items.append(_furnishing("hall_rug","rug","万物行迎宾毯",hall,Vector2(hall.size.x*.5-32,hall.size.y-90)))
	items.append(_furnishing("hall_lamp","lamp","柜前纸灯",hall,Vector2(21,47)))
	items.append(_furnishing("hall_plant","plant","门边盆景",hall,Vector2(hall.size.x-48,hall.size.y-65)))
	items.append(_furnishing("loft_bench","bench","后阁旧书桌",loft,Vector2(134,46 if level==1 else 132)))
	if level>=3:
		items.append(_furnishing("gallery_lamp","lamp","水族廊灯",water,Vector2(32,64)))
		items.append(_furnishing("honor_rug","rug","山海纹织毯",room_at(data,"honor"),Vector2(88,219)))
		items.append(_furnishing("yard_nest","nest","小院云绒窝",garden,Vector2(54,92)))
	if level==4:
		items.append(_furnishing("telescope","scope","观星露台 · 铜望镜",room_at(data,"honor"),Vector2(192,208)))
	if level>=2:
		items.append(_furnishing("tea","tea","起居茶案",loft,Vector2(120,72)))
		items.append(_furnishing("work","work","切玉与鉴宝工坊",pantry,Vector2(136,48 if level==2 else 160)))
	if level>=3:
		var honor = room_at(data,"honor")
		items.append(_furnishing("honor","honor","山海战利品墙",honor,Vector2(32,48)))
		items.append(_furnishing("arms","rack","五系兵器架",honor,Vector2(48,156)))
		items.append(_furnishing("dummy","dummy","院中试刀木桩",garden,Vector2(222,176)))
	if data.home_layout.get("feeder",false):
		items.append(_furnishing("feeder","feeder","木匠自动投食器",water,Vector2(32,144 if level>=3 else 160)))
	if data.tanks.is_empty():
		items.append(_furnishing("starter","tank","祖传角缸",water,Vector2(water.size.x-104,40)))
	for i in data.tanks.size():
		var tank: Dictionary = data.tanks[i]
		var giant = tank.water=="mixed"
		if data.home_layout.objects.get(tank.uid,[]).size()>3 and data.home_layout.objects[tank.uid][3]: continue
		var offset = Vector2((water.size.x-320)*.5,48) if giant else Vector2(water.size.x-104-i%4*80,(176 if level>=3 else 44)+floori(i/4.0)*64)
		var name = "全景生态深水巨缸" if giant else ("%02d 号%s" % [i+1,"淡水缸" if tank.water=="fresh" else "海水缸"])
		items.append(_furnishing(tank.uid,"panorama" if giant else "tank",name,water,offset,tank))
	for i in data.decor.size():
		var decor: Dictionary = data.decor[i]
		var form = str(decor.get("form","rug" if decor.get("id","")=="rug" else "relic"))
		var zone = garden if form in ["nest","plant"] else (loft if form in ["rug","tea","bed","lamp","hearth"] else hall)
		items.append(_furnishing(decor.uid,form,decor.name,zone,Vector2(24+i%5*72,72+floori(i/5.0)*50),decor))
	var display: Dictionary = data.get("showcase",{})
	var capacity = ShowcaseSystem.capacity_for(data)
	for i in capacity:
		var content: Dictionary = display.slots[i].item if i<display.get("slots",[]).size() else {}
		var wide = 5 if level>=2 else 4
		var offset = Vector2(hall.size.x*.5-wide*29+i%wide*58,44+floori(i/float(wide))*56)
		items.append(_furnishing("show:%d"%i,"show","展台 %02d"%(i+1),hall,offset,content))
	return _fit(data,items)

static func dimensions(form: String, turn: int) -> Vector2:
	var span: Vector2 = SIZES.get(form,Vector2(32,32))
	if turn%2 == 1 and form not in ["panorama","honor","rack"]: return Vector2(span.y,span.x)
	return span

static func _fit(data: Dictionary, items: Array) -> Array:
	var placed = []
	var outer = floor_bounds(data)
	var blocks = walls(data)
	var visits = passages(data)
	for entry in items:
		var stored: Array = data.home_layout.objects.get(entry.uid,[])
		entry.turn = int(stored[2]) if stored.size()>=3 else 0
		var size = dimensions(entry.form,entry.turn)
		var at = Vector2(stored[0],stored[1])*CELL if stored.size()>=3 else (Vector2(entry.at)/CELL).round()*CELL
		var rect = Rect2(at,size)
		if not fits(outer,blocks,visits,placed,entry,rect):
			rect = _first_free(entry,size,placed,outer,blocks,visits)
		if rect.size==Vector2.ZERO: continue
		entry.box = rect
		entry.at = rect.position
		placed.append(entry)
	return placed

static func _first_free(entry: Dictionary, size: Vector2, placed: Array, outer: Rect2, blocks: Array, visits: Array) -> Rect2:
	var zone: Rect2 = entry.zone
	for rect in [zone.grow(-14),outer]:
		for y in range(ceili(rect.position.y/CELL)*CELL,int(rect.end.y-size.y)+1,CELL):
			for x in range(ceili(rect.position.x/CELL)*CELL,int(rect.end.x-size.x)+1,CELL):
				var box = Rect2(Vector2(x,y),size)
				if fits(outer,blocks,visits,placed,entry,box): return box
	return Rect2()

static func fits(outer: Rect2, blocks: Array, visits: Array, placed: Array, entry: Dictionary, box: Rect2) -> bool:
	if not outer.encloses(box) or blocks.any(func(wall): return wall.grow(9).intersects(box)): return false
	if not entry.solid: return true
	if visits.any(func(site): return box.grow(19).has_point(site.door)): return false
	for other in placed:
		if other.uid!=entry.uid and other.solid and other.box.grow(6).intersects(box): return false
	return true

static func access(entry: Dictionary) -> Vector2:
	return Vector2(entry.box.get_center().x,entry.box.end.y+11)
