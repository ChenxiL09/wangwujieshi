class_name RanchSystem
extends RefCounted

const CAPACITY = [0, 4, 8, 14]
const COST = [0, 18000, 55000, 110000]
const PRODUCTS_NEEDED = [0, 0, 3, 9]
var state: Dictionary
var life: LifeSystem
var data: Dictionary:
	get: return state.ranch

func _init(shared: Dictionary, living: LifeSystem) -> void:
	state = shared
	life = living
	if not state.has("ranch"): state.ranch = {"level": 0, "animals": [], "births": [], "collected": 0, "done": 0, "report": "", "feed_credit":0.0}

func capacity() -> int:
	return CAPACITY[int(data.level)]

func upgrade_error() -> String:
	var tier = int(data.level) + 1
	if tier >= CAPACITY.size(): return "牧场已扩建到最高等级。"
	if data.collected < PRODUCTS_NEEDED[tier]: return "需要累计收集 %d 次畜产。" % PRODUCTS_NEEDED[tier]
	return life.guard(0, COST[tier])

func upgrade() -> String:
	var err = upgrade_error()
	if not err.is_empty(): return err
	err = life.pay("农庄扩建_牧场", COST[int(data.level) + 1])
	if err.is_empty(): data.level += 1
	return err

func adopt_error(index: int) -> String:
	if index < 0 or index >= life.data.bag.size() or life.data.bag[index].kind != "livestock": return "请在行囊选择一只家畜。"
	if life.data.region != "ranch": return "请将动物带到西郊农庄。"
	var info = LifeCatalog.find("livestock", life.data.bag[index].species)
	if data.level < info.level: return "这种动物需要 %d 级牧场。" % info.level
	if data.animals.size() + data.births.size() >= capacity(): return "牧场容量不足。"
	return life.guard()

func adopt(index: int) -> String:
	var err = adopt_error(index)
	if not err.is_empty(): return err
	var item = life.data.bag[index]
	_add(item.species, item.get("age", 0), item.get("variant", "原色"))
	if item.get("golden",false): data.animals[-1]["golden"]=true; data.animals[-1].name="黄金领主种羊"
	life.data.bag.remove_at(index)
	return ""

func _add(species: String, age: int = 0, variant: String = "原色") -> void:
	var info = LifeCatalog.find("livestock", species)
	var has_female = data.animals.any(func(animal): return animal.species == species and animal.female)
	var has_male = data.animals.any(func(animal): return animal.species == species and not animal.female)
	var female = not has_female or (has_male and data.animals.size() % 2 == 0)
	var animal = {"uid": life.uid("stock"), "species": species, "name": info.name, "age": age, "female": female,
		"fed_day": 0, "ready": 0, "variant": variant}
	data.animals.append(animal)
	life.record("livestock", animal)

func _find(uid: String) -> Dictionary:
	for animal in data.animals:
		if animal.uid == uid: return animal
	return {}

func feed() -> String:
	var err = life.guard()
	if not err.is_empty(): return err
	return "没有需要投喂的动物，或牧草不足。" if _feed_available() == 0 else ""

func _feed_available() -> int:
	var fed = 0
	for animal in data.animals:
		if animal.fed_day == state.day: continue
		var cost = int(LifeCatalog.find("livestock", animal.species).feed)
		var raw_cost: float = cost * (.75 if life.data.revival_bundles.get("farm",{}).get("complete",false) else 1)
		var credit: float = data.get("feed_credit",0.0)
		cost = maxi(0,ceili(raw_cost-credit))
		if state.farm.outputs.get("hay", 0) < cost: continue
		data.feed_credit = credit + cost - raw_cost
		state.farm.outputs.hay -= cost
		animal.fed_day = state.day
		fed += 1
	return fed

func breed_error(species: String) -> String:
	var info = LifeCatalog.find("livestock", species)
	if info.is_empty(): return "没有这种家畜。"
	if data.animals.size() + data.births.size() >= capacity(): return "请给幼崽腾出一处栏位。"
	if data.births.any(func(birth): return birth.species == species): return "这一群已有幼崽待出生。"
	var adults = data.animals.filter(func(a): return a.species == species and a.age >= info.maturity)
	if not adults.any(func(a): return a.female) or not adults.any(func(a): return not a.female): return "需要同种的一公一母，且都已成年。"
	return life.guard(3)

func breed(species: String) -> String:
	var err = breed_error(species)
	if not err.is_empty(): return err
	var info = LifeCatalog.find("livestock", species)
	var mother = data.animals.filter(func(a): return a.species == species and a.female and a.age >= info.maturity)[0]
	data.births.append({"species": species, "mother": mother.uid, "remaining": info.gestation})
	life.spend(3, 10)
	return ""

func collect(uid: String) -> String:
	var animal = _find(uid)
	if animal.is_empty() or animal.ready < 1: return "这只动物还没有能收取的产品。"
	var err = life.guard(2)
	if not err.is_empty(): return err
	_collect_output(animal)
	life.spend(2, 5)
	return ""

func _collect_output(animal: Dictionary) -> void:
	var id = "golden_wool" if animal.get("golden",false) else LifeCatalog.find("livestock", animal.species).produce
	state.farm.outputs[id] = state.farm.outputs.get(id, 0) + int(animal.ready)
	animal.ready = 0
	data.collected += 1

func pet(uid: String) -> String:
	var animal = _find(uid)
	if animal.is_empty(): return "这只动物已不在牧场。"
	if int(animal.get("pet_day",0)) == int(state.day): return "它今天已经被你摸得很满足。"
	var err = life.guard()
	if not err.is_empty(): return err
	animal["pet_day"] = int(state.day)
	animal["bond"] = mini(100,int(animal.get("bond",0))+4)
	return ""

func fit_collector() -> String:
	if data.level < 2: return "扩建二级牧场后可安装集蛋挤奶箱。"
	if data.get("collector",false): return "自动采集箱已经装好。"
	var err = life.pay("牧场自动采集箱",48000)
	if err.is_empty(): data["collector"] = true
	return err

func sale_price(animal: Dictionary) -> int:
	var info = LifeCatalog.find("livestock", animal.species)
	return roundi(info.price * (1.0 if animal.age >= info.maturity else 0.55)*(1.15 if life.data.revival_bundles.get("wild",{}).get("complete",false) else 1))

func sell(uid: String) -> String:
	var animal = _find(uid)
	if animal.is_empty(): return "这只动物已不在牧场。"
	if data.births.any(func(b): return b.mother == uid): return "请先等这只动物产下幼崽。"
	var err = life.tx.commit("牧场出售_" + animal.name, sale_price(animal), 0)
	if err.is_empty(): data.animals.erase(animal)
	return err

func end_day() -> void:
	if data.done == state.day: return
	data.done = state.day
	_feed_available()
	var hungry = 0
	for animal in data.animals:
		if animal.fed_day != state.day:
			hungry += 1
			continue
		var info = LifeCatalog.find("livestock", animal.species)
		if animal.age >= info.maturity and (animal.female or not info.female_only): animal.ready = mini(animal.ready + 1, 3)
		animal.age += 1
		if data.get("collector",false) and animal.ready > 0: _collect_output(animal)
	var born: Array[String] = []
	for birth in data.births.duplicate():
		if _find(birth.mother).get("fed_day", 0) != state.day: continue
		birth.remaining -= 1
		if birth.remaining > 0: continue
		data.births.erase(birth)
		_add(birth.species)
		born.append(LifeCatalog.find("livestock", birth.species).name)
	data.report = "牧草不足，%d 只动物暂停成长和产出。" % hungry if hungry > 0 else "今天的动物都已经喂饱了。"
	if not born.is_empty(): data.report += " 幼崽出生了：" + "、".join(born)
