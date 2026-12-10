class_name WildernessSystem
extends RefCounted

const QUALITIES = ["破损", "普通", "完整", "完美"]
const QUALITY_MULT = [0.35, 0.7, 1.0, 1.8]
const FIRST_RESPAWN = 18.0
const ROAM_ROTATION = 36.0
const PLANT_REGROWTH = 45.0
const HEAT_BONUS = [1.0, 1.10, 1.22, 1.35, 1.55, 1.80]
const BEHAVIOR = {"boar":"pack","snow_wolf":"pack","ibex":"pack","yak":"pack",
	"tiger":"predator","trex":"predator","falcon":"predator","snow_leopard":"predator","monitor":"predator",
	"toad":"ambush","beetle":"ambush","scorpion":"ambush","viper":"ambush",
	"fox":"guide","owl":"guide","capybara":"guide","panda":"guide","unicorn":"guide"}
var state: Dictionary
var rng: RNGService
var life: LifeSystem
var farm: FarmSystem
var voyage: VoyageSystem
var result = ""
var hooked_fish: Dictionary = {}
var animal_pools: Dictionary = {}
var plant_pools: Dictionary = {}
var data: Dictionary:
	get: return state.life

func _init(shared: Dictionary, randoms: RNGService, living: LifeSystem, farming: FarmSystem, sailing: VoyageSystem) -> void:
	state = shared
	rng = randoms
	life = living
	farm = farming
	voyage = sailing
	data.merge({"heat":0, "champion_seen":false, "wild_discoveries":{}, "trail_bait":[], "encounter_claims":{}})
	for region in HabitatPlan.REGIONS:
		animal_pools[region] = LifeCatalog.all("animals").filter(func(animal): return animal.habitat == region)
		plant_pools[region] = LifeCatalog.all("crops").filter(func(crop): return crop.get("habitat", "") == region)

func refresh() -> void:
	var new_day = data.spawn_day != state.day
	if not new_day and data.habitats_version == 3: return
	if data.habitats_version == 0: data.positions.erase("wild")
	data.habitats_version = 3
	data.spawn_day = state.day
	data.encounters.clear()
	data.wild_time = 0.0
	data.respawn_at.clear()
	data.rotation_at.clear()
	if new_day: data.resource_uses.clear()
	for region in HabitatPlan.REGIONS:
		for slot in range(HabitatPlan.SITES[region].size()): _spawn(region, slot)
		var patch_count = HabitatPlan.SEED_SITES[region].size()
		var start = rng.integer("forage", 0, plant_pools[region].size() - 1)
		data.seed_patches[region] = []
		for slot in range(patch_count):
			data.seed_patches[region].append({"crop": (start + slot) % plant_pools[region].size(), "ready": 0.0})

func _spawn(region: String, slot: int, departed_species: String = "") -> void:
	var pool: Array = animal_pools[region]
	var native = residents(region)
	var cub = slot < 5
	var stock = pool.filter(func(animal): return animal.get("livestock", false))
	if slot >= 8:
		pool = pool.filter(func(animal): return animal.get("aggressive", false))
	elif slot >= 5 and slot < 5 + stock.size():
		pool = stock
		cub = false
	else:
		pool = pool.filter(func(animal): return not animal.get("livestock", false))
	var unique = pool.filter(func(animal): return animal.id != departed_species and not native.any(func(other): return other.species == animal.id))
	var species = _pick(unique if not unique.is_empty() else (pool if not pool.is_empty() else animal_pools[region]), 0.14)
	if region == "wild" and state.get("format_version", 0) >= 5 and state.day == 1 and slot in [6, 8] and data.combat.get("kills", 0) < 2:
		species = LifeCatalog.find("animals", "boar")
	var specimen = _specimen(species, "livestock" if species.get("livestock", false) else ("cub" if cub else "animal"), region)
	if specimen.kind == "livestock": specimen["age"] = species.maturity
	var home: Vector2 = HabitatPlan.SITES[region][slot] * HabitatPlan.SCALE
	specimen.merge({"habitat": region, "slot": slot, "x": home.x, "y": home.y, "attempts": 0,
		"aggressive": not cub and species.get("aggressive", false), "danger": species.danger, "tameable":species.rarity>=3,
		"behavior":BEHAVIOR.get(species.id, "docile")}, true)
	if spawn_leader(region, slot, specimen): specimen["name"] = "冠首 · " + specimen.name
	if region == data.region and heat_level() >= 5 and not data.champion_seen and specimen.kind == "animal":
		data.champion_seen = true
		specimen.merge({"champion":true, "name":"狂化 · " + specimen.name, "danger":int(specimen.danger) + 1,
			"aggressive":true, "value":int(specimen.value) * 2, "variant":"星辉"}, true)
	data.encounters.append(specimen)

func spawn_leader(region: String, slot: int, specimen: Dictionary) -> bool:
	if slot < 10 or specimen.kind != "animal" or specimen.behavior != "pack": return false
	if residents(region).any(func(other): return other.species == specimen.species and other.get("leader",false)): return false
	specimen["leader"] = true
	return true

func residents(region: String) -> Array:
	return data.encounters.filter(func(animal): return animal.get("habitat", "wild") == region)

func seed_at(region: String, index: int) -> Dictionary:
	var patches: Array = data.seed_patches.get(region, [])
	if index < 0 or index >= patches.size() or data.wild_time < patches[index].ready: return {}
	return plant_pools[region][int(patches[index].crop)]

func forage(index: int) -> String:
	var region: String = data.region
	var crop = seed_at(region, index)
	if crop.is_empty(): return "这里的种子还在再生。"
	var err = life.guard(4)
	if not err.is_empty(): return err
	var count = rng.integer("forage", 2, 3) * (2 if data.minute < 540 else 1)
	farm.store_seeds(crop.id, count)
	life.spend(4, 8)
	var patch: Dictionary = data.seed_patches[region][index]
	patch.crop = (int(patch.crop) + 1) % plant_pools[region].size()
	patch.ready = data.wild_time + PLANT_REGROWTH
	result = "采得 %d 粒%s种子，已送进西郊农庄种子柜。" % [count, crop.name]
	return ""

func _depart(item: Dictionary) -> void:
	data.encounters.erase(item)
	if not item.has("slot"): return
	var key = "%s:%d" % [item.habitat, item.slot]
	data.respawn_at[key] = data.wild_time + FIRST_RESPAWN

func tick(delta: float, player: Vector2 = Vector2.INF) -> void:
	data.wild_time += delta
	if not data.trail_bait.is_empty() and data.wild_time >= data.trail_bait[3]: data.trail_bait.clear()
	for key in data.respawn_at.keys():
		if data.wild_time < data.respawn_at[key]: continue
		var site = key.split(":")
		_spawn(site[0], int(site[1]))
		data.respawn_at.erase(key)
	_rotate_distant_animals(player)

func heat_level() -> int:
	return clampi(int(data.heat / 20.0), 0, 5)

func heat_rate() -> float:
	return HEAT_BONUS[heat_level()] * (1.25 if data.minute >= 1050 else 1.0)

func add_heat(amount: int) -> void:
	data.heat = mini(100, int(data.heat) + amount)

func clear_heat() -> void:
	data.heat = 0
	data.champion_seen = false
	data.trail_bait.clear()

func trigger_hazard(index: int) -> bool:
	var key = "trap:%s:%d" % [data.region,index]
	if data.resource_uses.has(key): return false
	data.resource_uses[key] = 1
	return true

func trail_bait(at: Vector2) -> String:
	var err = life.guard()
	if not err.is_empty(): return err
	if data.region not in HabitatPlan.REGIONS: return "诱饵只能在荒野投放。"
	var index = data.bag.find_custom(func(b): return b.kind == "fish" or b.get("species","") == "fresh_meat")
	if int(farm.data.outputs.get("carrot", 0)) > 0: farm.data.outputs.carrot -= 1
	elif index >= 0: data.bag.remove_at(index)
	else: return "需要一份胡萝卜、鱼或鲜兽肉。"
	data.trail_bait = [data.region, at.x, at.y, data.wild_time + 20.0]
	return ""

func follow_guide(uid: String) -> Dictionary:
	var animal = encounter(uid)
	if animal.is_empty() or not life.guard().is_empty(): return {}
	if animal.get("guided",false): return {}
	var index = data.bag.find_custom(func(item): return item.kind == "fruit")
	if index < 0: return {}
	data.bag.remove_at(index)
	animal["guided"] = true
	var point: Vector2 = HabitatPlan.secret_sites(data.region)[0]
	animal["guide_goal"] = [point.x,point.y]
	return {"point":point,"name":animal.name}

func roadside(region: String) -> Array:
	var anchors = HabitatPlan.secret_sites(region)
	var seed = absi(hash("%s:%d:%d" % [region,state.day,state.seed]))
	var first: Vector2 = anchors[0] + Vector2(70 if seed % 2 == 0 else 0, -68)
	var second: Vector2 = anchors[1] + Vector2(96,120 if seed % 3 == 0 else 65)
	var result: Array = []
	if HabitatPlan.walkable(region,first): result.append({"title":"行脚货郎","door":first,"owner":"以物换种","page":13,"selected":"wayfarer","local":true})
	if HabitatPlan.walkable(region,second): result.append({"title":"半埋商碑","door":second,"owner":"寻找秘境线索","page":13,"selected":"rubbing","local":true})
	return result

func wayfarer() -> String:
	var key = "%d:%s" % [state.day,data.region]
	if data.encounter_claims.has(key): return "货郎今日已收摊。"
	var err = life.guard()
	if not err.is_empty(): return err
	var items: Array = data.combat.expedition_bag
	var index = items.find_custom(func(item): return item.kind == "trophy" and item.get("quality","") in ["完整","完美","绝世"])
	if index < 0: return "货郎要一件完整或更好的远征战利品。"
	var item: Dictionary = items[index]
	err = life.tx.commit("行脚货郎收购_"+item.name,roundi(item.value*1.30),0)
	if not err.is_empty(): return err
	items.remove_at(index)
	farm.store_seeds(plant_pools[data.region][0].id,2)
	data.encounter_claims[key] = true
	return ""

func _rotate_distant_animals(player: Vector2) -> void:
	var region: String = data.region
	if region not in HabitatPlan.REGIONS or player == Vector2.INF: return
	if data.wild_time < data.rotation_at.get(region, ROAM_ROTATION): return
	data.rotation_at[region] = data.wild_time + 6.0
	for animal in residents(region):
		var slot = int(animal.get("slot", -1))
		if slot < 0 or slot == 3: continue
		var site: Vector2 = HabitatPlan.SITES[region][slot] * HabitatPlan.SCALE
		if site.distance_to(player) < 390 or Vector2(animal.x, animal.y).distance_to(player) < 390: continue
		data.encounters.erase(animal)
		_spawn(region, slot, animal.species)
		data.rotation_at[region] = data.wild_time + ROAM_ROTATION
		return

func animal_hit(uid: String) -> int:
	var animal = encounter(uid)
	if not animal.get("aggressive", false) or state.phase != "operate": return 0
	var before: float = data.health
	data.health = maxf(5, before - (4 + animal.danger * 3))
	if data.health < 50: data.sick = true
	return ceili(before - data.health)

func _pick(entries: Array, rare_bonus: float = 0) -> Dictionary:
	var sum = 0.0
	for entry in entries: sum += pow(0.32 + rare_bonus, int(entry.rarity) - 1)
	var roll = rng.fraction("world") * sum
	for entry in entries:
		roll -= pow(0.32 + rare_bonus, int(entry.rarity) - 1)
		if roll <= 0: return entry
	return entries[-1]

func _specimen(species: Dictionary, kind: String, region: String = "") -> Dictionary:
	var roll = rng.fraction("world")
	if not region.is_empty() and region == data.region:
		roll /= 1.0 + (.75 if heat_level() >= 3 else 0.0) + (2.0 if region == "snow" and state.today_weather == "寒潮" else 0.0) + (.33 if data.minute >= 1050 else 0.0)
	var variant = "原色"
	var color = str(species.color)
	var multiplier = 1.0
	if roll < 0.015:
		variant = "星辉"
		color = "cbbbe9"
		multiplier = 3.2
	elif roll < 0.06:
		variant = "樱粉"
		color = "e9afbd"
		multiplier = 2.2
	elif roll < 0.14:
		variant = "白化"
		color = "eee7cb"
		multiplier = 1.6
	var effects = ["capture", "ore", "fish", "quality", "harvest", "find"]
	var names = ["亲和", "寻矿", "亲水", "轻巧", "丰收", "探宝"]
	var trait_index = rng.integer("world", 0, effects.size() - 1)
	var size = snappedf(rng.fraction("world") * 0.8 + 0.65, 0.01)
	return {"uid": life.uid(kind), "species": species.id, "kind": kind, "name": ("" if variant == "原色" else variant) + species.name,
		"variant": variant, "color": color, "shape": species.get("shape", "treasure"), "rarity": species.rarity,
		"effect": effects[trait_index], "trait": names[trait_index], "bonus": 0.025, "size": size,
		"value": roundi(species.price * multiplier * size), "variant_factor": multiplier}

func _guard(region: String, tool: String = "", energy: float = 0) -> String:
	if data.region != region: return "请先到对应的野外或海域。"
	if data.bag.size() >= 60: return "探索行囊已满，先出售或安置一部分收获。"
	if not tool.is_empty() and level(tool) == 0: return "需要先到铁匠铺购买" + LifeCatalog.find("tools", tool).name + "。"
	return life.guard(energy)

func level(tool: String) -> int:
	return int(data.tools.get(tool, {}).get("level", 0))

func enhancement(tool: String) -> int:
	return int(data.tools.get(tool, {}).get("enhance", 0))

func affixes(tool: String) -> String:
	var e = enhancement(tool)
	var labels: Array[String] = []
	if e >= 3: labels.append("精工：品质 / 数量 / 体型提升")
	if e >= 6: labels.append("寻脉：稀矿概率提升" if tool == "pickaxe" else ("鱼讯：稀有鱼概率提升" if tool in ["rod", "net"] else "熟练：品质或产量继续提升"))
	if e >= 9: labels.append("无损：完美战利品概率提升" if tool == "weapon" else "丰饶：额外产出")
	return " / ".join(labels) if not labels.is_empty() else "强化 +3 / +6 / +9 解锁词条"

func buy_tool(id: String) -> String:
	var tool = LifeCatalog.find("tools", id)
	var tier = level(id)
	if tool.is_empty() or tier >= 3: return "已经是最高等级的工具。"
	var err = life.pay("铁匠铺_" + tool.name + "升级", tool.prices[tier])
	if not err.is_empty(): return err
	data.tools[id] = {"level": tier + 1, "enhance": enhancement(id)}
	return ""

func upgrade_material(id: String) -> String:
	var e = enhancement(id)
	return "ore" if e < 3 else ("glimmer" if e < 6 else "astral")

func enhance(id: String) -> String:
	if level(id) == 0: return "先购买这件工具。"
	var e = enhancement(id)
	if e >= 9: return "已达到强化 +9。"
	var material = upgrade_material(id)
	if data.materials[material] < 2: return "需要 2 块" + LifeCatalog.materials()[material].name + "。"
	var err = life.pay("工具强化_" + id, 8000 + e * 5000)
	if not err.is_empty(): return err
	data.materials[material] -= 2
	data.tools[id].enhance = e + 1
	return ""

func encounter(uid: String) -> Dictionary:
	for item in residents(data.region):
		if item.uid == uid: return item
	return {}

func capture_chance(item: Dictionary, trap: int) -> float:
	if item.get("baited_until", 0) > data.wild_time: return maxf(.90, clampf(.88 - (item.rarity - 1) * .18 + (trap - 1) * .18, .06, .95))
	return clampf((.45 if item.get("hp",999) <= item.get("max_hp",100)*.35 or item.get("stagger",0)>0 else 0) + 0.88 - (item.rarity - 1) * 0.18 - (item.variant_factor - 1) * 0.13 + (trap - 1) * 0.18 + life.bonus("capture"), 0.06, 0.95)

func capture(uid: String, trap: int) -> String:
	if data.region not in HabitatPlan.REGIONS: return "请先到野外。"
	var err = _guard(data.region, "", 8)
	if not err.is_empty(): return err
	var item = encounter(uid)
	if item.is_empty() or item.kind not in ["cub", "livestock"] and not (item.get("tameable",false) and (item.get("hp",999) <= item.get("max_hp",100)*.35 or item.get("stagger",0)>0)): return "请选择仍在场的幼崽或可驯养家畜。"
	if trap < 1 or trap > 3 or data.supplies["trap%d" % trap] < 1: return "这种捕捉器用完了。"
	data.supplies["trap%d" % trap] -= 1
	life.spend(8, 15)
	if rng.fraction("world") < capture_chance(item, trap):
		var caught = item.duplicate(true)
		if caught.kind=="animal": caught.kind="cub"
		data.bag.append(caught)
		life.record("animals", item)
		_depart(item)
		result = "捕捉成功！%s 已进入行囊，%s可以安置。" % [item.name, "带去西郊牧场" if item.kind == "livestock" else "回家"]
	else:
		item["attempts"] = int(item.get("attempts", 0)) + 1
		var escaped = rng.fraction("world") < 0.65 or item.attempts >= 3
		if escaped: _depart(item)
		result = "捕捉失败，%s逃进了草丛。" % item.name if escaped else "捕捉器被挣脱了，它还留在附近。"
	return ""

func hunt(uid: String, skill: float = 0.5) -> String:
	if data.region not in HabitatPlan.REGIONS: return "请先到野外。"
	var err = _guard(data.region, "weapon", 12)
	if not err.is_empty(): return err
	var item = encounter(uid)
	if item.is_empty() or item.kind != "animal": return "请选择成年野兽，家畜和幼崽使用捕捉器。"
	var species = LifeCatalog.find("animals", item.species)
	if level("weapon") < species.danger - 1: return "这只野兽很强，需要更高等级的狩猎弓。"
	life.spend(12, 25)
	_depart(item)
	if rng.fraction("world") > clampf(0.6 + skill * 0.25 + level("weapon") * 0.07 - species.danger * 0.05, 0.3, 0.95):
		data.health = maxf(5, data.health - species.danger * 3)
		if data.health < 50: data.sick = true
		result = "狩猎失手，野兽逃走了。擦伤损失 %d 点健康。" % (species.danger * 3)
		return ""
	var roll = rng.fraction("world") + level("weapon") * 0.04 + enhancement("weapon") * 0.035 + life.bonus("quality") + clampf(skill, 0, 1) * 0.18
	var quality = 3 if roll > 0.96 else (2 if roll > 0.58 else (1 if roll > 0.25 else 0))
	var loot = item.duplicate(true)
	loot.kind = "trophy"
	loot["quality"] = QUALITIES[quality]
	loot["part"] = species.part
	loot.name = item.name + ("皮毛" if species.part == "fur" else "牙角")
	loot.value = roundi(item.value * QUALITY_MULT[quality])
	data.bag.append(loot)
	life.record("animals", item)
	result = "获得【%s】%s。完美素材可用于制作饰品与摆件。" % [loot.quality, loot.name]
	return ""

func gather(kind: String, strike: bool = false) -> String:
	if data.region not in HabitatPlan.REGIONS: return "请先到野外。"
	if not HabitatPlan.PLACES[data.region].any(func(place): return place[2] == kind) or kind not in ["wood", "ore", "fruit"]:
		return "这片区域没有这种资源。"
	var tool = "axe" if kind == "wood" else ("pickaxe" if kind == "ore" else "")
	var err = _guard(data.region, "" if strike else tool, 4 if strike else 8)
	if not err.is_empty(): return err
	var key = kind if data.region == "wild" else str(data.region) + ":" + kind
	if data.resource_uses.get(key, 0) >= 5: return "这里今天的资源已采完，明天再来。"
	data.resource_uses[key] = data.resource_uses.get(key, 0) + 1
	life.spend(4 if strike else 8, 6 if strike else 18)
	if kind == "fruit":
		var rain = state.today_weather in ["降雨","暴雨"] and data.region in ["wild","wetland"]
		var rare = rng.fraction("world") < 0.12 + life.bonus("harvest") + (.28 if rain else 0.0)
		var fruit = {"uid": life.uid("fruit"), "kind": "fruit", "name": ("雨露竹荪" if rain else "星露果") if rare else "山野莓果", "nutrition": 40 if rare else 18,
			"value": 14000 if rare else 2500, "shape": "fruit", "color": "b2a5d8" if rare else "d48c83", "rarity": 3 if rare else 1}
		data.bag.append(fruit)
		if data.minute < 540:
			var extra = fruit.duplicate()
			extra.uid = life.uid("fruit")
			data.bag.append(extra)
		result = "摘到了" + fruit.name + "，可以吃掉或出售。"
	else:
		var count = rng.integer("world", 2, 4) + level(tool) + int(enhancement(tool) / 3)
		if strike: count *= 2
		data.materials[kind] += count
		result = "获得 %d 份%s" % [count, LifeCatalog.materials()[kind].name]
		if kind == "ore":
			var chance = 0.08 + level(tool) * 0.07 + enhancement(tool) * 0.018 + life.bonus("ore") + heat_level() * .04
			if CivicSystem.edict_active(state,"bounty"): chance *= 1.40
			if rng.fraction("world") < chance:
				var rare = "astral" if rng.fraction("world") < 0.18 + enhancement(tool) * 0.025 else "glimmer"
				data.materials[rare] += 1
				add_heat(12)
				result += "，还发现了" + LifeCatalog.materials()[rare].name
	result += "。"
	return ""

func remaining_resource(kind: String) -> int:
	var key = kind if data.region == "wild" else str(data.region) + ":" + kind
	return maxi(0, 5 - data.resource_uses.get(key, 0))

func fishing_error(method: String) -> String:
	if not life.is_unlocked("fishing"): return life.lock_reason("fishing")
	if data.region not in HabitatPlan.REGIONS and data.region != "sea": return "请先到钓点或乘船出海。"
	if not hooked_fish.is_empty(): return "先收完这一竿。"
	var rod = method == "rod"
	var err = _guard(data.region, method, 10 if rod else 16)
	if not err.is_empty(): return err
	if data.bag.size() + (1 if rod else 3) > 60: return "行囊空位不足。"
	if rod and data.supplies.bait < 1: return "鱼饵不足，请去杂货铺补充。"
	return ""

func begin_fishing() -> String:
	var err = fishing_error("rod")
	if not err.is_empty(): return err
	data.supplies.bait -= 1
	life.spend(10, 20)
	hooked_fish = _roll_fish("rod")
	return ""

func reel_settings(fish: Dictionary) -> Dictionary:
	var strength = (float(fish.rarity) - 1) * 0.35 + minf(fish.size / 65.0, 2.8) * 0.39
	strength += (float(fish.variant_factor) - 1) * 0.14
	return {"gain": (13.0 + level("rod") * 1.5 + enhancement("rod") * 0.45) / (1 + strength),
		"drain": (5.0 + strength * 2.15) * (.77 if life.home.active_talent()=="fish" else 1.0), "deadline": 12.0}

func finish_fishing(landed: bool) -> String:
	if hooked_fish.is_empty(): return "这条鱼已经结算。"
	var catch = hooked_fish
	hooked_fish = {}
	data.last_fishing = {"name": catch.name, "size": catch.size, "rarity": catch.rarity, "landed": landed}
	if landed: _land_fish(catch)
	result = ("上鱼了！%s" if landed else "跑鱼了！%s挣脱了鱼钩") % catch.name
	result += " · %.1f cm · %s" % [catch.size, LifeCatalog.rarity(catch.rarity)]
	return ""

func net_fish() -> String:
	var err = fishing_error("net")
	if not err.is_empty(): return err
	life.spend(16, 35)
	var names: Array[String] = []
	for i in range(3):
		var catch = _roll_fish("net")
		_land_fish(catch)
		names.append("%s %.1fcm" % [catch.name, catch.size])
	result = "收获：" + "、".join(names) + "。"
	return ""

func _roll_fish(method: String) -> Dictionary:
	var sea = data.region == "sea"
	var depth: int = LifeCatalog.find("routes", data.route).depth if sea else 0
	var choices = LifeCatalog.all("fish").filter(func(f): return (f.water == "salt" and f.depth <= depth) if sea else data.region in f.get("habitats", []))
	var species = _pick(choices, 0.10 + level(method) * 0.025 + life.bonus("fish") + (0.06 if enhancement(method) >= 6 else 0))
	var catch = _specimen(species, "fish")
	catch["water"] = species.water
	catch.size = snappedf(catch.size * species.length * (1 + enhancement(method) * 0.02 + (0.1 if method == "rod" else 0.0)), 0.1)
	catch["base_size"] = catch.size
	catch.value = roundi(species.price * catch.variant_factor * catch.size / species.length)
	if data.region in ["wetland","sea"]:catch.value=roundi(catch.value*(1+life.bonus("water_yield")))
	catch["base_value"] = catch.value
	return catch

func _land_fish(catch: Dictionary) -> void:
	if data.region == "sea": catch["origin"] = "sea"
	data.bag.append(catch)
	life.record("fish", catch)

func buy_boat(id: String) -> String:
	return voyage.buy_boat(id)

func sail(route_id: String) -> String:
	return voyage.sail(route_id)

func explore() -> String:
	var err = _guard("sea", "", 14)
	if not err.is_empty(): return err
	var route = LifeCatalog.find("routes", data.route)
	var key = "treasure_" + str(route.id)
	if data.resource_uses.get(key, 0) >= 2: return "今天这片遗迹已搜索完，明天再来。"
	data.resource_uses[key] = data.resource_uses.get(key, 0) + 1
	life.spend(14, 40)
	if rng.fraction("world") < 0.50 + route.depth * 0.12 + life.bonus("find"):
		var choices = LifeCatalog.all("treasures").filter(func(t): return t.id != "relic_mermaid_eye" and (route.depth > 0 or t.rarity < 4))
		var treasure = choices[rng.integer("world", 0, choices.size() - 1)]
		life.acquire_treasure(treasure)
		result = "遗迹中发现了【%s】！可以出售或装备它的特殊效果。" % treasure.name
	else:
		data.materials.glimmer += 1
		result = "没有找到宝箱，但带回了一块萤晶矿。"
	return ""

func craft(id: String) -> String:
	var recipe = LifeCatalog.find("recipes", id)
	if recipe.is_empty(): return "没有这张制作配方。"
	var selected: Array = []
	for i in range(data.bag.size()):
		var item = data.bag[i]
		if item.kind == "trophy" and item.quality in ["完美","绝世"] and item.part == recipe.part: selected.append(i)
	if selected.size() < recipe.count: return "需要 %d 份完美%s。" % [recipe.count, "皮毛" if recipe.part == "fur" else "牙角"]
	for material in recipe.materials:
		if data.materials[material] < recipe.materials[material]: return "缺少" + LifeCatalog.materials()[material].name + "。"
	var err = life.pay("饰物制作_" + recipe.name, 5000)
	if not err.is_empty(): return err
	selected = selected.slice(0, recipe.count)
	selected.reverse()
	for index in selected: data.bag.remove_at(index)
	for material in recipe.materials: data.materials[material] -= recipe.materials[material]
	var made = recipe.duplicate(true)
	made["uid"] = life.uid("crafted")
	made["kind"] = "crafted"
	made["value"] = recipe.price
	made["shape"] = "treasure"
	made["color"] = "d5b878"
	data.bag.append(made)
	return ""
