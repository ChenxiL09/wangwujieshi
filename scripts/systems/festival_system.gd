class_name FestivalSystem
extends RefCounted

const EVENTS = {"auction":["临川奇珍拍卖会",7,1080,"civic"],"feast":["春来山海珍馐节",10,1020,"market"],
	"contest":["临川斗鱼与珍兽品鉴会",15,540,"civic"],"lantern":["花灯夜市大集",30,1140,"harbor"]}
const THEMES = ["深海鲜鱼夜","霜岭菌菇夜","山野珍味夜"]
const MARKET_GOODS = {
	"seeds":["西域异种 · 极光冰莲 ×3",49000], "crate":["异国古玩盲匣",76000], "lamp":["远洋莲花灯",92000],
	"skin":["朱雀夜纹 · 兵器外观",105000]}
var state: Dictionary
var life: LifeSystem
var data: Dictionary:
	get: return state.festival

func _init(shared: Dictionary, living: LifeSystem) -> void:
	state = shared
	life = living
	state.merge({"festival":{}})
	data.merge({"contest":{},"bought":{},"bid_day":0,"offer_day":0,"traffic_until":0})

static func scheduled(id: String, day: int) -> bool:
	return day > 0 and day % int(EVENTS[id][1]) == 0

static func open_now(shared: Dictionary, id: String) -> bool:
	return scheduled(id,int(shared.day)) and float(shared.life.minute) >= EVENTS[id][2] and shared.phase == "operate"

static func feast_theme(day: int) -> int:
	return posmod(floori(day/10.0)-1,THEMES.size())

static func featured(item: Dictionary, day: int) -> bool:
	if not scheduled("feast",day): return false
	match feast_theme(day):
		0: return item.get("water","") == "salt" or item.get("origin","") == "sea"
		1: return item.get("species","") in ["frost_bloom","snowberry","ice_cabbage","aurora_lotus"] or item.name.contains("竹荪")
		_: return item.kind == "ingredient" or item.get("rarity",0) >= 3

func upcoming() -> Array:
	var entries: Array = []
	for days in range(4):
		var day = int(state.day)+days
		for id in EVENTS:
			if scheduled(id,day): entries.append({"id":id,"day":day,"in_days":days})
	return entries

func entrants() -> Array:
	var entries: Array = []
	for pet in life.data.pets: entries.append(_entry(pet, pet.get("nickname",pet.name), "pet"))
	for tank in life.data.tanks:
		for fish in tank.fish: entries.append(_entry(fish,fish.name,"fish"))
	for animal in state.ranch.animals:
		var name = LifeCatalog.find("livestock",animal.species).get("name","牧场伙伴")
		entries.append(_entry(animal,name,"stock"))
	return entries

func _entry(item: Dictionary, name: String, kind: String) -> Dictionary:
	var variant = {"星辉":27,"白化":15,"樱粉":20}.get(item.get("variant",""),0)
	var base = maxf(1,LifeCatalog.find("fish",item.get("species","")).get("length",1)) if kind == "fish" else 1.0
	var size = clampf(float(item.get("size",1))/base,.4,2.7)
	var score = roundi(20 + size*16 + variant + int(item.get("bond",0))*.35 + int(item.get("rarity",1))*3)
	if int(item.get("bond",0))>=100: score += 28
	return {"id":item.uid,"name":name,"score":score,"variant":item.get("variant","原色")}

func enter_contest(uid: String) -> String:
	if not open_now(state,"contest"): return "品鉴会尚未开场。"
	if int(data.contest.get("day",0)) == int(state.day): return "今天已经参展。"
	var entries = entrants().filter(func(animal): return animal.id == uid)
	if entries.is_empty(): return "找不到可以参展的伙伴。"
	var one: Dictionary = entries[0]
	var rival = 53 + posmod(int(state.seed)+int(state.day)*13,14)
	var won: bool = one.score >= rival
	var err = life.tx.commit("临川珍兽品鉴_"+one.name,73000 if won else 12500,0)
	if not err.is_empty(): return err
	data.contest = {"day":int(state.day),"name":one.name,"score":one.score,"rival":rival,"won":won}
	state.reputation += 14 if won else 3
	if won:
		data.traffic_until = int(state.day)+6
		life.data.warehouse.append({"uid":life.uid("contest"),"kind":"crafted","name":one.name+"的品鉴金匾","shape":"treasure","slot":"decor","value":54000,"rarity":5})
	return ""

func special_lot() -> Dictionary:
	var names = ["典藏宝船图","星辉虎崽蛋","星陨黑皮原石"]
	var option = posmod(floori(state.day/7.0)+int(state.seed),names.size())
	return {"title":names[option],"price":145000+option*26000,"option":option}

func bid_special() -> String:
	if not open_now(state,"auction") or int(data.bid_day) == int(state.day): return "孤品已落槌或今晚尚未开拍。"
	var lot = special_lot()
	var err = life.pay("奇珍拍卖会_购入"+lot.title,int(lot.price))
	if not err.is_empty(): return err
	match int(lot.option):
		0: life.data.warehouse.append({"uid":life.uid("plan"),"name":lot.title,"kind":"treasure","species":"rare_sea_chart","origin":"sea",
			"shape":"treasure","slot":"decor","value":195000,"rarity":5})
		1: life.data.warehouse.append({"uid":life.uid("egg"),"kind":"cub","species":"tiger","name":lot.title,"variant":"星辉","shape":"cat",
			"value":275000,"rarity":5,"trait":"亲和","effect":"capture","bonus":.03,"size":1.0})
		2: life.data.warehouse.append({"id":life.uid("festival_jade"),"kind":"jade","name":lot.title,"value":230000,"price":145000,"cost":int(lot.price),
			"weight":14,"cut":false,"clues":["皮黑如墨，透出淡紫星点"],"inspection":"","rarity":5,
			"hidden":{"quality":5,"clarity":5,"cracks":0,"color":5}})
	data.bid_day = int(state.day)
	return ""

func buy_night_import(id: String) -> String:
	if not MARKET_GOODS.has(id) or not open_now(state,"lantern") or int(data.bought.get(id,0)) == int(state.day): return "这件货品今晚已售罄。"
	if id == "skin" and data.bought.has(id): return "朱雀夜纹已经收录。"
	var info: Array = MARKET_GOODS[id]
	var err = life.pay("花灯夜市_"+info[0],info[1])
	if not err.is_empty(): return err
	if id == "seeds":
		state.farm.seeds["aurora_lotus"] = state.farm.seeds.get("aurora_lotus",0)+3
	elif id == "skin":
		life.data.combat["lantern_dye"] = true
	else:
		life.data.warehouse.append({"uid":life.uid("moon_booth"),"kind":"antique_relic" if id == "crate" else "crafted","name":info[0],
			"origin":"sea","value":roundi(info[1]*1.40),"rarity":4,"slot":"decor","shape":"treasure"})
	data.bought[id] = int(state.day)
	return ""
