extends Node

var passed = 0
var failed = 0

func check(condition: bool, title: String) -> void:
	if condition:
		passed += 1
		print("PASS " + title)
	else:
		failed += 1
		push_error("FAIL " + title)

func fresh(seed_value: int = 736) -> Game:
	var g = Game.new(seed_value,GameState.fresh(seed_value,{"initial_cash":1200000}))
	g.life.set_free_mode(true)
	g.start_day()
	g.save = SaveManager.new("user://tests/life-saves")
	return g

func same(a, b) -> bool:
	# JSON numbers become floats; compare their values, not their Variant storage tags.
	if (a is int or a is float) and (b is int or b is float): return is_equal_approx(float(a), float(b))
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size(): return false
		for key in a:
			if not b.has(key) or not same(a[key], b[key]): return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size(): return false
		for i in range(a.size()):
			if not same(a[i], b[i]): return false
		return true
	return a == b

func _ready() -> void:
	var g = fresh()
	check(g.life.data.house == "ancestral" and g.life.data.pets.is_empty(), "新生活继承祖传铺面与阁楼床")
	check(g.life.data.hunger == 80 and g.life.data.health == 100, "初始身体状态")
	check(LifeCatalog.all("animals").size() >= 24 and LifeCatalog.all("fish").size() >= 26, "生物图鉴内容量")
	check(LifeCatalog.all("treasures").size() >= 12, "宝物图鉴内容量")
	var list = g.life.data.encounters.duplicate(true)
	g.wild.refresh()
	check(list == g.life.data.encounters, "重复进入野外不重新刷怪")
	check(list.filter(func(i): return i.kind == "cub").size() >= 3, "野外有随机幼崽")
	g.life.advance(1500)
	check(g.life.data.hunger == 0 and g.life.data.sick, "长时间不吃饭会饥饿生病")
	g.life.data.energy = 5
	check(g.wild.gather("ore") != "", "没有工具与体力不能开采")
	var cash = g.state.cash
	check(g.life.eat("meal") == "" and g.state.cash == cash - 4500, "饭店扣费并恢复饱食")
	check(g.life.data.hunger > 50 and g.life.data.energy > 5, "饭菜恢复身体资源")
	check(g.life.heal() == "" and not g.life.data.sick and g.life.data.health == 100, "医院解除疾病")
	g.state.cash = 100
	var before = g.life.data.duplicate(true)
	check(g.life.home.upgrade("cottage") != "" and before == g.life.data, "扩建失败不改变宅邸与物资")
	g.state.cash = 2000000
	g.life.data.materials.wood = 30
	cash = g.state.cash
	check(g.life.home.upgrade("cottage") == "" and g.life.data.paid_until == 0, "两进宅一次买断永久产权")
	check(g.state.cash == cash-150000 and g.life.data.materials.wood==0, "扩建扣除一次现金及原木")
	check(g.life.home.upgrade("cottage") != "" and g.life.house().tanks == 4, "同级扩建不能重复付费")
	check(g.life.buy_supply("trap3") == "" and g.life.data.supplies.trap3 == 1, "商店购买捕捉器")
	check(g.life.buy_supply("bait") == "" and g.life.data.supplies.bait == 5, "鱼饵按包装数量入库")
	g.life.data.region = "wild"
	g.life.data.energy = 100
	var cub = g.life.data.encounters[0]
	var normal = cub.duplicate(true)
	normal.rarity = 1
	normal.variant_factor = 1
	var rare = cub.duplicate(true)
	rare.rarity = 4
	rare.variant_factor = 3.2
	check(g.wild.capture_chance(rare, 1) < g.wild.capture_chance(normal, 1), "稀有异色幼崽更难捕捉")
	check(g.wild.capture_chance(rare, 3) > g.wild.capture_chance(rare, 1), "高级捕捉器提高成功率")
	check(g.wild.capture_chance(rare, 3) < 1, "高级捕捉器仍有失败可能")
	g.life.data.supplies.trap3 = 20
	check(g.save_game() == "", "二期保存成功且目录隔离")
	var capture_id = str(cub.uid)
	g.wild.capture(capture_id, 3)
	var capture_result = g.wild.result
	var capture_state = g.life.data.duplicate(true)
	g.load_game()
	g.wild.capture(capture_id, 3)
	check(g.wild.result == capture_result and same(g.life.data, capture_state), "读档不会重新抽取捕捉结果")
	for i in range(20):
		if g.life.data.bag.any(func(item): return item.kind == "cub"): break
		g.life.data.energy = 100
		var pet = g.wild._specimen(LifeCatalog.find("animals", "cat"), "cub")
		g.life.data.encounters.append(pet)
		g.wild.capture(pet.uid, 3)
	var cub_index = -1
	for i in range(g.life.data.bag.size()):
		if g.life.data.bag[i].kind == "cub": cub_index = i; break
	check(cub_index >= 0, "捕捉成功的幼崽进入行囊")
	check(g.life.adopt(cub_index) == "" and g.life.data.pets.size() == 1, "幼崽能回家成为宠物")
	check(g.life.rename_pet(0, "糯米") == "" and g.life.data.pets[0].nickname == "糯米", "宠物昵称可保存")
	g.life.buy_supply("feed")
	check(g.life.feed_pet(0) == "" and g.life.data.pets[0].bond == 5, "喂食提升饱食和亲密")
	var saved_pet = g.life.data.pets[0].duplicate(true)
	var assets = g.life.resale_value()
	check(g.life.carry_pet(0) == "" and g.life.adopt(g.life.data.bag.size() - 1) == "" and g.life.data.pets[0] == saved_pet, "宠物回笼再安置保留昵称、亲密和饱食")
	check(g.life.resale_value() == assets, "宠物转移不会改变资产估值")
	check(g.life.build_aquarium() == "", "建造水族馆")
	check(g.life.build_aquarium() != "", "水族馆不能重复收费建造")
	check(g.life.buy_tank("fresh") == "" and g.life.buy_tank("salt") == "", "两种水质的鱼缸可独立购买")
	for tool in ["rod", "net", "axe", "pickaxe", "weapon"]:
		check(g.wild.buy_tool(tool) == "", "工具购买：" + tool)
	g.life.data.energy = 100
	check(g.wild.begin_fishing() == "" and g.wild.finish_fishing(true) == "", "河流钓鱼")
	var fish_index = g.life.data.bag.size() - 1
	var fish = g.life.data.bag[fish_index]
	check(fish.water == "fresh" and fish.size > 0, "河鱼包含水质与尺寸")
	before = g.life.data.duplicate(true)
	check(g.life.put_fish(fish_index, 1) != "" and g.life.data == before, "不同水质拒绝混养且不丢鱼")
	check(g.life.put_fish(fish_index, 0) == "", "淡水鱼成功入缸")
	var old_size = g.life.data.tanks[0].fish[0].size
	var old_pet_food = g.life.data.pets[0].hunger
	g.end_day()
	var after_day = g.life.data.duplicate(true)
	g.end_day()
	check(g.life.data == after_day, "重复日结不重复扣宠物饱食或生长")
	check(g.life.data.tanks[0].fish[0].size > old_size and g.life.data.pets[0].hunger < old_pet_food, "养殖和喂养随日期推进")
	g.next_day()
	g.life.data.region = "wild"
	var bag_size = g.life.data.bag.size()
	check(g.wild.net_fish() == "" and g.life.data.bag.size() == bag_size + 3, "撒网一次收获三条鱼")
	g.life.data.energy = 100
	check(g.wild.gather("wood") == "" and g.life.data.materials.wood >= 3, "伐木获得材料")
	check(g.wild.gather("ore") == "" and g.life.data.materials.ore >= 3, "采矿获得材料")
	check(g.wild.gather("fruit") == "" and g.life.data.bag[-1].kind == "fruit", "野外果实可采摘")
	g.life.data.hunger = 20
	check(g.life.eat_fruit(g.life.data.bag.size() - 1) == "" and g.life.data.hunger > 20, "果实能进食")
	g.life.data.materials.ore = 100
	g.life.data.materials.wood = 100
	g.life.data.materials.glimmer = 100
	g.life.data.materials.astral = 100
	for i in range(9): check(g.wild.enhance("weapon") == "", "强化等级 +%d" % (i + 1))
	check(g.wild.enhance("weapon") != "" and g.wild.affixes("weapon").contains("无损"), "强化上限与高级词条")
	g.wild.buy_tool("weapon")
	g.wild.buy_tool("weapon")
	for i in range(16):
		g.life.data.energy = 100
		var adult = g.wild._specimen(LifeCatalog.find("animals", "fox"), "animal")
		g.life.data.encounters.append(adult)
		g.wild.hunt(adult.uid, 1)
	var trophies = g.life.data.bag.filter(func(item): return item.kind == "trophy")
	check(not trophies.is_empty() and trophies.all(func(t): return t.quality in WildernessSystem.QUALITIES), "猎物有四档品质且价格明确")
	check(trophies.any(func(t): return t.quality == "完美"), "强化武器能获得完美战利品")
	check(g.life.data.collections.animals.size() > 0 and g.life.data.collections.fish.size() > 0, "狩猎与钓鱼记录图鉴")
	var perfect = trophies.filter(func(t): return t.quality == "完美")
	check(perfect.size() >= 2 and g.wild.craft("rug") == "", "完美皮毛与材料能制作家居摆件")
	check(g.life.place_item(g.life.data.bag.size() - 1) == "" and g.life.data.decor.size() == 1, "制作的摆件放进家里")
	check(g.life.bonus("rest") >= 3, "家居摆件提供休息效果")
	assets = g.life.resale_value()
	check(g.life.take_decoration(0) == "" and g.life.data.decor.is_empty() and g.life.bonus("rest") == 0, "摆件可收回，效果同步取消")
	check(g.life.place_item(g.life.data.bag.size() - 1) == "" and g.life.resale_value() == assets, "重新摆放不会复制物品或资产")
	g.life.data.energy = 100
	check(g.wild.sail("abyss") != "", "无船不可远航")
	check(g.wild.buy_boat("skiff") == "" and g.wild.sail("reef") != "", "木舟无法进入超过航程的海域")
	check(g.wild.sail("coast") == "" and g.life.data.region == "sea", "购买木舟后可以近海航行")
	g.life.data.energy = 100
	g.life.data.supplies.bait = 5
	check(g.wild.begin_fishing() == "" and g.wild.finish_fishing(true) == "" and g.life.data.bag[-1].water == "salt", "海域捕获的鱼属于海水")
	fish_index = g.life.data.bag.size() - 1
	check(g.life.put_fish(fish_index, 1) == "", "海鱼可以进入独立海水缸")
	check(g.wild.explore() == "", "海上遗迹可以探索")
	var deal = g.state.antique_stall[1].id
	var effect: String = LifeCatalog.find("treasures", deal).effect
	check(g.antique.buy(deal) == "" and g.life.data.collections.treasures.has(deal), "当日古玩宝物进入图鉴")
	var previous_bonus = g.life.bonus(effect)
	check(g.life.place_item(g.life.data.bag.size() - 1) == "" and g.life.bonus(effect) > previous_bonus, "宝物装备特殊效果")
	check(g.life.unequip("relic") == "" and g.life.data.equipment.is_empty(), "佩饰可以卸下并回到行囊")
	g.life.place_item(g.life.data.bag.size() - 1)
	cash = g.state.cash
	var net = g.liq_report().net
	var goods_index = g.life.data.bag.size() - 1
	var value = g.life.data.bag[goods_index].value
	check(g.life.sell(goods_index) == "" and g.state.cash == cash + value, "收获能够出售换生活费")
	check(g.liq_report().net == net, "探索收获变现前后净资产一致")
	g.life.data.region = "market"
	g.life.data.positions.market = [367, 282]
	check(g.save_game() == "", "所有新增系统可保存")
	var loaded = fresh(1)
	loaded.save = g.save
	var load_result=loaded.load_game()
	if not same(loaded.life.data,g.life.data):
		for key in g.life.data:
			if not same(loaded.life.data.get(key),g.life.data[key]): print("READBACK DIFF ",key," ",g.life.data[key]," -> ",loaded.life.data.get(key))
	check(load_result.ok and same(loaded.life.data, g.life.data), "宠物、鱼缸、词条、图鉴和位置完整读回")
	# Save version 1 from phase one has no life field or new random streams.
	var payload = g.save.build_payload(g.state, g.rng)
	payload.state.erase("life")
	payload.state.rng_snapshot.erase("world")
	payload.state.rng_snapshot.erase("casino")
	var file = FileAccess.open("user://tests/life-saves/old.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(payload)); file.close()
	var old = g.save.load(RNGService.new(99), "old.json")
	var migrated = Game.new(old.state.seed, old.state)
	check(old.ok and migrated.life.data.house == "ancestral" and migrated.state.cash == g.state.cash, "一期存档无损补齐生活系统")
	_casino()
	_late_days()
	_recovery()
	_field_update()
	_town_life()
	_estate()
	_farm_and_ranch()
	_shipping_and_civic()
	print("二期规则验证：%d 通过，%d 失败" % [passed, failed])
	get_tree().quit(1 if failed else 0)

func _farm_and_ranch() -> void:
	var previous = fresh(324)
	previous.farm.plant(0, "wheat")
	var legacy = previous.state.duplicate(true)
	for key in ["ranch", "civic", "voyage"]: legacy.erase(key)
	for key in ["level", "seeds", "outputs", "harvested"]: legacy.farm.erase(key)
	for plot in legacy.farm.plots: plot.erase("soil")
	legacy.life.erase("seed_patches")
	legacy.life.habitats_version = 1
	var migrated = Game.new(324, legacy)
	migrated.start_day()
	check(migrated.farm.data.plots[0].crop == "wheat" and migrated.farm.data.plots[0].soil == "loam" and
		migrated.state.cash == previous.state.cash and migrated.ranch.data.level == 0 and
		not migrated.life.data.seed_patches.is_empty(), "旧版存档保留已种小麦和现金，并补齐农牧与采种数据")
	var g = fresh(981)
	for region in HabitatPlan.REGIONS:
		g.life.data.region = region
		var seed = g.wild.seed_at(region, 0)
		check(not seed.is_empty() and seed.habitat == region and g.wild.forage(0) == "", "新区域采回本地种子 " + region)
		check(g.life.data.collections.plants.has(seed.id) and g.farm.data.seeds[seed.id] > 0 and g.wild.forage(0) != "", "采种入仓、图鉴记载、冷却 " + region)
		g.wild.tick(WildernessSystem.PLANT_REGROWTH + 0.1)
		check(g.wild.seed_at(region, 0).id != seed.id, "野生植物更新物种 " + region)
	var farm = g.farm
	g.life.data.region = "ranch"
	check(farm.prepare(2, "sand") != "" and farm.prepare(2, "loam") == "", "从荒地开垦，砂壤受等级限制")
	check(farm.plant(0, "hay") == "" and farm.plant(1, "carrot") == "" and farm.plant(2, "hay") == "", "在沃土播种牧草与红萝卜")
	for day in range(5):
		g.end_day()
		g.next_day()
	check(farm.harvest(0) == "" and farm.harvest(1) == "" and farm.harvest(2) == "", "过夜生长，收获三块地并留种")
	check(farm.upgrade_land() == "" and farm.data.unlocked == 6 and farm.prepare(3, "sand") == "", "通过累计收成扩地解锁砂壤")
	var seed = ["melon", "date"].filter(func(id): return farm.data.seeds.has(id))[0]
	check(farm.plant(0, seed) != "" and farm.plant(3, seed) == "", "沙漠种子必须种进砂壤")
	var ranch = g.ranch
	check(ranch.upgrade() == "" and ranch.capacity() == 4, "修建独立畜栏")
	g.life.data.region = "meadow"
	g.life.data.energy = 100
	g.life.data.supplies.trap3 = 12
	for i in range(10):
		if g.life.data.bag.size() >= 2: break
		var cattle = g.wild.residents("meadow").filter(func(item): return item.species == "cow")
		if not cattle.is_empty(): g.wild.capture(cattle[0].uid, 3)
		g.wild.tick(WildernessSystem.FIRST_RESPAWN + 0.1)
	check(g.life.data.bag.size() == 2 and g.life.data.bag[0].kind == "livestock", "野外捕捉两只可饲养的奶牛")
	g.life.data.region = "ranch"
	check(ranch.adopt(0) == "" and ranch.adopt(0) == "" and g.life.data.collections.livestock.has("cow"), "捕获的家畜入栏并点亮牧场图鉴")
	check(ranch.breed("cow") == "" and ranch.breed("cow") != "", "一公一母成年牛繁育，保留幼崽栏位")
	for i in range(2):
		g.end_day()
		g.next_day()
	check(ranch.data.animals.size() == 3 and ranch.data.births.is_empty() and ranch.data.animals[-1].age == 0, "饱食过夜后产崽")
	var uid: String = ranch.data.animals[0].uid
	check(ranch.collect(uid) == "" and ranch.collect(uid) != "" and farm.data.outputs.milk > 0, "挤奶进入农产仓并防重复发放")
	var cash = g.state.cash
	check(farm.trade_output("milk", 1) == "" and ranch.sell(ranch.data.animals[-1].uid) == "" and g.state.cash > cash, "农产和家畜实际结算入账")
	farm.data.outputs.hay = 0
	var age = ranch.data.animals[0].age
	g.end_day()
	check(ranch.data.animals[0].age == age and ranch.data.report.contains("牧草不足"), "缺牧草时家畜暂停生长和产出")

func _shipping_and_civic() -> void:
	var g = fresh(410)
	var v = g.voyage
	check(v.buy_boat("skiff") == "" and v.accept_order("coast") == "" and v.sail("coast") == "", "买船装货后选择对应航线")
	var rocks: Rect2 = SeaPlan.DANGERS.coast[0]
	check(v.travel(rocks.get_center() * SeaPlan.SCALE, 135.0, 4.0, true) == "" and v.data.hull < v.hull_max() and v.data.stores < 100, "过暗礁时消耗船体与补给")
	check(v.berth() == "" and v.berth() != "" and v.data.hull == v.hull_max(), "岛礁靠泊可修船，每日限一次")
	check(v.deliver() == "" and v.data.order.is_empty() and v.deliver() != "", "货栈收货且只结算一次")
	check(v.survey() == "" and v.survey() != "" and v.data.chart.has("coast"), "航标首次成功记入航海图")
	check(v.rescue() == "" and v.data.escort, "接引渔船开始拖带")
	v.travel(SeaPlan.SPAWN, 250.0, 1.0, false)
	var cash = g.state.cash
	v.dock()
	v.dock()
	check(v.data.returns == 1 and not v.data.escort and g.state.cash == cash + 48000, "救援在实际返港后一次性发放赏金")
	var civic = g.civic
	var visits = civic.data.offers.filter(func(order): return CivicSystem.TASKS[order.task][1] == "visit")
	check(not visits.is_empty(), "居民每日生成可完成的探索委托")
	var order = visits[0]
	civic.visit(order.task)
	check(civic.accept(order.id) == "" and civic.progress(order) == 0, "探索委托从接取时开始计进度")
	civic.visit(order.task)
	var rep = g.state.reputation
	check(civic.deliver(order.id) == "" and civic.deliver(order.id) != "" and g.state.reputation > rep and civic.data.fund > 0,
		"统一交付发声望和建设点，回礼与任务一并结算")
	g.state.day = 5
	g.state.reputation = 95
	check(civic.stand() != "", "未完成两件委托时声望足够也不能议事")
	civic.data.service = 2
	check(civic.stand()=="" and civic.data.rank==1 and civic.stand()!="","五日已可达标任职，同日不重复议事")
	g.state.day += 1
	g.life.data.revival_bundles = {"forest":{"complete":true},"farm":{"complete":true}}
	g.life.data.unique_rewards = {"mark:wild":true,"mark:wetland":true}
	check(civic.stand()=="" and civic.data.rank==2,"复兴工程及两枚领主印记开放副镇长任职")
	g.state.day += 1
	g.life.data.revival_bundles.merge({"forge":{"complete":true},"lantern":{"complete":true}})
	g.state.debt = 0
	check(civic.stand()=="" and civic.data.rank==3,"四项工程竣工并结清债务后当任镇长")
	civic.data.fund = 255
	check(civic.data.rank == 3 and civic.build("market") == "" and civic.build("market") != "" and civic.data.fund == 80, "镇长用公账立项，重复建设不会扣款")
	g.save = SaveManager.new("user://tests/life-saves/land-and-sea")
	var before = [g.voyage.data, g.civic.data, g.farm.data].duplicate(true)
	g.civic.refresh()
	before[1] = g.civic.data.duplicate(true)
	check(g.save_game() == "" and g.load_game().ok and same(before, [g.voyage.data, g.civic.data, g.farm.data]),
		"航海、竞选和农庄经营数据完整存读")

func _town_life() -> void:
	var g = fresh(80867)
	g.save = SaveManager.new("user://tests/linchuan-town")
	check(LifeCatalog.all("townfolk").size()==12 and DistrictPlan.stop_for(LifeCatalog.find("townfolk","farmer"),480,"晴朗")[0]=="ranch"
		and DistrictPlan.stop_for(LifeCatalog.find("townfolk","farmer"),660,"晴朗")[0]=="market","十二位镇民按时段换场")
	check(DistrictPlan.stop_for(LifeCatalog.find("townfolk","captain"),670,"暴雨")==DistrictPlan.SOCIAL_SPOTS.tea,"暴雨时阮船长去春来饭店")
	for i in range(3):
		g.state.day = i+1
		g.life.data.bag.append({"uid":g.life.uid("gift"),"kind":"treasure","species":"mirror","name":"远海铜镜","origin":"sea","value":30000})
		check(g.civic.gift("lin","bag",g.life.data.bag.size()-1)=="" and g.civic.gift("lin","bag",0)!="","偏好礼物一次性扣除并限每日一次 %d"%i)
	g.antique.refresh_cases()
	check(CivicSystem.hearts_for(g.state,"lin")>=3 and g.state.antique_cases.size()==6 and g.state.antique_cases[-1].sealed,"林掌柜三心增加尘封盲件")
	var case: Dictionary = g.state.antique_cases[0]
	var ask = int(case.price)
	check(not g.antique.review_case(0,0).is_empty() and not g.antique.review_case(0,1).is_empty() and case.review.size()==2,"除尘后分别读取器壁和底款")
	check(g.antique.bargain_case(0,not case.genuine)=="" and int(case.price)<ask and g.antique.bargain_case(0,false)!="","判断准确才能降价，同件只能议价一次")
	check(g.antique.buy_case(0)=="" and g.antique.buy_case(0)!="","盲件一次性成交")
	g.life.data.bag.append({"uid":"testlot","kind":"trophy","name":"绝世试验展品","quality":"绝世","rarity":5,"value":10000})
	var cash = g.state.cash
	check(g.showcase.list_item("bag",g.life.data.bag.size()-1)=="" and g.showcase.prepare_market()=="" and g.state.cash==cash,"开市只生成竞价，等待真正落槌")
	g.showcase.data.open_market.lots[0].risk = .10
	var lost = g.showcase.close_lot(0,true)
	g.showcase.finish_market()
	check(lost.resolved and int(lost.gross)==0 and g.state.cash==cash and g.showcase.data.slots.size()==1,"冒险抬价流拍后货物留存且不入账")
	g.state.day = 7
	g.life.data.minute = 1080
	check(g.showcase.prepare_market(true)=="","第七日暮间开放奇珍拍卖")
	var sale = g.showcase.close_lot(0,false)
	g.showcase.finish_market()
	check(sale.gross>=25000 and sale.gross<=40000 and g.state.cash==cash+int(sale.net),"奇珍拍卖实际结清且封顶四倍")
	var fish = {"kind":"fish","water":"salt","name":"北港鱼","rarity":3,"value":8000}
	g.state.day = 10
	g.life.data.bag.append(fish)
	g.life.night_supply(g.life.data.bag.size()-1)
	cash = g.state.cash
	g.life.settle_night_market()
	check(g.state.cash==cash+32000,"第十日首轮深海主题按四倍结帐")
	g.state.day = 15
	g.life.data.minute = 750
	g.life.data.pets.append({"uid":"judge_tiger","species":"tiger","name":"星辉小虎崽","nickname":"烬团","kind":"cub","variant":"星辉","rarity":5,"size":1.2,"bond":84})
	check(g.festivals.enter_contest("judge_tiger")=="" and g.festivals.data.contest.won and g.festivals.enter_contest("judge_tiger")!="","珍兽评比按体型变体与亲密度领奖")
	g.civic.data.rank = 2
	check(g.civic.issue_edict("trade")=="" and CivicSystem.edict_active(g.state,"trade") and g.civic.issue_edict("bounty")!="","商令每七日限颁一条")
	for specimen in g.civic.gallery("coast"): g.life.record("fish",{"species":specimen.id})
	check(g.civic.gallery_level("coast")==3 and g.civic.claim_gallery("coast")=="" and g.civic.claim_gallery("coast")!="","馆藏三档奖励和标本柜一次性发放")
	g.life.data.region = "ranch"
	for i in range(2):
		g.farm.data.plots[i].merge({"crop":"carrot","soil":"loam","mature":false},true)
	check(g.farm.water_row(0)==2 and g.farm.water_row(0)==0,"整行浇水每地块同日只结算一次")
	for i in range(2): g.farm.data.plots[i].mature = true
	check(g.farm.harvest_row(0)==2 and int(g.farm.data.outputs.carrot)>0,"一镰收成进入农产仓")
	g.casino.data.chips = 200
	FuturesSystem.move_tomorrow(g.state,"sea_relic",.10)
	g.casino.exchange_secret("telegram")
	var telegram: Dictionary = g.casino.data.telegram.duplicate()
	FuturesSystem.move_tomorrow(g.state,"sea_relic",.06)
	g.state.day+=1
	var price = g.futures.index_price("sea_relic")
	g.futures.open_expedition_markets()
	check(is_equal_approx(g.futures.index_price("sea_relic"),price*(1+telegram.change)),"秘阁电报锁定次日实际开盘幅度")
	g.state.day = 30
	g.life.data.minute = 1140
	check(g.festivals.buy_night_import("skin")=="" and g.life.data.combat.lantern_dye and g.festivals.buy_night_import("skin")!="","花灯大集购入限定外观并且不可重复购入")
	g.civic.data.relationships["herbalist"] = {"points":12,"gift_day":0,"talk_day":0,"seen":0}
	check(g.life.buy_remedy(true)=="" and g.life.buy_remedy(false)=="","叶南音四心开放两种秘方")
	g.combat.hp = 95
	var toad = {"species":"toad","hp":30,"max_hp":30,"condition":49,"x":0.0,"y":0.0}
	g.combat.receive_hit(10,toad,true)
	check(g.combat.hp==89 and not g.combat.data.antidote and g.combat.data.ward,"解毒香囊先减伤，纸符保留")
	g.combat.receive_hit(100,{},true)
	check(g.combat.hp==30 and not g.combat.data.ward,"纸符消耗一次，挡下致命伤")
	check(g.save_game()=="" and g.load_game().ok and CivicSystem.hearts_for(g.state,"lin")>=3 and g.festivals.data.contest.won,"镇民关系、节庆奖和日历状态读档保留")

func _field_update() -> void:
	var g = fresh(1207)
	var stock = g.state.antique_stall.slice(1).map(func(o): return o.id)
	var offer = stock[0]
	check(g.antique.buy(offer) == "" and g.antique.buy(offer) != "", "当天古玩只卖一件")
	check(g.save_game() == "" and g.load_game().ok and g.antique.buy(offer) != "", "同日读档仍保持售罄")
	g.end_day()
	g.next_day()
	check(g.state.antique_stall.slice(1).all(func(o): return o.id not in stock and not o.sold), "四件展柜古玩次日全部换货")
	for region in HabitatPlan.REGIONS:
		var animals = g.wild.residents(region)
		check(animals.size() >= 18 and animals.size() <= 24 and animals.all(func(a): return LifeCatalog.art(a.species).habitat == region), "栖息地物种分布 " + region)
		check(animals.any(func(a): return a.aggressive and a.kind == "animal"), "野外至少有一只警戒型成年动物 " + region)
	g.life.data.region = "snow"
	var lost_animal = g.wild.residents("snow")[0]
	g.wild._depart(lost_animal)
	g.wild.tick(WildernessSystem.FIRST_RESPAWN - 1.0)
	check(g.wild.residents("snow").size() == 21, "动物离开后不会立刻在原地出现")
	g.wild.tick(1.1)
	check(g.wild.residents("snow").size() == 22 and g.wild.encounter(lost_animal.uid).is_empty(), "探索一段时间后有新动物补位")
	g.life.data.supplies.bait = 2
	g.wild.buy_tool("rod")
	var easy = {"rarity": 1, "size": 22, "variant_factor": 1}
	var big = {"rarity": 1, "size": 90, "variant_factor": 1}
	var rare = {"rarity": 4, "size": 90, "variant_factor": 1}
	check(g.wild.reel_settings(easy).gain > g.wild.reel_settings(big).gain and g.wild.reel_settings(big).gain > g.wild.reel_settings(rare).gain, "大鱼和高稀有度各自提高收线难度")
	var bag_size = g.life.data.bag.size()
	check(g.wild.begin_fishing() == "" and g.wild.begin_fishing() != "" and g.life.data.supplies.bait == 1, "一竿只扣一次鱼饵")
	var escaped = g.wild.hooked_fish.duplicate()
	check(g.wild.finish_fishing(false) == "" and g.wild.result.contains(escaped.name) and g.life.data.bag.size() == bag_size, "跑鱼保留名字提示、不发鱼获")
	check(not g.life.data.collections.fish.has(escaped.species) and g.wild.finish_fishing(true) != "", "跑鱼不点亮鱼类图鉴，结算不能重复")

func _casino() -> void:
	var g = fresh(89)
	var c = g.casino
	var initial = g.state.cash
	check(c.buy(100) == "" and c.data.chips == 100, "娱乐筹码购入")
	check(c.redeemable() == 80, "兑换上限明确为投入的八成")
	check(c.dice("big", 10) == "" and c.data.history.contains("骰子"), "骰子真实掷三枚并结算")
	check(c.deal(25) == "", "德州底注与发牌")
	var round = c.data.round
	var cards = round.player + round.dealer + round.board
	var unique = {}
	for card in cards: unique[int(card)] = true
	check(cards.size() == 9 and unique.size() == 9, "德州使用不重复的真实牌组")
	check(c.dice("small", 10) != "" and c.deal(10) != "", "未结算牌局不可覆盖")
	check(c.poker("raise") == "" and c.poker("raise") != "", "每条街只允许一次加注")
	g.save_game()
	var saved_round = round.duplicate(true)
	g.load_game()
	c = g.casino
	check(same(c.data.round, saved_round), "正在进行的牌局可存读")
	for i in range(4): c.poker("check")
	check(c.data.round.finished and not c.data.round.result.is_empty(), "翻牌转牌河牌摊牌完整结算")
	var high = CasinoSystem.evaluate([8,9,10,11,12,0,14])
	var four = CasinoSystem.evaluate([11,24,37,50,12,0,14])
	var full = CasinoSystem.evaluate([12,25,38,11,24,0,14])
	var wheel = CasinoSystem.evaluate([12,13,27,41,3,7,21])
	check(high.name == "同花顺" and high.score > four.score and four.score > full.score, "德州牌型大小排序")
	check(full.name == "葫芦" and wheel.name == "顺子", "葫芦与 A2345 顺子识别")
	var board = [8,9,10,11,12]
	check(CasinoSystem.evaluate(board + [20,30]).score == CasinoSystem.evaluate(board + [17,25]).score, "公共牌最佳牌型平局")
	# Even an arbitrarily lucky run cannot convert more than the disclosed lifetime cap.
	c.data.chips = 100000
	c.redeem()
	check(g.state.cash < initial and c.data.redeemed <= floori(c.data.bought * .8), "即使极端好运也不能从赌场赚取生活资金")
	check(c.redeem() != "", "兑换额度无法重复领取")

func _late_days() -> void:
	var g = fresh()
	var legacy = g.state.duplicate(true)
	legacy.life.house = "cottage"
	legacy.life.paid_until = 4
	legacy.life.home_layout = {}
	var before = int(legacy.cash)
	g = Game.new(736,legacy)
	check(g.life.data.house=="cottage" and g.life.home.tier()==2 and g.state.cash==before+72000,"旧茶苑转永久两进宅并退四天租金")
	before = g.state.cash
	g = Game.new(736,g.state.duplicate(true))
	check(g.state.cash==before and g.life.data.paid_until==0,"旧宅退款读档幂等")
	for day in range(8):
		g.end_day()
		g.next_day()
	check(g.state.day==9 and not g.time.is_game_over(),"生活模式不再七日结束")
	g.state.cash = 0
	g.life.new_day()
	check(g.life.data.house=="cottage","期末现金为零仍保留已买断宅邸")

func _estate() -> void:
	var g = fresh(7812)
	var home = g.life.home
	var d = g.life.data
	g.state.cash = 5000000
	d.materials = {"wood":120,"ore":70,"glimmer":40,"astral":20}
	check(home.upgrade("manor")!="" and home.upgrade("cottage")=="" and home.tier()==2,"买断严格按四档扩建")
	check(home.starter_tank()=="" and home.starter_tank()!="","祖传角缸只入库一次")
	var pet = {"uid":"estate_otter","name":"翡翠水獭","nickname":"溪宝","species":"otter","kind":"cub","rarity":2,"hunger":82,"bond":42,"variant":"原色","effect":"fish","trait":"亲和","size":1.0,"value":8000}
	d.pets.append(pet)
	check(home.set_companion(0)!="" and home.pet_interact(0)=="" and home.set_companion(0)=="" and pet.bond==50,"当日首次抚摸达到随行门槛")
	home.pet_interact(0)
	check(pet.bond==50,"同一天抚摸不会重复增加亲密")
	g.farm.data.outputs.milk = 1
	check(home.feed_pet_food(0,"milk")=="" and pet.hunger==100 and g.farm.data.outputs.milk==0,"宠物现场吃掉一份鲜奶")
	pet.bond = 78
	check(home.active_talent()=="fish","75 亲密随行水獭解锁渔猎绝活")
	var stamina = home.energy_cap()
	g.farm.data.outputs.woodherb = 2
	check(home.brew()=="" and home.energy_cap()==stamina+25 and home.brew()!="","早茶提升当日精力上限，不能叠加")
	check(home.upgrade("garden")=="" and home.panorama_error()!="","三阶宅邸还需湿地首通巨缸图")
	d.unique_rewards.aquarium_recipe = true
	check(home.build_panorama()=="" and home.build_panorama()!="" and d.tanks[-1].capacity==12,"湿地图纸落成唯一十二位生态巨缸")
	var tank: Dictionary = d.tanks[-1]
	for id in ["dragonfish","leviathan","jelly","glass","abyss","pearl_clam","nautilus"]:
		var info = LifeCatalog.find("fish",id)
		d.bag.append({"uid":d.bag.size()+1,"species":id,"name":info.name,"kind":"fish","water":info.water,"rarity":info.rarity,"size":41.0,"base_size":41.0,"value":5000,"base_value":5000})
		check(g.life.put_fish(d.bag.size()-1,d.tanks.size()-1)=="","生态缸混养 "+id)
	check(EstateSystem.aquarium_synergies(tank)==["dragons","stars","pearls"],"三种共生组合同时生效")
	d.revival_bundles.farm = {"complete":true}
	d.supplies.feed = 25
	check(home.fit_feeder()=="" and home.refill_feeder()=="" and home.data.feed_stock==20 and d.supplies.feed==5,"自动投食器有二十份容量")
	for i in range(3): home.settle_care()
	check(tank.pearl_ready and tank.fish[0].size>=47 and home.data.feed_stock<20,"共生翻倍长势，第三日凝成夜明珠")
	check(home.take_pearl(d.tanks.size()-1)=="" and home.take_pearl(d.tanks.size()-1)!="","夜明珠仅结算一次")
	for i in range(2):
		tank.fish.append({"uid":g.life.uid("koi_parent"),"species":"koi_star","name":"星图锦鲤","kind":"fish","water":"fresh","rarity":4,
			"size":72.0,"base_size":48.0,"value":36000,"base_value":24000})
	tank.food = 100
	tank.full_days = 4
	for trial_day in range(30):
		if home.gift_roll(tank,"breed")<45: break
		g.state.day += 1
	home.settle_care()
	check(tank.fish.size()==10 and tank.fish[-1].species=="koi_star" and tank.fish[-1].base_size>48 and d.collections.fish.has("koi_star"),
		"两尾成熟同种珍鱼在满粮五日后繁育并录入尺寸")
	g.state.inventory.append({"uid":"display_jade","id":"display_jade","kind":"jade","name":"试展翡翠","cut":true,"value":90000,"rarity":5})
	check(g.life.place_item(g.state.inventory.size()-1,"inventory")=="" and d.decor[-1].uid=="display_jade"
		and g.life.take_decoration(d.decor.size()-1)=="" and g.state.inventory[-1].uid=="display_jade","切玉可陈列并完整取回原石仓库")

	check(home.upgrade("manor")=="" and home.toggle_museum()=="","庄园开启日间售票")
	var cash = g.state.cash
	home.settle_museum_tickets()
	var tickets = int(home.data.visitors.cash)
	home.settle_museum_tickets()
	check(tickets>0 and g.state.cash==cash+tickets and not home.data.visitors.favorite.is_empty(),"门票与游客留言每日只结算一次")
	for kind in ["tea_table","flower_rack","pet_nest","paper_lamp"]:
		g.farm.data.outputs.woodherb = 2
		if kind=="pet_nest": d.bag.append({"kind":"trophy","name":"试验整皮","part":"fur","quality":"完整","value":1000})
		check(home.craft(LifeCatalog.find("furnishings",kind))=="" and g.life.place_item(d.bag.size()-1)=="","布置套件 "+kind)
	check(home.has_set("warm") and LifeCatalog.all("furnishings").size()>=28,"暖意归巢由实摆四件触发")
	home.prepare_sleep()
	g.end_day()
	g.next_day()
	check(not home.data.dream.is_empty() and home.data.tea_day!=g.state.day,"床上安眠获得吉梦，前日茶效解除")
	check(g.save_game()=="" and g.load_game().ok and g.life.home.companion().uid=="estate_otter" and g.life.home.has_set("warm"),"随行与风水跨读档保留")

func _recovery() -> void:
	var g = fresh()
	g.state.cash = -10000
	g.life.data.region = "wild"
	g.life.data.health = 5
	g.life.data.sick = true
	check(g.wild.gather("fruit") == "", "现金不足且生病仍能采果自救")
	var cash = g.state.cash
	var value = g.life.data.bag[0].value
	check(g.life.sell(0) == "" and g.state.cash == cash + value, "负现金仍能出售小额收获改善周转")
	check(g.life.buy_supply("feed") != "", "现金不足仍不能购买补给")
