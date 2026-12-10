class_name LifeSystem
extends RefCounted

var state: Dictionary
var tx: TransactionService
var home: EstateSystem
var data: Dictionary:
	get: return state.life

func _init(shared: Dictionary, transactions: TransactionService) -> void:
	state = shared
	tx = transactions
	var defaults = {"version": 4, "owns_shop":true, "free_mode": false, "unlocked_systems":[], "unlock_gifts":[], "night_market":{}, "revival_bundles":{}, "hunger": 80.0, "health": 100.0, "energy": 100.0, "sick": false,
		"minute": 360.0, "region": "market", "positions": {}, "house": "ancestral", "paid_until": 0,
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
	data.merge({"home_layout":{},"exhibit_sales":0})
	for tank in data.tanks:
		if not tank.has("uid"): tank["uid"] = uid("tank")
	for decoration in data.decor:
		if not decoration.has("uid"): decoration["uid"] = uid("display_ware")
	home = EstateSystem.new(self)
	home.refresh_sets()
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

func wait_at_bell(until: int) -> String:
	if data.region not in ["market","civic","ranch","harbor","home"]: return "回城才能在驿站等候。"
	if until <= data.minute or until >= 1440: return "这个时辰已经过了。"
	var err = guard()
	if not err.is_empty(): return err
	data.minute = float(until)
	data.hunger = maxf(25 if data.hunger > 25 else data.hunger,data.hunger-6)
	return ""

func eat(id: String) -> String:
	var food = LifeCatalog.find("foods", id)
	if food.is_empty(): return "没有这道菜。"
	var err = pay("饭店用餐_" + food.name, food.price)
	if not err.is_empty(): return err
	data.hunger = minf(100, data.hunger + food.hunger)
	data.energy = minf(home.energy_cap(), data.energy + food.energy)
	data.health = minf(100, data.health + food.get("health", 0))
	advance(8)
	return ""

func eat_fruit(index: int) -> String:
	if index < 0 or index >= data.bag.size() or data.bag[index].kind != "fruit": return "请选择一个果实。"
	var err = guard()
	if not err.is_empty(): return err
	var fruit = data.bag[index]
	data.hunger = minf(100, data.hunger + fruit.nutrition)
	data.energy = minf(home.energy_cap(), data.energy + fruit.nutrition * 0.4)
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
	var rate = 1.15 if data.revival_bundles.get("wild",{}).get("complete",false) else 1.0
	if item.kind == "fish": rate *= 1.0+int(state.civic.museum.get("coast",0))*.05
	err = tx.commit("杂货铺收购_" + item.name, roundi(item.value*rate), 0)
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
	data.pets[index].bond = mini(100, data.pets[index].bond + (10 if home.has_set("warm") else 5))
	return ""

func carry_pet(index: int) -> String:
	if index < 0 or index >= data.pets.size(): return "请选择宠物。"
	if data.bag.size() >= 60: return "行囊已经满了。"
	var err = guard()
	if not err.is_empty(): return err
	data.bag.append(data.pets[index])
	if data.pets[index].uid == home.data.companion_pet_uid: home.set_companion(-1)
	data.pets.remove_at(index)
	return ""

func retire_tank(index: int) -> String:
	if index < 0 or index >= data.tanks.size(): return "鱼缸不存在。"
	if not data.tanks[index].fish.is_empty(): return "先把鱼转回行囊，再移除空缸。"
	var err = guard()
	if not err.is_empty(): return err
	home.data.objects.erase(data.tanks[index].uid)
	data.tanks.remove_at(index)
	home.refresh_sets()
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
	if data.tanks.filter(func(tank): return tank.water != "mixed").size() >= int(house().tanks): return "房间已放不下更多鱼缸。"
	var err = pay("购买_" + ("淡水缸" if water == "fresh" else "海水缸"), 20000 if water == "fresh" else 50000)
	if err.is_empty(): data.tanks.append({"uid":uid("tank"),"water": water, "capacity": 3, "fish": [], "food": 80})
	return err

func put_fish(index: int, tank_index: int) -> String:
	if house().is_empty(): return "先把鱼缸安置在宅内。"
	if index < 0 or index >= data.bag.size() or data.bag[index].kind != "fish": return "请选择行囊中的鱼。"
	if tank_index < 0 or tank_index >= data.tanks.size(): return "请选择鱼缸。"
	var fish = data.bag[index]
	var tank = data.tanks[tank_index]
	if tank.water != "mixed" and fish.water != tank.water: return "海水鱼与淡水鱼不能混养，请换对应水质的鱼缸。"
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
	var contributions: Array[float] = []
	for item in data.equipment.values() + data.decor:
		if item.get("effect", "") == effect: contributions.append(float(item.get("bonus",0)))
	for pet in data.pets:
		if int(pet.get("hunger",80)) >= 30 and pet.get("effect", "") == effect: contributions.append(.025)
	contributions.sort()
	contributions.reverse()
	var result = 0.0
	for i in contributions.size(): result += contributions[i] / (1.0 + i*.38)
	return result

func place_item(index: int, source: String = "bag") -> String:
	if source not in ["bag","inventory"]: return "物品来源无效。"
	var items: Array = data.bag if source=="bag" else state.inventory
	if index < 0 or index >= items.size(): return "物品不存在。"
	var item: Dictionary = items[index]
	var museum_piece = (item.kind=="trophy" and item.get("boss",false)) or (item.kind=="jade" and item.get("cut",false)) or (item.kind=="antique" and item.get("id","")=="relic_mermaid_eye")
	if not museum_piece and item.kind not in ["treasure","crafted"]: return "这件物品不能摆放或佩戴。"
	var slot = "decor" if museum_piece else item.get("slot","relic")
	if slot=="decor" and data.decor.size()>=int(house().decor): return "摆件位置已经用完。"
	var err = guard()
	if not err.is_empty(): return err
	items.remove_at(index)
	if slot=="decor":
		if not item.has("uid"): item["uid"] = uid("display_ware")
		data.decor.append(item)
		home.refresh_sets()
	else:
		if data.equipment.has(slot): data.bag.append(data.equipment[slot])
		data.equipment[slot] = item
	return ""

func take_decoration(index: int) -> String:
	if index < 0 or index >= data.decor.size(): return "摆件已经不在这里。"
	var item: Dictionary = data.decor[index]
	var to_inventory = item.kind in ["jade","antique"]
	if to_inventory and state.inventory.size()>=state.cfg.inventory_capacity: return "货物仓库已满。"
	if not to_inventory and data.bag.size()>=60: return "行囊已满。"
	var err = guard()
	if not err.is_empty(): return err
	var items: Array = state.inventory if to_inventory else data.bag
	items.append(item)
	home.data.objects.erase(item.uid)
	data.decor.remove_at(index)
	home.refresh_sets()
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
	home.settle_museum_tickets()
	data.notice = ""
	data.hunger = maxf(0, data.hunger - 12)
	var shelter = house()
	data.energy = home.energy_cap()
	if data.hunger >= 20:
		data.health = minf(100, data.health + shelter.rest + bonus("rest"))
	else:
		data.health = maxf(5, data.health - 12)
	if data.health < 50: data.sick = true
	home.settle_care()
	collect_legacy()

func exhibit_ready() -> bool:
	return home.museum_ready()

func toggle_exhibit() -> String:
	return home.toggle_museum()

func buy_remedy(ward: bool) -> String:
	if CivicSystem.hearts_for(state,"herbalist") < 4: return "叶南音四心后才会委托杏林医院配制。"
	var key = "ward" if ward else "antidote"
	if data.combat.get(key,false): return "行囊里还留着一份。"
	var err = pay("杏林秘方_"+key,7500 if ward else 3800)
	if err.is_empty(): data.combat[key] = true
	return err

func new_day() -> void:
	data.minute = 360.0
	unlock_for_day()
	home.new_day()

func ordinary_saleable(item: Dictionary) -> bool:
	if item.get("boss", false) or item.get("variant", "原色") != "原色": return false
	if item.kind not in ["trophy", "fruit", "fish"]: return false
	if item.get("rarity", 1) > 1 or item.get("quality", "普通") not in ["残损", "破损", "普通"]: return false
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
		data.energy = minf(home.energy_cap(), data.energy + 30)
		fire.rest_day = state.day
	elif action == "send":
		data.warehouse.append_array(data.combat.expedition_bag)
		data.combat.expedition_bag.clear()
		data.heat = 0
		data.champion_seen = false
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
	if state.get("format_version", 0) < 5:
		for day in UNLOCKS:
			if state.day<day and not data.free_mode: continue
			for id in UNLOCKS[day]:
				if id not in data.unlocked_systems: data.unlocked_systems.append(id)
		if state.day < 2: return
	elif chapter() < 1: return
	if not data.unlock_gifts.any(func(day):return int(day)==2):
		data.supplies.bait+=5
		data.unlock_gifts.append(2)

func is_unlocked(id: String) -> bool:
	if state.get("format_version", 0) >= 5:
		if data.free_mode or id in UNLOCKS[1] or id == "wild_boss": return true
		var act = chapter()
		if id in ["ranch","fishing","night_market","jade","antique","civic","meadow","wetland","weapon_forge","harbor"]: return act >= 1
		return id in ["snow","gobi","futures","desert","casino"] and act >= 2
	return data.free_mode or id in data.unlocked_systems

func chapter() -> int:
	var marks: Dictionary = data.get("unique_rewards", {})
	var paid: int = state.get("debt_plan", {}).get("paid", 0)
	if not marks.has("mark:wild") or paid < 180000: return 0
	var built = data.revival_bundles.values().filter(func(bundle): return bundle.get("complete", false)).size()
	if built < 3 or paid < 700000: return 1
	var all_marks = HabitatPlan.REGIONS.all(func(region): return marks.has("mark:" + region))
	var star_chart: bool = state.get("voyage", {}).get("chart", {}).has("star")
	return 3 if all_marks and state.debt == 0 and star_chart else 2

func lock_reason(id: String) -> String:
	if state.get("format_version", 0) < 5: return "事业尚未开放，按 Tab 查看主线。"
	if id in ["snow","gobi","futures","desert","casino"]: return "竣工三项复兴设施，并累计还款 ¥7,000 后开放。"
	return "击败烬纹虎王并累计还款 ¥1,800 后开放。"

func set_free_mode(enabled: bool) -> void:
	data.free_mode=enabled
	if not enabled: data.unlocked_systems.clear()
	unlock_for_day()

func night_supply(index: int) -> String:
	if not is_unlocked("night_market"): return lock_reason("night_market")
	if data.night_market.settled==state.day: return "今天的席面已结算。"
	if data.night_market.slots.size()>=4: return "今日四个备菜槽已满。"
	if index<0 or index>=data.bag.size() or data.bag[index].kind not in ["fish","fruit","ingredient"]: return "请选择鲜鱼、野果或珍稀食材。"
	var err=guard()
	if not err.is_empty(): return err
	data.night_market.slots.append(data.bag[index])
	data.bag.remove_at(index)
	return ""

func cook_expedition_meal(index: int) -> String:
	if not is_unlocked("night_market"): return lock_reason("night_market")
	var err = guard()
	if not err.is_empty(): return err
	if index == -1:
		var crops: Dictionary = state.farm.get("outputs",{})
		if int(crops.get("aurora_lotus",0)) < 1: return "农庄谷仓里没有极光冰莲。"
		crops.aurora_lotus -= 1
		var graded: Dictionary = state.farm.get("special_crops",{})
		graded["aurora_lotus"] = mini(int(graded.get("aurora_lotus",0)),int(crops.aurora_lotus))
		data.combat["meal"] = "lotus"
		return ""
	if index < 0 or index >= data.bag.size(): return "先放入新鲜食材。"
	var item: Dictionary = data.bag[index]
	var species: String = item.get("species","")
	var recipe = ""
	if species == "aurora_lotus": recipe = "lotus"
	elif species == "turtle_food": recipe = "dragon"
	elif item.get("water","") == "salt" and item.get("rarity",0) >= 3: recipe = "sea"
	elif species == "tiger_food" or item.kind == "fish" and item.get("rarity",0) >= 3: recipe = "tiger"
	if recipe.is_empty(): return "秘膳需要珍稀猎获、极光冰莲或稀有鲜鱼。"
	if recipe == "sea": state.voyage["galley_ready"] = true
	else: data.combat["meal"] = recipe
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
		if FestivalSystem.featured(item,int(state.day)): rate = 4.0
		elif CivicSystem.edict_active(state,"trade"): rate *= 1.30
		total+=roundi(item.value*rate)
		dishes.append(item.name)
		if item.get("origin","") == "sea" or item.get("water","") == "salt": FuturesSystem.move_tomorrow(state,"sea_fish",.025)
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
