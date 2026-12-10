class_name EstateSystem
extends RefCounted

const TANK_SCAPES = ["水草", "珊瑚", "沉船", "夜光石"]
const THEMES = {"wood":"青砖木韵","bamboo":"竹影禅意","coral":"珊瑚水榭","frost":"霜雪琉璃","gilt":"楼兰鎏金","astral":"星渊夜幕"}
const SETS = {
	"hunt": ["山林猎庄",["skin_rug"],["antler","trophy"],["arms_rack"],["fireplace"]],
	"sea": ["沧海藏珍",["ship_wheel"],["coral_screen"],["panorama"],["compass","map"]],
	"curio": ["雅室鉴宝",["curio_cabinet"],["jade_desk"],["jade_bonsai"],["vase","relic_mermaid_eye"]],
	"warm": ["暖意归巢",["tea_table"],["flower_rack"],["pet_nest","climbing_tree"],["paper_lamp"]]
}
const DREAMS = {"jade":"梦见翠玉生辉 · 今日原石极品率提高","wind":"梦见潮平风顺 · 今日航速 +20%","vigor":"梦见竹林晨跑 · 今日精力上限 +15"}
const LEGACY_RENT = {"room":56000,"cottage":126000,"manor":350000}

var living: WeakRef
var life: LifeSystem:
	get: return living.get_ref()
var state: Dictionary:
	get: return life.state
var data: Dictionary:
	get: return life.data.home_layout

func _init(owner: LifeSystem) -> void:
	living = weakref(owner)
	_migrate()
	data.merge({"theme":"wood","objects":{},"companion_pet_uid":"","museum_open":false,"museum_since":0,"visitors":{},"honors":{},
		"gifts":[],"guest":{},"feeder":false,"feed_stock":0,"bed_day":0,"dream":"","tea_day":0,"parries":0,"sets":[]})

func _migrate() -> void:
	if life.data.home_layout.get("version",0) == 1: return
	var old_house: String = life.data.house
	var former: Dictionary = life.data.home_layout.get(old_house,{})
	var refund_days = clampi(int(life.data.paid_until)-int(state.day)+int(state.phase=="operate"),0,7)
	var refund = roundi(LEGACY_RENT.get(old_house,0)*refund_days/7.0)
	var new_house = old_house if old_house in ["cottage","manor","garden"] else "ancestral"
	if refund > 0: life.tx.commit("宅邸改制 · 退还余期租金",refund,0,{},{"days":refund_days},true)
	life.data.house = new_house
	life.data.paid_until = 0
	life.data.positions.erase("home")
	var migrated = {}
	var shift = Vector2.ZERO
	if old_house == "cottage": shift = Vector2(336,170)
	elif old_house == "manor": shift = Vector2(836,188)
	for uid in former:
		var pos = former[uid]
		if pos is Array and pos.size() >= 2:
			var grid = Vector2i(((Vector2(pos[0],pos[1])+shift)/16.0).round())
			migrated[uid] = [grid.x,grid.y,0]
	life.data.home_layout = {"version":1,"objects":migrated,"museum_open":bool(life.data.get("exhibit",false)) and new_house in ["garden","manor"]}
	life.data.erase("exhibit")

func tier() -> int:
	return int(life.house().get("tier",1))

func upgrade_error(id: String) -> String:
	var house = LifeCatalog.find("houses",id)
	if house.is_empty(): return "没有这套宅邸。"
	if int(house.tier) <= tier(): return "这一级宅邸已永久买断。"
	if int(house.tier) != tier()+1: return "先修好前一进宅院。"
	for material in house.materials:
		if int(life.data.materials.get(material,0)) < int(house.materials[material]):
			return "%s不足 · 需要 %d" % [LifeCatalog.materials()[material].name,house.materials[material]]
	return life.guard(0,house.price)

func upgrade(id: String) -> String:
	var err = upgrade_error(id)
	if not err.is_empty(): return err
	var house = LifeCatalog.find("houses",id)
	err = life.pay("买断扩建 · "+house.name,house.price)
	if not err.is_empty(): return err
	for material in house.materials: life.data.materials[material] -= int(house.materials[material])
	life.data.house = id
	life.data.positions.erase("home")
	refresh_sets()
	return ""

func theme_available(id: String) -> bool:
	if id == "wood": return true
	var marks: Dictionary = life.data.get("unique_rewards",{})
	match id:
		"bamboo": return marks.has("mark:wild") or life.data.revival_bundles.get("forest",{}).get("complete",false)
		"coral": return state.get("voyage",{}).get("sea_marks",{}).has("reef")
		"frost": return marks.has("mark:snow")
		"gilt": return marks.has("mark:desert")
		"astral": return state.get("voyage",{}).get("sea_marks",{}).has("star") or state.get("festival",{}).get("bought",{}).has("skin")
	return false

func decorate(id: String) -> String:
	if tier() < 2 or not theme_available(id): return "这套墙纸和地板尚未解锁。"
	data.theme = id
	return ""

func refresh_sets() -> void:
	data.sets = check_fengshui_sets()

func check_fengshui_sets() -> Array:
	var pieces = []
	for item in life.data.decor:
		pieces.append(item.get("species",item.get("id","")))
	var honors = life.data.get("unique_rewards",{})
	if tier() >= 3 and (honors.keys().any(func(key): return str(key).begins_with("mark:")) or not data.honors.is_empty()): pieces.append("trophy")
	if life.data.tanks.any(func(tank): return tank.get("water","")=="mixed" and not stowed(tank.uid)): pieces.append("panorama")
	var matches = []
	for key in SETS:
		if SETS[key].slice(1).all(func(group): return group.any(func(id): return id in pieces)): matches.append(key)
	return matches

func has_set(id: String) -> bool:
	return id in data.sets

func energy_cap() -> float:
	return 100.0 + (25 if data.tea_day == state.day else 0) + (15 if data.dream == "vigor" else 0) + (20 if has_set("hunt") else 0)

func brew() -> String:
	if tier() < 2: return "先修缮起居茶室。"
	if data.tea_day == state.day: return "今天已经泡过早茶。"
	var crops: Dictionary = state.farm.outputs
	var crop = "woodherb" if crops.get("woodherb",0)>0 else "lotus"
	if crops.get(crop,0) <= 0: return "茶案需要一份金露草或粉荷脆藕。"
	var err = life.guard()
	if not err.is_empty(): return err
	crops[crop] -= 1
	data.tea_day = state.day
	life.data.energy = minf(energy_cap(),life.data.energy+25)
	return ""

func stowed(uid: String) -> bool:
	return bool(data.objects.get(uid,[]).size()>3 and data.objects[uid][3])

func place_furniture_at(uid: String, grid: Vector2i, turn: int, stored: bool = false) -> void:
	data.objects[uid] = [grid.x,grid.y,posmod(turn,4),stored]
	refresh_sets()

func starter_tank() -> String:
	if not life.data.tanks.is_empty(): return "角缸已经摆好。"
	life.data.aquarium = true
	life.data.tanks.append({"uid":life.uid("tank"),"water":"fresh","capacity":3,"fish":[],"food":80})
	return ""

func panorama_error() -> String:
	if tier() < 3: return "临水园林别院才有水族长廊。"
	if not life.data.get("unique_rewards",{}).has("aquarium_recipe"): return "前往芦湾湿地讨伐覆舟巨鳌，取得深水巨缸图。"
	if life.data.tanks.any(func(tank): return tank.water=="mixed"): return "全景展缸已经落成。"
	if life.data.materials.wood < 12 or life.data.materials.glimmer < 3: return "需要原木 12 与萤晶矿 3。"
	return life.guard(0,68000)

func build_panorama() -> String:
	var err = panorama_error()
	if not err.is_empty(): return err
	err = life.pay("全景生态深水巨缸",68000)
	if not err.is_empty(): return err
	life.data.materials.wood -= 12
	life.data.materials.glimmer -= 3
	life.data.aquarium = true
	life.data.tanks.append({"uid":life.uid("panorama"),"water":"mixed","capacity":12,"fish":[],"food":100,"scape":0})
	refresh_sets()
	return ""

static func aquarium_synergies(tank: Dictionary) -> Array:
	var species = tank.fish.map(func(fish): return fish.species)
	var buffs = []
	if "dragonfish" in species and "leviathan" in species: buffs.append("dragons")
	if ["jelly","glass","abyss"].all(func(id): return id in species): buffs.append("stars")
	if "pearl_clam" in species and "nautilus" in species: buffs.append("pearls")
	return buffs

func take_pearl(index: int) -> String:
	if index < 0 or index >= life.data.tanks.size(): return "找不到展缸。"
	var tank: Dictionary = life.data.tanks[index]
	if not tank.get("pearl_ready",false) or life.data.bag.size()>=60: return "缸底尚无明珠，或行囊已满。"
	tank.pearl_ready = false
	life.data.bag.append({"uid":life.uid("pearl"),"kind":"treasure","origin":"sea","slot":"decor","shape":"treasure","species":"abyss_pearl","name":"深海夜明珠","rarity":5,"value":96000,"effect":"fish","bonus":.045})
	return ""

func fit_feeder() -> String:
	if tier() < 2 or (not life.data.revival_bundles.get("forge",{}).get("complete",false) and not life.data.revival_bundles.get("farm",{}).get("complete",false)):
		return "良田牧歌或巧匠神兵复兴后，木匠可装自动投食器。"
	if data.feeder: return "木匠投食器已经装好。"
	var err = life.pay("木匠自动投食器",55000)
	if err.is_empty(): data.feeder = true
	return err

func refill_feeder() -> String:
	if not data.feeder: return "先安装木匠自动投食器。"
	var count = mini(20-int(data.feed_stock),int(life.data.supplies.feed))
	if count <= 0: return "投食器已经装满，或行囊没有饲料。"
	life.data.supplies.feed -= count
	data.feed_stock += count
	return ""

func companion(required: int = 50) -> Dictionary:
	for pet in life.data.pets:
		if pet.get("uid","")==data.companion_pet_uid and int(pet.get("bond",0))>=required:
			return pet
	return {}

func set_companion(index: int) -> String:
	if index == -1:
		data.companion_pet_uid = ""
		return ""
	if index < 0 or index >= life.data.pets.size() or int(life.data.pets[index].bond)<50: return "亲密达到 50 才能随行。"
	data.companion_pet_uid = life.data.pets[index].uid
	return ""

static func talent(pet: Dictionary) -> String:
	match pet.get("species",""):
		"tiger","snow_leopard","dragon","trex","griffin","snow_wolf": return "fight"
		"otter","penguin","capybara","axolotl","frog","crab": return "fish"
		"": return ""
	return "find"

func active_talent() -> String:
	var pet = companion(75)
	return talent(pet) if int(pet.get("hunger",0))>=30 else ""

func pet_interact(index: int) -> String:
	if index < 0 or index >= life.data.pets.size(): return "小家伙跑开了。"
	var pet: Dictionary = life.data.pets[index]
	if int(pet.get("pet_day",0))==int(state.day): return "它满足地蹭了蹭你。"
	var err = life.guard()
	if not err.is_empty(): return err
	pet.pet_day = state.day
	pet.bond = mini(100,int(pet.bond)+(16 if has_set("warm") else 8))
	return ""

func feed_pet_food(index: int, source: String, item_index: int = -1) -> String:
	if index < 0 or index >= life.data.pets.size(): return "小家伙跑开了。"
	var err = life.guard()
	if not err.is_empty(): return err
	var pet: Dictionary = life.data.pets[index]
	if source == "milk":
		if state.farm.outputs.get("milk",0)<=0: return "农庄仓里没有鲜奶。"
		state.farm.outputs.milk -= 1
	elif item_index < 0 or item_index >= life.data.bag.size() or life.data.bag[item_index].kind not in ["fruit","fish"]:
		return "选择一份野果或鲜鱼。"
	else:
		life.data.bag.remove_at(item_index)
	pet.hunger = mini(100,int(pet.hunger)+35)
	pet.bond = mini(100,int(pet.bond)+(10 if has_set("warm") else 5))
	return ""

func gift_roll(pet: Dictionary, salt: String = "") -> int:
	return posmod(hash([int(state.seed),int(state.day),str(pet.get("uid","")),salt]),100)

func take_gift() -> String:
	if data.gifts.is_empty(): return "床边没有东西。"
	var item: Dictionary = data.gifts[0]
	match item.kind:
		"coins":
			var err = life.tx.commit("床边 · 宠物礼物",int(item.value),0)
			if not err.is_empty(): return err
		"seed": state.farm.seeds.carrot = int(state.farm.seeds.get("carrot",0))+1
		"material": life.data.materials.glimmer += 1
		_:
			if life.data.bag.size()>=60: return "行囊已经满了。"
			life.data.bag.append(item)
	data.gifts.pop_front()
	return ""

func prepare_sleep() -> void:
	data.bed_day = state.day

func new_day() -> void:
	data.parries = 0
	data.dream = ""
	if int(data.bed_day) > 0 and int(data.bed_day)+1 == int(state.day):
		var draw = gift_roll({"uid":"bed"},"dream")
		var comfort = 40+tier()*8+life.data.decor.size()*3
		if has_set("warm") or draw < comfort:
			data.dream = DREAMS.keys()[posmod(hash([state.seed,state.day,"dream reward"]),DREAMS.size())]
			life.data.notice += " " + DREAMS[data.dream] + ("，暖意归巢使效果再提高。" if has_set("warm") else "。")
	life.data.energy = energy_cap()
	_roll_pet_gifts()

func _roll_pet_gifts() -> void:
	if not data.gifts.is_empty(): return
	for pet in life.data.pets:
		if int(pet.get("bond",0))<25 or int(pet.get("hunger",0))<30 or gift_roll(pet)>39: continue
		var kinds = ["coins","seed","material","treasure"]
		var kind = kinds[gift_roll(pet,"type")%kinds.size()]
		data.gifts.append({"uid":life.uid("pet_find"),"kind":kind,"species":"shell","name":{"coins":"宠物衔来的铜钱","seed":"沾泥的野生种子","material":"萤晶碎片","treasure":"拾来的星纹贝壳"}[kind],
			"value":2800,"rarity":3,"shape":"treasure","slot":"decor"})
		break
	var bonded = life.data.pets.filter(func(p): return int(p.get("bond",0))==100 and int(p.get("hunger",0))>=50)
	if bonded.size()>=2 and gift_roll(bonded[0],"egg")<4:
		var egg: Dictionary = bonded[0].duplicate(true)
		egg.merge({"uid":life.uid("pet_egg"),"name":egg.name+"幼崽蛋","kind":"cub","bond":0,"hunger":80,"nickname":"","variant":"星辉" if gift_roll(egg,"variant")<32 else "樱粉","pet_day":0},true)
		data.gifts.append(egg)

func settle_care() -> void:
	for pet in life.data.pets:
		if data.feed_stock > 0 and int(pet.get("hunger",80)) <= 80:
			data.feed_stock -= 1
			pet.hunger = 100
		pet.hunger = maxi(0,int(pet.get("hunger",80))-18)
	for tank in life.data.tanks:
		if not stowed(tank.uid): _grow_tank(tank)

func _grow_tank(tank: Dictionary) -> void:
	if data.feed_stock > 0 and int(tank.food)<100 and not tank.fish.is_empty():
		data.feed_stock -= 1
		tank.food = 100
	tank.full_days = int(tank.get("full_days",0))+1 if int(tank.food) >= 100 else 0
	tank.food = maxi(0,int(tank.food)-15)
	if tank.food <= 0: return
	var buffs = aquarium_synergies(tank)
	var rate = .05 if "dragons" in buffs else .025
	for fish in tank.fish:
		var base = maxf(1.0,float(fish.get("base_size",fish.size)))
		fish.size = minf(base*1.5,float(fish.size)+base*rate)
		fish.value = roundi(float(fish.get("base_value",fish.value))*fish.size/base)
		if life.data.collections.fish.has(fish.species):
			var collection: Dictionary = life.data.collections.fish[fish.species]
			collection.best_size = maxf(collection.best_size,fish.size)
	if "pearls" in buffs:
		tank.pearl_cycle = int(tank.get("pearl_cycle",0))+1
		if tank.pearl_cycle>=3: tank.pearl_ready = true; tank.pearl_cycle = 0
	else: tank.pearl_cycle = 0
	_try_breed(tank)

func _try_breed(tank: Dictionary) -> void:
	if tank.full_days<5 or tank.fish.size()>=int(tank.capacity) or gift_roll(tank,"breed")>=45: return
	var breeders = tank.fish.filter(func(f): return int(f.rarity)>=4 and float(f.size)>=float(f.get("base_size",f.size))*1.499)
	for parent in breeders:
		if breeders.filter(func(other): return other.species==parent.species).size()<2: continue
		var fry: Dictionary = parent.duplicate(true)
		var base = float(parent.get("base_size",parent.size))*1.12
		var variant = "星辉" if gift_roll(tank,"fry")<28 else "樱粉"
		fry.merge({"uid":life.uid("fry"),"size":base,"base_size":base,"variant":variant,"variant_factor":2.3 if variant=="星辉" else 1.55,
			"value":roundi(float(parent.get("base_value",parent.value))*1.2)},true)
		fry.base_value = fry.value
		tank.fish.append(fry)
		tank.full_days = 0
		life.record("fish",fry)
		return

func record_honor(key: String, seconds: float, quality: String) -> void:
	var prior: Dictionary = data.honors.get_or_add(key,{"first":int(state.day),"best":0.0,"grade":quality,"wins":0})
	if seconds > .05 and (float(prior.best)<=0 or seconds<prior.best):
		prior.best = seconds
		prior.grade = quality
	prior.wins += 1

func honor_seen(key: String) -> bool:
	if data.honors.has(key): return true
	var id = key.get_slice(":",1)
	if key.begins_with("land:"): return life.data.get("unique_rewards",{}).has("mark:"+id)
	return state.get("voyage",{}).get("sea_marks",{}).has(id)

func museum_specimens() -> Array:
	var exhibits: Array = life.data.decor.duplicate()
	for tank in life.data.tanks:
		if not stowed(tank.uid): exhibits.append_array(tank.fish)
	exhibits.append_array(life.data.pets.filter(func(p): return p.get("uid","") != data.companion_pet_uid or life.data.region=="home"))
	return exhibits

func museum_ready() -> bool:
	return tier()>=3 and (museum_specimens().size()>=3 or not data.honors.is_empty())

func toggle_museum() -> String:
	var err = life.guard()
	if not err.is_empty(): return err
	if not data.museum_open and not museum_ready(): return "三阶宅邸可试营业。准备至少三件展品或一面领主印记。"
	data.museum_open = not data.museum_open
	if data.museum_open: data.museum_since = int(state.day)+int(life.data.minute>=990)
	return ""

func settle_museum_tickets() -> void:
	if not data.museum_open or not museum_ready() or int(data.museum_since)>int(state.day) or int(data.visitors.get("day",0))==int(state.day): return
	var exhibits = museum_specimens()
	exhibits.sort_custom(func(a,b): return _rating(a)>_rating(b))
	var rating = exhibits.reduce(func(total,item): return total+_rating(item),0) + data.honors.size()*9
	var visitors = mini(55 if tier()==4 else 26,5+int(rating)/4)
	var stars = life.data.tanks.any(func(tank): return not stowed(tank.uid) and "stars" in aquarium_synergies(tank))
	var tickets = roundi(visitors*(1550 if tier()==4 else 1220)*(1.45 if stars else 1.0))
	if not life.tx.commit("私家万宝馆 · 日间门票",tickets,0,{},{"visitors":visitors},true).is_empty(): return
	life.data.exhibit_sales += tickets
	state.reputation += maxi(1,visitors/9)
	var favorite = exhibits[0].name if not exhibits.is_empty() else "领主战利品墙"
	data.visitors = {"day":state.day,"count":visitors,"cash":tickets,"favorite":favorite,"quote":"有位客人又折回来，把「"+favorite+"」临摹在了手账里。"}

func _rating(item: Dictionary) -> int:
	var growth = maxi(0,roundi((float(item.get("size",1))/maxf(1.0,float(item.get("base_size",item.get("size",1))))-1)*12))
	return int(item.get("rarity",2))*3 + (12 if item.get("variant","")=="星辉" else 0) + int(item.get("bond",0))/8 + int(item.get("value",0))/28000 + growth

func active_guest() -> Dictionary:
	if int(data.guest.get("day",0))==int(state.day): return data.guest if data.guest.get("leave",1440.0)>life.data.minute else {}
	if life.data.minute >= 565 and life.data.minute < 990: return {}
	var visitors = LifeCatalog.all("townfolk").filter(func(p): return CivicSystem.hearts_for(state,p.id)>=3)
	if visitors.is_empty() or gift_roll({"uid":"neighbor"},"visit")>=45: return {}
	var guest: Dictionary = visitors[gift_roll({"uid":"letter"})%visitors.size()]
	data.guest = {"day":state.day,"id":guest.id,"name":guest.name,"sprite":guest.sprite,"gave":false,"leave":float(life.data.minute)+150.0}
	return data.guest

func greet_guest() -> String:
	var guest = active_guest()
	if guest.is_empty(): return "客人已经回去了。"
	if not guest.gave:
		guest.gave = true
		if guest.id=="captain": FuturesSystem.move_tomorrow(state,"sea_relic",.015)
		elif guest.id in ["lao_zhou","carpenter"]: life.data.materials.wood += 3
		else: state.farm.seeds.carrot = int(state.farm.seeds.get("carrot",0))+2
	var exhibits = museum_specimens()
	var favorite = exhibits[0].name if not exhibits.is_empty() else ("战利品墙" if tier()>=3 else "老铺的木窗")
	return "「这件%s值得我再绕一趟。给你留了点路上的东西。」" % favorite

func _craft_source(spec: Dictionary) -> int:
	if spec.source.is_empty() or spec.source=="plant": return -1
	for i in range(life.data.bag.size()):
		var item: Dictionary = life.data.bag[i]
		match spec.source:
			"fur","fang":
				if item.kind=="trophy" and item.get("part","")==spec.source and item.get("quality","") in ["完整","完美","绝世"]: return i
			"sea":
				if item.get("origin","")=="sea" and item.kind in ["treasure","antique_relic","sea_material"]: return i
			"jade":
				if item.kind=="jade_scrap": return i
	return -2

func craft_error(spec: Dictionary) -> String:
	if spec.is_empty() or tier()<int(spec.tier): return "宅邸空间尚未达到配方要求。"
	if life.data.bag.size()>=60: return "行囊已满。"
	if life.data.materials.wood<spec.wood or life.data.materials.ore<spec.ore: return "原木或铁矿不足。"
	if _craft_source(spec)==-2 or (spec.source=="plant" and state.farm.outputs.get("woodherb",0)<1): return "缺少配方所需的特产。"
	return life.guard()

func craft(spec: Dictionary) -> String:
	var err = craft_error(spec)
	if not err.is_empty(): return err
	life.data.materials.wood -= int(spec.wood)
	life.data.materials.ore -= int(spec.ore)
	var ingredient = _craft_source(spec)
	if ingredient>=0: life.data.bag.remove_at(ingredient)
	if spec.source=="plant": state.farm.outputs.woodherb -= 1
	life.data.bag.append({"uid":life.uid("furnishing"),"species":spec.id,"name":spec.name,"form":spec.form,"kind":"crafted","slot":"decor",
		"rarity":int(spec.tier),"shape":"treasure","value":int(spec.wood)*2000+int(spec.ore)*2400+int(spec.tier)*7500})
	return ""
