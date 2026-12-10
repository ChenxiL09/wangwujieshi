class_name LifeSystem
extends RefCounted

var state: Dictionary
var tx: TransactionService
var data: Dictionary:
	get: return state.life

func _init(shared: Dictionary, transactions: TransactionService) -> void:
	state = shared
	tx = transactions
	var defaults = {"version": 4, "owns_shop":true, "free_mode": false, "unlocked_systems":[], "unlock_gifts":[], "night_market":{}, "revival_bundles":{}, "hunger": 80.0, "health": 100.0, "energy": 100.0, "sick": false,
		"minute": 480.0, "region": "market", "positions": {}, "house": "ancestral", "paid_until": 0,
		"pets": [], "tanks": [], "aquarium": false, "decor": [], "equipment": {}, "bag": [],
		"materials": {"wood": 0, "ore": 0, "glimmer": 0, "astral": 0}, "supplies": {"trap1": 0, "trap2": 0, "trap3": 0, "bait": 0, "feed": 0, "medicine":0},
		"tools": {}, "boat": "", "route": "coast", "encounters": [], "resource_uses": {}, "spawn_day": 0, "serial": 0,
		"campfires": {}, "shortcuts": {}, "warehouse": [], "combat": {"expedition_bag": []},
		"habitats_version": 0, "wild_time": 0.0, "respawn_at": {}, "rotation_at": {}, "last_fishing": {}, "guide_step": 0, "seed_patches": {},
		"collections": {"animals": {}, "fish": {}, "treasures": {}}, "daily_done": 0, "notice": "", "selected": "",
		"casino": {"chips": 0, "bought": 0, "redeemed": 0, "round": {}, "history": ""}}
	if not state.has("life"):
		state.life = defaults.duplicate(true)
	else:
		for key in defaults:
			if not data.has(key):
				data[key] = defaults[key].duplicate(true) if defaults[key] is Array or defaults[key] is Dictionary else defaults[key]
			elif data[key] is Dictionary and defaults[key] is Dictionary: data[key].merge(defaults[key])
	if not state.has("format_version") and data.unlocked_systems.is_empty(): data.free_mode=true
	data.night_market.merge({"slots":[],"settled":0,"report":"","revenue":0})
	unlock_for_day()
	# Old save dictionaries need no destructive rewrite or reset.
	data.collections.merge({"plants": {}, "livestock": {}})
	if int(data.habitats_version) < 3:
		for region in HabitatPlan.REGIONS:
			var saved = data.positions.get(region, [])
			if saved.size() != 2 or not HabitatPlan.walkable(region, Vector2(saved[0], saved[1])):
				var p = HabitatPlan.spawn(region)
				data.positions[region] = [p.x, p.y]
		data.encounters.clear()
		data.respawn_at.clear()
		data.spawn_day = 0
		data.habitats_version = 3
	collect_legacy()

func collect_legacy() -> void:
	for item in state.inventory:
		if item.kind == "antique" and not data.collections.treasures.has(item.id) and not LifeCatalog.find("treasures", item.id).is_empty():
			record("treasures", {"species": item.id, "variant": "原色", "name": item.name})

func acquire_treasure(info: Dictionary) -> void:
	var item = info.duplicate(true)
	item["origin"] = data.region
	item.merge({"uid": uid("treasure"), "species": info.id, "kind": "treasure", "value": info.price,
		"variant": "原色", "slot": "relic"}, true)
	data.bag.append(item)
	record("treasures", item)

func record(category: String, item: Dictionary) -> void:
	var book: Dictionary = data.collections[category]
	var id = str(item.species)
	if not book.has(id):
		book[id] = {"count": 0, "variants": [], "best_size": 0.0, "first_day": state.day}
	book[id].count += 1
	var variant = str(item.get("variant", "原色"))
	if variant not in book[id].variants:
		book[id].variants.append(variant)
	book[id].best_size = maxf(book[id].best_size, item.get("size", 0))

func uid(prefix: String) -> String:
	data.serial += 1
	return "%s_%d" % [prefix, data.serial]

func guard(energy: float = 0, cost: int = 0) -> String:
	if state.phase != "operate": return "今天已结束，请先进入新的一天。"
	if cost > 0 and state.cash < cost: return "钱袋里的钱不够。"
	if data.energy < energy * (1.4 if data.sick else 1): return "精力不足，吃点东西或休息到明天。"
	return ""

func pay(reason: String, cost: int) -> String:
	var err = guard(0, cost)
	return err if not err.is_empty() else tx.commit(reason, -cost, 0)

func spend(energy: float, minutes: float) -> void:
	data.energy = maxf(0, data.energy - energy * (1.4 if data.sick else 1))
	advance(minutes)

func advance(minutes: float) -> void:
	if state.phase != "operate" or minutes <= 0: return
	data.minute += minutes
	data.hunger = maxf(0, data.hunger - minutes * 0.09)
	if data.hunger < 20:
		data.health = maxf(5, data.health - minutes * (0.12 if data.hunger > 0 else 0.3))
	if data.health < 50:
		data.sick = true

func eat(id: String) -> String:
	var food = LifeCatalog.find("foods", id)
	if food.is_empty(): return "没有这道菜。"
	var err = pay("饭店用餐_" + food.name, food.price)
	if not err.is_empty(): return err
	data.hunger = minf(100, data.hunger + food.hunger)
	data.energy = minf(100, data.energy + food.energy)
	data.health = minf(100, data.health + food.get("health", 0))
	advance(8)
	return ""

func eat_fruit(index: int) -> String:
	if index < 0 or index >= data.bag.size() or data.bag[index].kind != "fruit": return "请选择一个果实。"
	var err = guard()
	if not err.is_empty(): return err
	var fruit = data.bag[index]
	data.hunger = minf(100, data.hunger + fruit.nutrition)
	data.energy = minf(100, data.energy + fruit.nutrition * 0.4)
	data.health = minf(100,data.health+minf(8,fruit.nutrition*.4))
	data.bag.remove_at(index)
	return ""

func heal() -> String:
	var err = pay("医院治疗", treatment_price())
	if not err.is_empty(): return err
	data.health = 100.0
	data.sick = false
	return ""

func treatment_price() -> int:
	return 12000 if not data.sick else 35000

func dress_wounds() -> String:
	if data.health >= 100: return "你现在没有需要处理的伤。"
	var err = pay("杏林医院_包扎擦伤", 4500)
	if err.is_empty(): data.health = minf(100, data.health + 22)
	return err

func house() -> Dictionary:
	return LifeCatalog.find("houses", data.house if not data.house.is_empty() else "ancestral")

func rent(id: String) -> String:
	var next = LifeCatalog.find("houses", id)
	if next.is_empty(): return "没有这套房屋。"
	if data.pets.size() > next.pets or data.tanks.size() > next.tanks or data.decor.size() > next.decor:
		return "现有宠物、鱼缸或摆件超过这套房的容量，暂时不能搬入。"
	var err = pay("七日租约_" + next.name, next.price)
	if not err.is_empty(): return err
	data.paid_until = maxi(state.day - 1, data.paid_until) + 7 if data.house == id else state.day + 6
	data.house = id
	return ""

func buy_supply(id: String) -> String:
	var item = LifeCatalog.find("supplies", id)
	if item.is_empty(): return "商店没有这种物品。"
	var err = pay("购入_" + item.name, item.price)
	if not err.is_empty(): return err
	data.supplies[id] += int(item.get("quantity", 1))
	return ""

func buy_trail_pack() -> String:
	var err = pay("杂货铺_入林补给包", 7800)
	if err.is_empty():
		data.supplies.trap1 += 3
		data.supplies.bait += 5
	return err

func sell(index: int) -> String:
	if index < 0 or index >= data.bag.size(): return "物品已经不在行囊里。"
	var err = guard()
	if not err.is_empty(): return err
	var item = data.bag[index]
	err = tx.commit("杂货铺收购_" + item.name, roundi(item.value*(1.15 if data.revival_bundles.get("wild",{}).get("complete",false) else 1)), 0)
	if err.is_empty(): data.bag.remove_at(index)
	return err

func sell_material(id: String, amount: int) -> String:
	if not data.materials.has(id) or amount <= 0 or data.materials[id] < amount: return "材料数量不足。"
	var err = guard()
	if not err.is_empty(): return err
	var info = LifeCatalog.materials()[id]
	err = tx.commit("售出材料_" + info.name, roundi(info.price * amount*(1.15 if data.revival_bundles.get("wild",{}).get("complete",false) else 1)), 0)
	if err.is_empty(): data.materials[id] -= amount
	return err

func adopt(index: int) -> String:
	if house().is_empty(): return "先租一间房，才能安置宠物。"
	if data.pets.size() >= house().pets: return "这间房的宠物位已经满了。"
	if index < 0 or index >= data.bag.size() or data.bag[index].kind != "cub": return "请选择已捕获的幼崽。"
	var err = guard()
	if not err.is_empty(): return err
	var pet: Dictionary = data.bag[index].duplicate(true)
	pet["hunger"] = pet.get("hunger", 80)
	pet["bond"] = pet.get("bond", 0)
	pet["nickname"] = pet.get("nickname", pet.name)
	data.pets.append(pet)
	data.bag.remove_at(index)
	return ""

func feed_pet(index: int) -> String:
	if index < 0 or index >= data.pets.size(): return "请选择宠物。"
	if data.supplies.feed < 1: return "需要在杂货铺购买宠物与鱼粮。"
	var err = guard()
	if not err.is_empty(): return err
	data.supplies.feed -= 1
	data.pets[index].hunger = mini(100, data.pets[index].hunger + 45)
	data.pets[index].bond = mini(100, data.pets[index].bond + 5)
	return ""

func carry_pet(index: int) -> String:
	if index < 0 or index >= data.pets.size(): return "请选择宠物。"
	if data.bag.size() >= 60: return "行囊已经满了。"
	var err = guard()
	if not err.is_empty(): return err
	data.bag.append(data.pets[index])
	data.pets.remove_at(index)
	return ""

func retire_tank(index: int) -> String:
	if index < 0 or index >= data.tanks.size(): return "鱼缸不存在。"
	if not data.tanks[index].fish.is_empty(): return "先把鱼转回行囊，再移除空缸。"
	var err = guard()
	if not err.is_empty(): return err
	data.tanks.remove_at(index)
	return ""

func rename_pet(index: int, nickname: String) -> String:
	if index < 0 or index >= data.pets.size(): return "请选择宠物。"
	if nickname.strip_edges().is_empty() or nickname.length() > 12: return "昵称需要 1—12 个字。"
	var err = guard()
	if not err.is_empty(): return err
	data.pets[index].nickname = nickname.strip_edges()
	return ""

func build_aquarium() -> String:
	if house().is_empty(): return "先租房，再布置水族馆。"
	if data.aquarium: return "已经拥有家庭水族馆。"
	var err = pay("建造家庭水族馆", 60000)
	if err.is_empty(): data.aquarium = true
	return err

func buy_tank(water: String) -> String:
	if water not in ["fresh", "salt"]: return "鱼缸类型无效。"
	if not data.aquarium or house().is_empty(): return "先租房并建造家庭水族馆。"
	if data.tanks.size() >= house().tanks: return "房间已放不下更多鱼缸。"
	var err = pay("购买_" + ("淡水缸" if water == "fresh" else "海水缸"), 20000 if water == "fresh" else 50000)
	if err.is_empty(): data.tanks.append({"water": water, "capacity": 3, "fish": [], "food": 80})
	return err

func put_fish(index: int, tank_index: int) -> String:
	if house().is_empty(): return "请先续租房屋。"
	if index < 0 or index >= data.bag.size() or data.bag[index].kind != "fish": return "请选择行囊中的鱼。"
	if tank_index < 0 or tank_index >= data.tanks.size(): return "请选择鱼缸。"
	var fish = data.bag[index]
	var tank = data.tanks[tank_index]
	if fish.water != tank.water: return "海水鱼与淡水鱼不能混养，请换对应水质的鱼缸。"
	if tank.fish.size() >= tank.capacity: return "这个鱼缸已经满了。"
	var err = guard()
	if not err.is_empty(): return err
	tank.fish.append(fish.duplicate(true))
	data.bag.remove_at(index)
	return ""

func take_fish(tank_index: int, fish_index: int) -> String:
	if tank_index < 0 or tank_index >= data.tanks.size(): return "鱼缸不存在。"
	var tank = data.tanks[tank_index]
	if fish_index < 0 or fish_index >= tank.fish.size(): return "鱼不在缸里。"
	if data.bag.size() >= 60: return "行囊已满。"
	var err = guard()
	if not err.is_empty(): return err
	data.bag.append(tank.fish[fish_index])
	tank.fish.remove_at(fish_index)
	return ""

func feed_tank(index: int) -> String:
	if index < 0 or index >= data.tanks.size(): return "请选择鱼缸。"
	if data.supplies.feed < 1: return "鱼粮不足。"
	var err = guard()
	if not err.is_empty(): return err
	data.supplies.feed -= 1
	data.tanks[index].food = 100
	return ""

func bonus(effect: String) -> float:
	var result = 0.0
	for item in data.equipment.values() + (data.decor if not house().is_empty() else []):
		if item.get("effect", "") == effect: result += item.bonus
	for pet in data.pets if not house().is_empty() else []:
		if pet.hunger >= 30 and pet.get("effect", "") == effect: result += 0.025
	if effect=="water_yield": return minf(result,.2)
	return minf(result, 0.18) if effect != "rest" else minf(result, 12)

func place_item(index: int) -> String:
	if house().is_empty(): return "请先租房。"
	if index < 0 or index >= data.bag.size(): return "物品不存在。"
	var item = data.bag[index]
	if item.kind not in ["treasure", "crafted"]: return "这件物品不能摆放或佩戴。"
	var slot = item.get("slot", "relic")
	if slot == "decor" and data.decor.size() >= house().decor: return "摆件位置已满。"
	var err = guard()
	if not err.is_empty(): return err
	data.bag.remove_at(index)
	if slot == "decor": data.decor.append(item)
	else:
		if data.equipment.has(slot): data.bag.append(data.equipment[slot])
		data.equipment[slot] = item
	return ""

func take_decoration(index: int) -> String:
	if index < 0 or index >= data.decor.size(): return "摆件已经不在这里。"
	if data.bag.size() >= 60: return "行囊已满。"
	var err = guard()
	if not err.is_empty(): return err
	data.bag.append(data.decor[index])
	data.decor.remove_at(index)
	return ""

func unequip(slot: String) -> String:
	if not data.equipment.has(slot): return "这个位置没有佩饰。"
	if data.bag.size() >= 60: return "行囊已满。"
	var err = guard()
	if not err.is_empty(): return err
	data.bag.append(data.equipment[slot])
	data.equipment.erase(slot)
	return ""

func resale_value() -> int:
	var value = 0
	for item in data.bag + data.warehouse + data.pets + data.decor + data.equipment.values() + data.get("combat",{}).get("expedition_bag",[]): value += int(item.get("value", 0))
	for tank in data.tanks:
		for fish in tank.fish: value += int(fish.value)
	for id in data.materials: value += int(data.materials[id] * LifeCatalog.materials()[id].price)
	return value

func end_day() -> void:
	if data.daily_done == state.day: return
	data.daily_done = state.day
	data.notice = ""
	data.hunger = maxf(0, data.hunger - 12)
	var shelter = house()
	data.energy = 100 if not shelter.is_empty() else 75
	if not shelter.is_empty() and data.hunger >= 20:
		data.health = minf(100, data.health + shelter.rest + bonus("rest"))
	elif shelter.is_empty(): data.health = maxf(5, data.health - 6)
	if data.hunger < 20: data.health = maxf(5, data.health - 12)
	if data.health < 50: data.sick = true
	for pet in data.pets: pet.hunger = maxi(0, pet.hunger - 18)
	for tank in data.tanks:
		tank.food = maxi(0, tank.food - 15)
		if tank.food > 0:
			for fish in tank.fish:
				fish.size = minf(fish.base_size * 1.5, fish.size + fish.base_size * 0.025)
				fish.value = roundi(fish.base_value * fish.size / fish.base_size)
				if data.collections.fish.has(fish.species): data.collections.fish[fish.species].best_size = maxf(data.collections.fish[fish.species].best_size, fish.size)
	collect_legacy()

func new_day() -> void:
	data.minute = 480.0
	unlock_for_day()
	if data.house not in ["ancestral", ""] and not house().is_empty() and state.day > data.paid_until:
		var cost = int(house().price)
		if state.cash >= cost:
			tx.commit("七日自动续租_" + house().name, -cost, 0, {}, {}, true)
			data.paid_until = state.day + 6
			data.notice = "房屋已自动续租七天。"
		else:
			data.house = ""
			data.region = "market"
			data.notice = "租金不足，租约到期。宠物与鱼缸暂时寄存，重新租房后可以取回。"

func ordinary_saleable(item: Dictionary) -> bool:
	if item.get("boss", false) or item.get("variant", "原色") != "原色": return false
	if item.kind not in ["trophy", "fruit", "fish"]: return false
	if item.get("rarity", 1) > 1 or item.get("quality", "普通") not in ["破损", "普通"]: return false
	for order in state.get("civic", {}).get("active", []):
		if order.task == item.kind or order.task == item.get("species", ""): return false
	return true

func sell_ordinary() -> String:
	var err = guard()
	if not err.is_empty(): return err
	var kept = {}
	for i in range(data.bag.size() - 1, -1, -1):
		var item = data.bag[i]
		if not ordinary_saleable(item): continue
		if item.kind in ["fish", "fruit"] and not kept.has(item.kind):
			kept[item.kind] = true
			continue
		err = sell(i)
		if not err.is_empty(): return err
	return ""

func light_campfire(index: int) -> String:
	if data.region not in HabitatPlan.REGIONS or index not in [0, 1]: return "这里没有猎人篝火。"
	var key = str(data.region) + ":" + str(index)
	if not data.campfires.has(key): data.campfires[key] = {"day": state.day, "rest_day": 0}
	return ""

func campfire_action(index: int, action: String) -> String:
	var err = guard()
	if not err.is_empty(): return err
	err = light_campfire(index)
	if not err.is_empty(): return err
	var fire: Dictionary = data.campfires[str(data.region) + ":" + str(index)]
	if action == "rest":
		if fire.rest_day == state.day: return "今天已在这座营地休整。"
		data.health = minf(100, data.health + 35)
		data.energy = minf(100, data.energy + 30)
		fire.rest_day = state.day
	elif action == "send":
		data.warehouse.append_array(data.combat.expedition_bag)
		data.combat.expedition_bag.clear()
	return ""

func teleport_campfire(key: String) -> String:
	if data.get("bosses",{}).values().any(func(b): return b.get("active",false)): return "领主结界封锁，暂时无法传送。"
	if not data.campfires.has(key): return "先去点亮这座篝火。"
	var err = guard()
	if not err.is_empty(): return err
	var parts = key.split(":")
	if parts.size() != 2 or parts[0] not in HabitatPlan.REGIONS or int(parts[1]) not in [0, 1]: return "营地记录无效。"
	var p: Vector2 = HabitatPlan.CAMPFIRES[int(parts[1])] + Vector2(0, 35)
	data.region = parts[0]
	data.positions[parts[0]] = [p.x, p.y]
	return ""

func unlock_shortcut() -> String:
	if data.region not in HabitatPlan.REGIONS: return "这里没有近路机关。"
	var err = guard()
	if not err.is_empty(): return err
	var saved = data.positions.get(data.region, [1280, 1600])
	if Vector2(saved[0], saved[1]).distance_to(HabitatPlan.SHORTCUT) > 75 or saved[1] > 940: return "绕行支路抵达北侧机关后才能放下独木桥。"
	data.shortcuts[data.region] = true
	return ""

const UNLOCKS = {1:["showcase","smith","supplies","food","clinic","wild"],2:["ranch","fishing","night_market"],3:["jade","antique","wild_boss"],5:["civic","meadow","wetland","weapon_forge"],7:["harbor","snow","gobi"],8:["futures","desert","casino"]}

func unlock_for_day() -> void:
	for day in UNLOCKS:
		if state.day<day and not data.free_mode: continue
		for id in UNLOCKS[day]:
			if id not in data.unlocked_systems: data.unlocked_systems.append(id)
	if state.day>=2 and not data.unlock_gifts.any(func(day):return int(day)==2):
		data.supplies.bait+=5
		data.unlock_gifts.append(2)

func is_unlocked(id: String) -> bool:
	return data.free_mode or id in data.unlocked_systems

func set_free_mode(enabled: bool) -> void:
	data.free_mode=enabled
	if not enabled: data.unlocked_systems.clear()
	unlock_for_day()

func night_supply(index: int) -> String:
	if not is_unlocked("night_market"): return "第 2 天解锁晚市合伙。"
	if data.night_market.settled==state.day: return "今天的席面已结算。"
	if data.night_market.slots.size()>=4: return "今日四个备菜槽已满。"
	if index<0 or index>=data.bag.size() or data.bag[index].kind not in ["fish","fruit","ingredient"]: return "请选择鲜鱼、野果或珍稀食材。"
	var err=guard()
	if not err.is_empty(): return err
	data.night_market.slots.append(data.bag[index])
	data.bag.remove_at(index)
	return ""

func night_take_back(index: int) -> String:
	if index<0 or index>=data.night_market.slots.size() or data.bag.size()>=60: return "备菜槽不存在或行囊已满。"
	data.bag.append(data.night_market.slots[index])
	data.night_market.slots.remove_at(index)
	return ""

func settle_night_market() -> void:
	var market: Dictionary = data.night_market
	if market.settled==state.day: return
	market.settled=state.day
	var total=0
	var dishes: Array[String]=[]
	for item in market.slots:
		var rate=clampf(2.2+(int(item.get("rarity",1))-1)*.25+(.15 if state.today_weather in ["寒潮","降雨"] else 0)+(.15 if not state.events.is_empty() else 0),2.2,3.5)
		total+=roundi(item.value*rate)
		dishes.append(item.name)
	if total>0: tx.commit("春来饭店晚市分红",total,0,{}, {},true)
	market.revenue+=total
	market.report="今日招牌：%s。全部售空，合伙分成 %s。食客好评：山野鲜味，明日再来！" % ["、".join(dishes) if not dishes.is_empty() else "未备菜",UITheme.money(total)]
	market.slots.clear()

func use_medicine() -> String:
	var err=guard()
	if not err.is_empty():return err
	if data.supplies.get("medicine",0)<1:return "伤药不足，请到百货杂铺补给。"
	data.supplies.medicine-=1
	data.health=minf(100,data.health+28)
	return ""
