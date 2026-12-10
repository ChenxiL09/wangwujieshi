class_name LifePages
extends RefCounted

var ui
var home_tab = 0
var book_tab = 0
var shop_tab = 0
var food_tab = 0
var bag_tab = 0
var bag_selection = ""

func _init(owner) -> void:
	ui = owner

func render(page: int) -> void:
	match page:
		6: _supplies()
		7: _food()
		8: _clinic()
		9: _housing()
		10: _home()
		11: _smith()
		13: _field()
		14: _casino()
		15: _album()

func _do(cb: Callable, message: String = "操作完成。") -> void:
	ui._life_act(cb, message)

func _craft(cb: Callable, message: String, mode: String) -> void:
	var err: String = cb.call()
	ui._flash(message if err.is_empty() else err,not err.is_empty())
	if err.is_empty(): ui.presentation.craft(mode)
	ui._refresh()

func _button(parent: Node, text: String, cb: Callable, cost: int = 0, reason: String = "") -> Button:
	var b: Button = ui._button(text, "check", cb)
	var blocked: String = reason if not reason.is_empty() else ui.game.life.guard(0, cost)
	b.disabled = not blocked.is_empty()
	b.tooltip_text = blocked
	parent.add_child(b)
	return b

func _art(parent: Node, item: Dictionary, minimum: Vector2 = Vector2(92, 90)) -> void:
	var art = PixelArt.new()
	art.specimen = item
	art.custom_minimum_size = minimum
	parent.add_child(art)

func _tile(parent: Node, item: Dictionary, detail: String = "") -> VBoxContainer:
	var box: VBoxContainer = ui._column(ui._panel(parent), 10)
	var row: HBoxContainer = ui._row(box, 16)
	_art(row, item)
	var title: VBoxContainer = ui._column(row, 5)
	title.add_child(ui._label(item.name, 21, UITheme.GOLD))
	if item.has("rarity"): title.add_child(ui._label(LifeCatalog.rarity(item.rarity) + " · " + item.get("variant", "原色"), 15, UITheme.MUTED))
	if not detail.is_empty(): box.add_child(ui._label(detail, 16, UITheme.MUTED))
	return box

func _tabs(labels: Array, active: int, setter: Callable) -> void:
	var row = ui._row(ui.content)
	for i in range(labels.size()):
		var index = i
		row.add_child(ui._button(labels[i], "book", func(): setter.call(index); ui._refresh(), i == active))

func _supplies() -> void:
	_tabs(["补给货架", "出售收获"], shop_tab, func(i): shop_tab = i)
	if shop_tab == 1:
		bag(true)
		return
	ui._note(ui.content, "crate", "出门前备好东西", "捕捉器、鱼饵和饲料在这里买；工具与武器去星火铁匠铺。")
	var pack = _tile(ui.content, {"name": "入林补给包", "species": "trail_pack"}, "3 个竹编捕捉器和 5 份鱼饵，适合第一次进竹影林。单买共 ¥85。")
	_button(pack, "购买补给包 · ¥78", func(): _do(ui.game.life.buy_trail_pack, "捕捉器和鱼饵已放进行囊。"), 7800)
	var grid = ui._grid(ui.content, 2, 410)
	for item in LifeCatalog.all("supplies"):
		var id = str(item.id)
		var box = _tile(grid, {"name": item.name, "species": id, "shape": "trap" if id.begins_with("trap") else "food", "color": "b8ad7b"}, item.description + "\n现有 %d 份" % ui.game.life.data.supplies[id])
		_button(box, "购买 " + UITheme.money(item.price), func(): _do(func(): return ui.game.life.buy_supply(id), "补给已放进行囊。"), item.price)

func _food() -> void:
	_tabs(["昼食餐点","晚市供货","出城秘膳"],food_tab,func(i):food_tab=i)
	if food_tab==1:
		_night_market()
		return
	if food_tab==2:
		_expedition_kitchen()
		return
	var d = ui.game.life.data
	ui._note(ui.content, "leaf", "好好吃饭，也是生活的一部分", "饱食 %d / 100 · 精力 %d / 100。饥饿持续降低健康，生病后行动更费力。" % [d.hunger, d.energy])
	var grid = ui._grid(ui.content, 2, 420)
	for food in LifeCatalog.all("foods"):
		var id = str(food.id)
		var recovery = "饱食 +%d · 精力 +%d" % [food.hunger, food.energy]
		if food.get("health", 0) > 0: recovery += " · 健康 +%d" % food.health
		var box = _tile(grid, {"name": food.name, "species": id, "shape": "food", "color": "d6aa72"}, recovery + "\n" + food.get("description", "春来饭店常备菜。"))
		_button(box, "坐下吃一份  " + UITheme.money(food.price), func(): _do(func(): return ui.game.life.eat(id), "热饭下肚，精神好多了。"), food.price)

func _clinic() -> void:
	var d = ui.game.life.data
	ui._note(ui.content, "plus", "杏林医院 · 问诊", "健康 %d / 100 · %s\n治疗恢复健康并解除疾病，进食负责恢复饱食，二者需要分别照顾。" % [d.health, "生病中：体力消耗增加 40%" if d.sick else "目前没有疾病"])
	_button(ui.content, "接受治疗  " + UITheme.money(ui.game.life.treatment_price()), func(): _do(ui.game.life.heal, "治疗完成。记得按时吃饭和休息。"), ui.game.life.treatment_price())
	if CivicSystem.hearts_for(ui.game.state,"herbalist") >= 4:
		_button(ui.content,"纸符替身 · ¥75",func():_do(func():return ui.game.life.buy_remedy(true),"纸符会挡下一次致命伤。"),7500)
		_button(ui.content,"解毒香囊 · ¥38",func():_do(func():return ui.game.life.buy_remedy(false),"香囊会缓解下一次毒兽伤害。"),3800)
	var dressing = _tile(ui.content, {"name": "野外伤口包扎", "species": "firstaid", "shape": "food"}, "恢复 22 点健康。生病时需要接受完整治疗。")
	_button(dressing, "包扎擦伤  ¥45.00", func(): _do(ui.game.life.dress_wounds, "伤口包扎好了，已恢复一些健康。"), 4500, "目前健康已满" if d.health >= 100 else "")

func _expedition_kitchen() -> void:
	var life: LifeSystem = ui.game.life
	ui._note(ui.content,"wheat","谷仓与行囊都能备菜","龙鳌汤增加架势伤害。海鱼鱼脍加快一趟航程的操船与装填。冰莲羹使翻滚迟滞近敌。")
	if not life.is_unlocked("night_market"):
		ui.content.add_child(ui._label(life.lock_reason("night_market"),17))
		return
	if ui.game.farm.data.outputs.get("aurora_lotus",0) > 0:
		_button(ui.content,"极光冰莲羹 · 消耗谷仓极光冰莲",func():_craft(func():return life.cook_expedition_meal(-1),"极光冰莲羹已经备好。","cook"))
	for i in range(life.data.bag.size()):
		var index = i
		var item: Dictionary = life.data.bag[index]
		var species: String = item.get("species","")
		if species not in ["tiger_food","turtle_food","aurora_lotus"] and not (item.kind == "fish" and item.get("rarity",0)>=3): continue
		var dish = "龙鳌金裙汤" if species == "turtle_food" else ("极光鱼脍" if item.get("water","") == "salt" else ("极光冰莲羹" if species == "aurora_lotus" else "虎骨竹荪羹"))
		_button(ui.content,dish+" · "+item.name,func():_craft(func():return life.cook_expedition_meal(index),dish+"已经备好。","cook"))

func _housing() -> void:
	var home: EstateSystem = ui.game.life.home
	ui._note(ui.content,"shop","临川宅契 · 祖产逐进扩建","四档宅邸是永久产权。修好一进，才可扩建下一进。")
	var grid = ui._grid(ui.content,2,350)
	for house in LifeCatalog.all("houses"):
		var id: String = house.id
		var owned = int(house.tier)<=home.tier()
		var cost = UITheme.money(house.price)
		var box = _tile(grid,{"name":house.name,"shape":"house","color":"8ea794"},house.description)
		box.add_child(ui._label("宠物 %d · 鱼缸 %d · 摆件 %d"%[house.pets,house.tanks,house.decor],16,UITheme.MUTED))
		for material in house.get("materials",{}):
			box.add_child(ui._label("%s %d"%[LifeCatalog.materials()[material].name,house.materials[material]],16))
		_button(box,"已持有" if owned else "买断扩建 "+cost,func():
			ui._confirm("扩建 "+house.name,house.description+"。本次一次性支付 "+cost+" 和所列材料。","确认买断",func():
				var err = home.upgrade(id)
				ui._flash("扩建落成，可以进门参观。" if err.is_empty() else err,not err.is_empty())
				if err.is_empty() and ui.town.region=="home": ui.town.sync(ui.game.state,true)
				ui._refresh()),house.price,home.upgrade_error(id))
	_button(ui.content,"拿钥匙回家看看",func():ui._travel("home"))

func _home() -> void:
	var life = ui.game.life
	var d = life.data
	ui._note(ui.content, "shop", life.house().name, "%d 阶宅邸 · 永久产权 · 宠物 %d/%d · 鱼缸 %d" % [life.home.tier(), d.pets.size(), life.house().pets, d.tanks.size()])
	_tabs(["照看宠物", "家庭水族馆", "摆件与佩饰"], home_tab, func(i): home_tab = i)
	var house_controls = ui._row(ui.content)
	if life.home.tier()>=2:
		_button(house_controls,"装潢与换装",ui.home_pages.interior)
		_button(house_controls,"家具工谱",ui.home_pages.furnishings)
		_button(house_controls,"自动投食器",func():
			_do(life.home.refill_feeder if life.home.data.feeder else life.home.fit_feeder,"投食器已就绪。"))
	_button(house_controls,"游客留言簿",ui.home_pages.logbook)
	if home_tab == 0:
		if d.pets.is_empty(): ui._empty(ui.content, "leaf", "给一只小家伙留个位置", "在野外捕捉幼崽，再从行囊里选择“安置为宠物”。")
		var grid = ui._grid(ui.content, 2, 410)
		for i in range(d.pets.size()):
			var index = i
			var pet = d.pets[i]
			var display = pet.duplicate()
			display.name = pet.nickname
			var box = _tile(grid, display, "特性：%s · 饱食 %d · 亲密 %d\n饱食达到 30 时，特性为探索提供小幅帮助。" % [pet.trait, pet.hunger, pet.bond])
			if int(pet.bond)>=50:
				var following = life.home.data.companion_pet_uid==pet.uid
				_button(box,"在家休息" if following else "指定随行主宠",func():_do(func():return life.home.set_companion(-1 if following else index),"主宠随行状态已更新。"))
			_button(box, "喂一份饲料", func(): _do(func(): return life.feed_pet(index), "它开心地蹭了蹭你。"))
			_button(box, "回到携带笼", func(): _do(func(): return life.carry_pet(index), "已转回行囊，昵称与亲密度仍然保留。"))
			var row = ui._row(box)
			var name_input = LineEdit.new()
			name_input.text = pet.nickname
			name_input.max_length = 12
			name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_input)
			_button(row, "改名", func(): _do(func(): return life.rename_pet(index, name_input.text), "小家伙有了新名字。"))
	elif home_tab == 1:
		if life.home.tier()>=3:
			_button(ui.content,"建造全景生态深水巨缸 ¥680",func():_do(life.home.build_panorama,"水族长廊的全景巨缸已落成。"),68000,life.home.panorama_error())
		if not d.aquarium:
			_button(ui.content, "建造家庭水族馆 ¥600", func(): _do(life.build_aquarium, "家庭水族馆建好了，接下来挑选鱼缸。"), 60000)
			return
		var row = ui._row(ui.content)
		_button(row, "购买淡水缸 ¥200 · 3 条", func(): _do(func(): return life.buy_tank("fresh"), "淡水缸已放好。"), 20000)
		_button(row, "购买海水缸 ¥500 · 3 条", func(): _do(func(): return life.buy_tank("salt"), "海水缸已放好。"), 50000)
		for i in range(d.tanks.size()):
			var index = i
			var tank = d.tanks[i]
			var box = ui._column(ui._panel(ui.content), 10)
			box.add_child(ui._label("%02d 号%s · %d/%d 条 · 饲料 %d" % [i + 1, "全景生态巨缸" if tank.water=="mixed" else ("淡水缸" if tank.water == "fresh" else "海水缸"), tank.fish.size(), tank.capacity, tank.food], 22))
			if life.home.stowed(tank.uid):
				_button(box,"重新摆出鱼缸",func():
					life.home.data.objects.erase(tank.uid)
					life.home.refresh_sets()
					ui._refresh())
			else:
				_button(box,"近景观赏与造景",func():ui.home_pages.aquarium(index))
			_button(box, "添加鱼粮", func(): _do(func(): return life.feed_tank(index), "鱼粮已补满。"))
			if tank.fish.is_empty(): _button(box, "移除空缸（不返还购置费）", func(): _do(func(): return life.retire_tank(index), "空缸已移除，腾出了空间。"))
			for f in range(tank.fish.size()):
				var fi = f
				var fish = tank.fish[f]
				var fish_row = ui._row(box)
				_art(fish_row, fish, Vector2(70, 65))
				fish_row.add_child(ui._label("%s · %.1f cm · %s" % [fish.name, fish.size, UITheme.money(fish.value)], 17))
				_button(fish_row, "取回行囊", func(): _do(func(): return life.take_fish(index, fi), "鱼儿已转回行囊。"))
		ui._note(ui.content, "water", "分别养殖", "淡水与海水鱼必须分缸。有饲料时鱼会逐日长大，最大成长到入缸时的 1.5 倍。")
	else:
		for key in EstateSystem.SETS:
			var set_info: Array = EstateSystem.SETS[key]
			var matched = " · 已共鸣" if life.home.has_set(key) else ""
			var benefits = {"hunt":"精力上限 +20，荒野前三次完美弹反更强","sea":"航速 +12%，声呐金区加宽","curio":"藏家出价下限提高，古物多一条线索","warm":"宠物亲密翻倍，安眠必出高级吉梦"}
			var pieces: Array[String] = []
			for group in set_info.slice(1):
				var choices: Array[String] = []
				for id in group:
					var fallback = {"panorama":"深水巨缸","trophy":"领主印记"}.get(id,id)
					choices.append(LifeCatalog.find("furnishings",id).get("name",LifeCatalog.find("treasures",id).get("name",fallback)))
				pieces.append("/".join(choices))
			ui._note(ui.content,"gem",set_info[0]+matched," · ".join(pieces)+"\n"+benefits[key])
		for i in range(d.decor.size()):
			var index = i
			var box = _tile(ui.content, d.decor[i], "效果：" + effect_text(d.decor[i]))
			_button(box, "收回摆件", func(): _do(func(): return life.take_decoration(index), "摆件已收回行囊。"))
		for key in d.equipment:
			var slot = str(key)
			var box = _tile(ui.content, d.equipment[key], "效果：" + effect_text(d.equipment[key]))
			_button(box, "取下佩饰", func(): _do(func(): return life.unequip(slot), "佩饰已收回行囊。"))
		ui._note(ui.content, "gem", "把旅途带回家", "完美战利品可以在铁匠铺制作摆件和首饰；从行囊中放置或佩戴。宝物也能提供小幅功能效果。")

func _smith() -> void:
	ui._note(ui.content, "cut", "挑一件趁手的工具", "第一次垂钓买基础钓竿即可。升级或强化钓竿会加快收线。强化必定成功，+3 / +6 / +9 各解锁一档效果。")
	_weapon_smith()
	var grid = ui._grid(ui.content, 2, 420)
	for id in ["rod", "net", "axe", "pickaxe", "weapon"]:
		var tool = LifeCatalog.find("tools", id)
		var level: int = ui.game.wild.level(id)
		var e: int = ui.game.wild.enhancement(id)
		var box = _tile(grid, {"name": tool.name, "species": id, "shape": "tool", "color": "a4bab1" if level < 3 else "c7b4d3"}, "%s · 强化 +%d\n%s" % [["未拥有", "基础", "精制", "星纹"][level], e, ui.game.wild.affixes(id)])
		if level < 3: _button(box, ("购买 " if level == 0 else "提升等级 ") + UITheme.money(tool.prices[level]), func(): _do(func(): return ui.game.wild.buy_tool(id), "新工具已装备。"), tool.prices[level])
		if level > 0 and e < 9:
			var material = ui.game.wild.upgrade_material(id)
			_button(box, "强化：2 %s + %s" % [LifeCatalog.materials()[material].name, UITheme.money(8000 + e * 5000)], func(): _craft(func(): return ui.game.wild.enhance(id), "强化成功，工具词条已更新。","forge"), 8000 + e * 5000)
	ui._section(ui.content, "完美素材工坊", "gem")
	for recipe in LifeCatalog.all("recipes"):
		var id = str(recipe.id)
		var ingredients = "%d 份完美%s" % [recipe.count, "皮毛" if recipe.part == "fur" else "牙角"]
		for material in recipe.materials: ingredients += " · %s × %d" % [LifeCatalog.materials()[material].name, recipe.materials[material]]
		var box = _tile(ui.content, {"name": recipe.name, "shape": "treasure", "color": "d5b878"}, ingredients + "\n" + effect_text(recipe))
		_button(box, "制作 · 工费 ¥50", func(): _do(func(): return ui.game.wild.craft(id), "制作完成，在行囊里放置或佩戴吧。"), 5000)

func _field() -> void:
	var d = ui.game.life.data
	var selected = str(d.selected)
	if d.region not in HabitatPlan.REGIONS and d.region != "sea":
		ui._empty(ui.content, "leaf", "先去野外看看", "镇西通往竹影林，港区东侧通往芦湾湿地。按 M 可标记地图中的目标。")
		return
	if selected.begins_with("seed:"):
		var index = int(selected.substr(5))
		var crop = ui.game.wild.seed_at(d.region, index)
		if crop.is_empty():
			ui._note(ui.content, "leaf", "种子正在再生", "在野外沿路探索一会儿，再回来看看。")
			return
		var box = _tile(ui.content, crop, "适用%s · %d 级耕地 · 约 %d 天成熟\n采集后种子送入农庄，图鉴会记录发现地。" %
			[FarmSystem.SOILS[crop.soil].name, crop.level, crop.days])
		_button(box, "采摘种子", func():
			var error: String = ui.game.wild.forage(index)
			ui._flash(ui.game.wild.result if error.is_empty() else error, not error.is_empty())
			ui._return_town()
			ui._refresh(), 0, ui.game.life.guard(4))
	elif selected in ["wood", "ore", "fruit"]:
		var labels = {"wood": "林间伐木", "ore": "开采矿脉", "fruit": "采摘野果"}
		ui._note(ui.content, "leaf", labels[selected], "这里今天还可采集 %d 次 · 消耗 8 精力和 18 分钟。\n工具等级和强化词条会提升产出，稀有矿石可用于高阶强化。" % ui.game.wild.remaining_resource(selected))
		_button(ui.content, "开始" + labels[selected], func(): ui._activity(labels[selected], "gather", func(_score): return ui.game.wild.gather(selected), func(): return ui.game.wild.result, {"shape": "fruit" if selected == "fruit" else "treasure", "color": "b7ba9c"}))
	elif selected == "fish":
		_fishing()
	elif selected == "treasure":
		ui._note(ui.content, "gem", "沉船与古老遗迹", "这里可能藏着能出售的宝藏，也可能藏着带特殊效果的旧物。每次搜索消耗 14 精力与 40 分钟。")
		_button(ui.content, "搜寻遗落宝藏", func(): ui._activity("打开沉船的旧箱子", "treasure", func(_score): return ui.game.wild.explore(), func(): return ui.game.wild.result, {"shape": "treasure", "color": "d4b574"}))
	else:
		var animal: Dictionary = ui.game.wild.encounter(selected)
		if animal.is_empty():
			ui._empty(ui.content, "leaf", "它已不在这里", "回到地图寻找其他动物。继续在野外探索一会儿，会有新的动物出现。")
			return
		var temper = "幼崽，可捕捉并带回家" if animal.kind == "cub" else ("成年 · 会警戒并追击" if animal.get("aggressive", false) else "成年 · 温和")
		if animal.kind == "livestock":
			var info = LifeCatalog.find("livestock", animal.species)
			temper = "成年家畜 · 捕捉后需要 %d 级西郊牧场安置" % info.level
		var box = _tile(ui.content, animal, "%s · 特性 %s" % [temper, animal.trait])
		if animal.kind in ["cub", "livestock"] or (animal.get("tameable",false) and (animal.get("hp",999)<=animal.get("max_hp",100)*.35 or animal.get("stagger",0)>0)):
			for tier in range(1, 4):
				var trap = tier
				var supply = LifeCatalog.find("supplies", "trap%d" % tier)
				var chance: float = ui.game.wild.capture_chance(animal, trap)
				_button(box, "%s · %d%% 成功率 · 现有 %d" % [supply.name, roundi(chance * 100), d.supplies[supply.id]], func(): ui._activity("轻轻靠近 " + animal.name, "capture", func(_score): return ui.game.wild.capture(selected, trap), func(): return ui.game.wild.result, animal), 0, "捕捉器不足" if d.supplies[supply.id] < 1 else "")
		else:
			box.add_child(ui._label("回到地图：左键连击、右键弹反、Space 翻滚。压满架势后贴近左键处决。",17))
			_button(box,"返回实机战斗",ui._return_town)

func _fishing() -> void:
	var d = ui.game.life.data
	var location = HabitatPlan.NAMES.get(d.region, "海上渔场")
	ui._note(ui.content, "water", str(location) + " · 垂钓", "咬钩后连按空格收线，鱼松脱或超时就会跑掉。越稀有、越大的鱼越费力。\n鱼竿每次消耗 1 鱼饵和 10 精力，现有 %d 份鱼饵。渔网消耗 16 精力，一次收获 3 条。" % d.supplies.bait)
	var row = ui._row(ui.content)
	_button(row, "抛竿钓鱼", ui._cast_rod, 0, ui.game.wild.fishing_error("rod"))
	_button(row, "撒网捕鱼", func(): ui._activity("撒网捕鱼", "net", func(_score): return ui.game.wild.net_fish(), func(): return ui.game.wild.result), 0, ui.game.wild.fishing_error("net"))
	if not d.last_fishing.is_empty():
		ui._note(ui.content, "book", "上一次垂钓", "%s · %s · %.1f cm · %s" % ["钓到了" if d.last_fishing.landed else "跑鱼了", d.last_fishing.name, d.last_fishing.size, LifeCatalog.rarity(d.last_fishing.rarity)])

func _casino() -> void:
	var game = ui.game.casino
	var d = game.data
	ui._note(ui.content, "coin", "老实挣钱很枯燥吧", "这里使用娱乐筹码，长期收益为负。1 枚筹码 = ¥1；累计兑换上限为累计购入的 80%，赢钱不会变成生活收入。\n骰子：豹子通杀，猜中含本金返还 1.8 倍。简化单挑德州：双方等额下注，每轮可加注一次，结算抽水 15%。")
	ui._section(ui.content, "筹码 %d · 累计购入 %d · 已兑换 %d · 当前可兑换 %d" % [d.chips, d.bought, d.redeemed, game.redeemable()], "coin")
	var row = ui._row(ui.content)
	for amount in [100, 500]:
		var count = amount
		_button(row, "购入 %d 枚 ¥%d" % [count, count], func(): _do(func(): return game.buy(count), "娱乐筹码已到账。"), count * 100)
	_button(row, "兑换限额内筹码", func(): _do(game.redeem, "兑换完成。累计兑换始终低于累计投入。"))
	if not d.history.is_empty(): ui._note(ui.content, "book", "上一局", d.history)
	ui._section(ui.content,"筹码秘阁","relic")
	if not d.telegram.is_empty():
		ui._note(ui.content,"book","第 %d 天海运古玩电报"%d.telegram.day,"开盘 %+.1f%%，电报发出后锁定此轮报价。"%(d.telegram.change*100))
	if not d.active_dice.is_empty(): ui.content.add_child(ui._label("已装入下一局 · "+CasinoSystem.SECRET[d.active_dice][0],16))
	var shelves = ui._grid(ui.content,2,350)
	for id in CasinoSystem.SECRET:
		var key: String = id
		var entry: Array = CasinoSystem.SECRET[key]
		_button(shelves,"%s · %d 筹码"%entry,func():_do(func():return game.exchange_secret(key),"秘阁已交付。"),0,"筹码不足" if d.chips < entry[1] else "")
	ui._section(ui.content, "三骰猜大小", "gem")
	row = ui._row(ui.content)
	var stake = OptionButton.new()
	for amount in [10, 25, 50]: stake.add_item("%d 枚筹码" % amount)
	row.add_child(stake)
	for side in ["small", "big"]:
		var choice = str(side)
		_button(row, "猜小 4—10" if side == "small" else "猜大 11—17", func(): ui._activity("骰盅轻响", "dice", func(_score): return game.dice(choice, [10, 25, 50][stake.selected]), func(): return d.history, {"shape": "treasure", "color": "cbad79"}))
	ui._section(ui.content, "简化单挑德州扑克", "book")
	var round = d.round
	if round.is_empty() or round.finished: _button(ui.content, "开一局 · 底注 25 筹码", func(): _do(func(): return game.deal(25), "两张底牌已发出。"))
	if round.is_empty(): return
	var box = ui._column(ui._panel(ui.content), 10)
	box.add_child(ui._label("你的底牌", 18))
	_cards(box, round.player, 2)
	box.add_child(ui._label("公共牌 · 底池 %d" % (round.wager * 2), 18))
	_cards(box, round.board, 5 if round.finished else ([0, 3, 4, 5][mini(round.stage, 3)]))
	box.add_child(ui._label("庄家底牌", 18))
	_cards(box, round.dealer, 2 if round.finished else (1 if round.get("peek",false) else 0))
	if round.finished: box.add_child(ui._label(round.result, 18, UITheme.GOLD))
	else:
		row = ui._row(box)
		_button(row, "摊牌" if round.stage == 3 else "看牌 / 过牌", func(): _do(func(): return game.poker("check"), "牌局已推进。"))
		_button(row, "加注 %d" % round.stake, func(): _do(func(): return game.poker("raise"), "庄家跟注。"), 0, "本轮已加注" if round.raised else "")
		_button(row, "弃牌", func(): _do(func(): return game.poker("fold"), "这一局结束了。"))

func _cards(parent: Node, cards: Array, revealed: int) -> void:
	var row = ui._row(parent, 8)
	for i in range(cards.size()):
		var panel = ui._panel(row, UITheme.INK if i < revealed else UITheme.RAISED, 0, 10)
		panel.size_flags_horizontal = Control.SIZE_FILL
		panel.custom_minimum_size = Vector2(62, 68)
		var label = ui._label(CasinoSystem.card_text(int(cards[i])) if i < revealed else "◆", 27, UITheme.RED if i < revealed and int(int(cards[i]) / 13) in [1, 3] else UITheme.PAPER)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(label)

func _album() -> void:
	_tabs(["生灵图鉴", "鱼类图鉴", "宝物图鉴", "作物图鉴", "牧场图鉴"], book_tab, func(i): book_tab = i)
	var category = ["animals", "fish", "treasures", "plants", "livestock"][book_tab]
	var book = ui.game.life.data.collections[category]
	var entries = LifeCatalog.all("crops" if category == "plants" else category)
	if category == "plants": entries = [ui.game.farm.crop_info("wheat")] + entries
	ui._section(ui.content, "已发现 %d / %d" % [book.size(), entries.size()], "book")
	var grid = ui._grid(ui.content, 3, 310)
	for entry in entries:
		var known = book.has(entry.id)
		var art = entry.duplicate()
		art.name = entry.name if known else "尚未发现"
		art["unknown"] = not known
		var detail = LifeCatalog.rarity(entry.rarity) if entry.has("rarity") else ""
		if category == "animals": detail += " · " + str(HabitatPlan.NAMES[entry.habitat])
		if category == "plants":
			detail = "%s · %s\n%d 级耕地 · 约 %d 天成熟" % [HabitatPlan.NAMES.get(entry.get("habitat", ""), "农庄购种"), FarmSystem.SOILS[entry.soil].name, entry.level, entry.days]
		if category == "livestock":
			detail = "%s · %d 级牧场\n产物 %s · 每天 %d 牧草" % [HabitatPlan.NAMES[entry.habitat], entry.level, FarmSystem.produce_info(entry.produce).name if known else "待发现", entry.feed]
		if category == "fish":
			var waters = " / ".join(entry.get("habitats", []).map(func(region): return HabitatPlan.NAMES[region])) if entry.water == "fresh" else ["浅湾渔场", "珊瑚海域", "迷雾远海", "沉星海渊"][int(entry.depth)]
			detail += " · " + waters
		if known:
			var record = book[entry.id]
			if "星辉" in record.variants: art.variant = "星辉"
			detail += "\n第 %d 天发现 · %d 次记录" % [record.first_day, record.count]
			if category != "plants": detail += "\n异色：" + "、".join(record.variants)
			if category == "fish": detail += "\n最大 %.1f cm" % record.best_size
		_tile(grid, art, detail)

func antiques() -> void:
	for i in range(ui.game.life.data.bag.size()):
		var item=ui.game.life.data.bag[i]
		if item.kind!="antique_relic": continue
		var index=i
		var box=_tile(ui.content,item,"蒙尘古物 · 研究后可摆放或陈列")
		_button(box,"研究修复 ¥50",func():_do(func():return ui.game.antique.research_loot(index),"古物修复完成，可送回万物行展台。"),5000)
	ui.game.antique.refresh_cases()
	ui._section(ui.content,"今日蒙尘古物","relic","先除尘，再依包浆和底款议价。")
	var grid = ui._grid(ui.content,3,245)
	for i in range(ui.game.state.antique_cases.size()):
		var index = i
		var item: Dictionary = ui.game.state.antique_cases[i]
		var label = "尘封盲件" if item.sealed else "蒙尘古物 %02d"%(i+1)
		var box = _tile(grid,{"name":label,"shape":"treasure","color":"948671"},UITheme.money(item.price))
		_button(box,"已售" if item.sold else "拿近看看",func():ui.town_pages.inspect_antique(index),0,"已售" if item.sold else "")


func bag(selling: bool = false) -> void:
	var d = ui.game.life.data
	ui._section(ui.content, "探索行囊 %d / 60" % d.bag.size(), "crate")
	var categories = OptionButton.new()
	for text in ["全部", "装备武器", "战利品与收藏", "渔获与种子", "消耗补给"]: categories.add_item(text)
	categories.select(bag_tab)
	categories.item_selected.connect(func(i): bag_tab = i; bag_selection = ""; ui._refresh())
	ui.content.add_child(categories)
	if selling:
		_button(ui.content, "一键出售普通战利品", func(): _do(ui.game.life.sell_ordinary, "普通收获已出货，珍品与委托物品已保留。"))
	var materials: Array[String] = []
	for id in d.materials: materials.append("%s × %d" % [LifeCatalog.materials()[id].name, d.materials[id]])
	ui.content.add_child(ui._label(" · ".join(materials), 14, UITheme.MUTED))
	var entries: Array = []
	for source in ["inventory", "bag"]:
		var items: Array = ui.game.state.inventory if source == "inventory" else d.bag
		for i in range(items.size()):
			var item: Dictionary = items[i]
			var kind: String = item.kind
			var group = 1 if kind == "weapon" else (3 if kind in ["fish", "seed", "wheat"] else (4 if kind == "fruit" else 2))
			if bag_tab != 0 and group != bag_tab: continue
			entries.append({"source": source, "index": i, "item": item, "key": source + ":" + str(item.get("uid", item.get("id", i)))})
	if bag_tab in [0,1]:
		for id in ui.game.combat.data.weapons:
			var owned=ui.game.combat.data.weapons[id]
			var info=LifeCatalog.find("weapons",id)
			entries.append({"source":"weapons","index":0,"key":"weapon:"+id,"item":{"kind":"weapon","species":id,"weapon":true,"name":info.names[int(owned.tier)-1],"quality":"强化 +%d"%owned.enhance,"value":0,"rarity":int(owned.tier)+1}})
	if bag_tab in [0,3]:
		for id in ui.game.farm.data.seeds:
			if ui.game.farm.data.seeds[id]<=0:continue
			var item=ui.game.farm.crop_info(id).duplicate()
			item.merge({"kind":"seed","quantity":ui.game.farm.data.seeds[id],"value":0},true)
			entries.append({"source":"seeds","index":0,"key":"seed:"+id,"item":item})
	if bag_tab in [0,4]:
		for id in d.supplies:
			if d.supplies[id]<=0:continue
			var item=LifeCatalog.find("supplies",id).duplicate()
			item.merge({"kind":"supply","quantity":d.supplies[id],"value":0,"species":id},true)
			entries.append({"source":"supplies","index":0,"key":"supply:"+id,"item":item})
	var body: Container = VBoxContainer.new() if ui.size.x < 1120 else HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	ui.content.add_child(body)
	var grid = GridContainer.new()
	grid.name = "BagGrid"
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	if not entries.any(func(e): return e.key == bag_selection): bag_selection = entries[0].key if not entries.is_empty() else ""
	for entry in entries:
		var e: Dictionary = entry
		var item: Dictionary = e.item
		var tier: int = 5 if item.get("variant", "") == "星辉" or item.get("quality","") == "绝世" else (4 if item.get("quality","")=="完美" else (2 if item.get("quality","")=="完整" else int(item.get("rarity", 1))))
		var cell = Button.new()
		cell.custom_minimum_size = Vector2(68, 68)
		cell.tooltip_text = item.name
		cell.add_theme_stylebox_override("normal", UITheme.box(UITheme.SLOT_BG, 6, 2, UITheme.rarity_color(tier)))
		cell.pressed.connect(func(): bag_selection = e.key; ui._refresh())
		grid.add_child(cell)
		var art = PixelArt.new()
		art.specimen = item
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cell.add_child(art)
		var count = ui._label("×%d" % item.get("quantity", 1), 12)
		count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		count.offset_left = -34
		count.offset_top = -20
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if item.kind=="weapon" and item.species in [ui.game.combat.data.main,ui.game.combat.data.off]: count.text="装 ×1"
		cell.add_child(count)
		if tier==5 and not ui.less_motion:
			var frame: StyleBoxFlat=cell.get_theme_stylebox("normal")
			var glow=cell.create_tween().set_loops()
			glow.tween_property(frame,"border_color",UITheme.rarity_color(5).lightened(.4),1.2)
			glow.tween_property(frame,"border_color",UITheme.rarity_color(5),1.2)
	var detail = ui._column(ui._panel(body), 8)
	detail.name = "BagDetail"
	detail.get_parent().size_flags_stretch_ratio = .38
	grid.size_flags_stretch_ratio = .62
	if entries.is_empty():
		detail.add_child(ui._label("行囊轻轻的。到野外采集，把旅途带回家。", 16))
		return
	var e: Dictionary = entries.filter(func(entry): return entry.key == bag_selection)[0]
	_bag_detail(detail, e, selling)

func _bag_detail(box: Node, entry: Dictionary, selling: bool) -> void:
	var item: Dictionary = entry.item
	var index: int = entry.index
	_art(box, item, Vector2(112, 100))
	box.add_child(ui._label(item.name, 22, UITheme.rarity_color(int(item.get("rarity", 1)))))
	box.add_child(ui._label("%s · %s\n%s" % [item.get("quality", LifeCatalog.rarity(int(item.get("rarity", 1)))), item.get("variant", "原色"), item.get("description", "旅途收获，可出售或用于收藏与经营。")], 16))
	if item.kind=="weapon":
		_button(box,"装备为主武器",func():_do(func():return ui.game.combat.equip(item.species),"主武器已装备。"))
		_button(box,"装备为副武器",func():_do(func():return ui.game.combat.equip(item.species,true),"副武器已装备。"))
		return
	if item.kind in ["seed","supply"]:
		box.add_child(ui._label("种子已在农庄种子柜，补给可用对应数字快捷键。",16))
		if item.get("species","")=="medicine": _button(box,"使用伤药",func():_do(ui.game.life.use_medicine,"伤药恢复 28 HP。"))
		return
	if item.kind == "chart":
		box.add_child(ui._label("顺溪往东，石兽半沉进土，下面压着旧商道的暗窖。",16))
		_button(box,"展开拓片 · 追踪暗窖",func():
			var life: Dictionary = ui.game.life.data
			if life.wild_discoveries.has("wild:2"):
				ui._flash("这份拓片指向的暗窖已经找过。")
				return
			life.unique_rewards["river_rubbing"] = true
			ui._mark_area("wild")
			ui._update_quest())
		return
	if ui.game.showcase.eligible(item):
		_button(box,"放入万物行展台",func():_do(func():return ui.game.showcase.list_item(entry.source,index),"展品已上架，傍晚回万物行营业。"))
	if entry.source == "inventory":
		if (item.kind=="jade" and item.get("cut",false)) or item.get("id","")=="relic_mermaid_eye":
			_button(box,"摆进私家陈列",func():_do(func():return ui.game.life.place_item(index,"inventory"),"已摆进家宅。"))
		ui._inventory_row(box, index)
		return
	box.add_child(ui._label("收购估值 " + UITheme.money(item.value), 18, UITheme.GOLD))
	if selling:
		_button(box, "出售这件收获", func(): _do(func(): return ui.game.life.sell(index), "收获已换成生活费。"))
	elif item.kind == "fruit": _button(box, "吃掉 · 饱食 +%d" % item.nutrition, func(): _do(func(): return ui.game.life.eat_fruit(index), "果实酸甜，恢复体力。"))
	elif item.kind == "cub": _button(box, "安置为宠物", func(): _do(func(): return ui.game.life.adopt(index), "小家伙已在家里等你。"))
	elif item.kind == "livestock": _button(box, "安置进畜栏", func(): _do(func(): return ui.game.ranch.adopt(index), "家畜已安置。"), 0, ui.game.ranch.adopt_error(index))
	elif item.kind == "fish":
		var tanks = OptionButton.new()
		for t in range(ui.game.life.data.tanks.size()): tanks.add_item("%d号%s" % [t + 1, "全景巨缸" if ui.game.life.data.tanks[t].water=="mixed" else ("淡水缸" if ui.game.life.data.tanks[t].water=="fresh" else "海水缸")])
		box.add_child(tanks)
		_button(box, "放入鱼缸", func(): _do(func(): return ui.game.life.put_fish(index, tanks.selected), "鱼儿住进了新家。"), 0, "先在家里建水族馆并购买鱼缸" if ui.game.life.data.tanks.is_empty() else "")
	elif item.kind=="trophy" and item.get("boss",false):
		_button(box,"摆进私家陈列",func():_do(func():return ui.game.life.place_item(index),"领主战利品已摆进家宅。"))
	elif item.kind in ["treasure", "crafted"]:
		box.add_child(ui._label(effect_text(item), 16))
		_button(box, "放在家里" if item.get("slot", "relic") == "decor" else "佩戴 / 装备", func(): _do(func(): return ui.game.life.place_item(index), "物品效果已生效。"))

static func effect_text(item: Dictionary) -> String:
	var names = {"capture": "捕捉概率", "ore": "稀有矿物概率", "fish": "稀有鱼概率", "quality": "完美战利品概率", "harvest": "奇异果实概率", "find": "宝藏发现概率", "rest": "休息恢复健康"}
	var effect = item.get("effect", "")
	return "%s +%s" % [names.get(effect, "收藏价值"), str(item.get("bonus", 0)) if effect == "rest" else "%d%%" % roundi(item.get("bonus", 0) * 100)]

func _weapon_smith() -> void:
	var owned_weapons: Dictionary = ui.game.combat.data.weapons
	var forged = LifeCatalog.all("weapons").filter(func(spec): return int(owned_weapons.get(spec.id,{}).get("tier",0)) > 0)
	var rack = ui._row(ui._panel(ui.content,UITheme.WOOD_DARK,8,6))
	var dye = bool(ui.game.combat.data.get("lantern_dye",false))
	for spec in forged:
		var tier = int(owned_weapons[spec.id].tier)
		var art = PixelArt.new()
		art.specimen = {"weapon":true,"species":spec.id,"name":spec.names[tier-1],"lantern_dye":dye}
		art.tooltip_text = spec.names[tier-1]
		art.custom_minimum_size = Vector2(52,57)
		rack.add_child(art)
	if ui.game.festivals.data.bought.has("skin"):
		rack.add_child(ui._button("收起朱雀夜纹" if dye else "启用朱雀夜纹","leaf",func():
			ui.game.combat.data.lantern_dye = not dye
			ui._refresh()))
	ui._section(ui.content,"五系兵器 · 三阶锻造与 +9 强化","cut")
	var grid = ui._grid(ui.content,2,360)
	for info in LifeCatalog.all("weapons"):
		var id: String = info.id
		var owned: Dictionary = ui.game.combat.data.weapons.get(id,{"tier":0,"enhance":0})
		var title: String = info.names[maxi(0,int(owned.tier)-1)]
		var box = _tile(grid,{"name":title,"shape":"tool","species":id},"%s · %d 阶 · 强化 +%d" % [info.skill,owned.tier,owned.enhance])
		var forms = {"katana":"三次命中积刃心，长按后松手居合。完美弹反后可瞬发。",
			"hammer":"长按三段蓄势。第三响后松手触发完美震地。",
			"daggers":"命中留霜纹，穿身翻滚或 R 引爆。",
			"bow":"合环时松手贯星。翻滚后加快拉弦。","gun":"四发符匣。亮格按 R 换入强化弹。"}
		box.add_child(ui._label(forms[id],15,UITheme.MUTED))
		if owned.tier<3: _button(box,"锻造下一阶 " + UITheme.money(info.prices[int(owned.tier)]),func(): _craft(func(): return ui.game.combat.forge(id),"兵器锻造完成。","forge"),info.prices[int(owned.tier)])
		if owned.tier>0:
			_button(box,"装备为主武器",func(): _do(func(): return ui.game.combat.equip(id),"主武器已更换。"))
			_button(box,"装备为副武器",func(): _do(func(): return ui.game.combat.equip(id,true),"副武器已更换。"))
			if ui.game.civic.bundle_complete("forge"): _button(box,"高炉副词条重铸",func():_do(func():return ui.game.combat.reforge(id),"副词条已重铸。"))
			_button(box,"材料强化 +"+str(owned.enhance+1),func(): _craft(func(): return ui.game.combat.enhance(id),"强化成功。","forge"))
			if int(owned.tier) >= 2:
				var inlay: Dictionary = owned.get("inlay",{})
				box.add_child(ui._label("奇物槽 · "+inlay.get("name","空"),15,UITheme.MUTED))
				for i in range(ui.game.life.data.bag.size()):
					var index = i
					var item: Dictionary = ui.game.life.data.bag[i]
					var species: String = item.get("species","")
					if item.kind == "treasure" and (species in ["mirror","dragon_pearl"] or species.begins_with("sea_king_")):
						_button(box,"镶入 "+item.name,func():_craft(func():return ui.game.combat.socket_relic(index,id),"奇物入槽。","forge"))

func showcase() -> void:
	var shop=ui.game.showcase
	ui._note(ui.content,"shop","万物行 Lv.%d · 展台 %d/%d"%[shop.data.level,shop.data.slots.size(),shop.capacity()],"祖产老铺免租，阁楼小床可休息。珍品溢价 1.15—1.65 倍；当日成交后不可重复营业。")
	_button(ui.content,"敲锣开市 · 藏家竞价",ui._open_market,0,"展台空置或今日已收市" if shop.data.slots.is_empty() or shop.data.settled == ui.game.state.day else "")
	if shop.data.level<3: _button(ui.content,"扩建实体展台",func():_do(shop.upgrade,"万物行展台扩容。"))
	_button(ui.content,"一键出售普通战利品",func():_do(ui.game.life.sell_ordinary,"普通战利品已出货。"))
	for i in range(shop.data.slots.size()):
		var index=i
		var slot=shop.data.slots[i]
		var box=_tile(ui.content,slot.item,"标价 "+UITheme.money(slot.asking))
		_button(box,"撤回祖产仓库",func():_do(func():return shop.take_back(index),"展品已撤下。"))
	for line in shop.data.report: ui.content.add_child(ui._label(line,17,UITheme.GREEN))
	ui._section(ui.content,"商会三期账单","book")
	var debt=ui.game.state.get("debt_plan",{})
	ui.content.add_child(ui._label("未偿债务 %s · 累计还款 %s"%[UITheme.money(ui.game.state.debt),UITheme.money(debt.get("paid",0))],18))
	for bill in ui.game.state.cfg.debt_installments: ui.content.add_child(ui._label("第 %d 天 · 累计应还 %s"%[bill.day,UITheme.money(bill.cumulative)],16))
	if debt.get("overdue",false): ui.content.add_child(ui._label(debt.notice,17,UITheme.RED))
	var amount=SpinBox.new()
	amount.min_value=1
	amount.max_value=maxf(1,minf(ui.game.state.cash,ui.game.state.debt)/100.0)
	amount.step=.01
	amount.prefix="¥"
	amount.value=amount.max_value
	ui.content.add_child(amount)
	_button(ui.content,"偿还商会债务",func():_do(func():return shop.repay(roundi(amount.value*100)),"商会已收妥还款。"))

func warehouse() -> void:
	ui._note(ui.content,"crate","万物行祖产仓库","篝火信鸽与返镇远征收获都在这里。原石领取后可带到原石铺切割，古物送古玩斋修复。")
	var grid=ui._grid(ui.content,2,340)
	for i in range(ui.game.life.data.warehouse.size()):
		var index=i
		var item=ui.game.life.data.warehouse[i]
		var box=_tile(grid,item,"估值 "+UITheme.money(item.get("value",0)))
		_button(box,"领取到行囊 / 原石仓",func():_do(func():return ui.game.showcase.claim_warehouse(index),"已领取收获。"))
		if ui.game.showcase.eligible(item): _button(box,"放入万物行展台",func():_do(func():return ui.game.showcase.list_item("warehouse",index),"珍品已上架。"))

func _night_market() -> void:
	var life=ui.game.life
	ui._note(ui.content,"wheat","春来饭店 · 晚市合伙","四道今日招牌备菜，收市自动售空；分成 2.2—3.5 倍于杂铺收购价。")
	if not life.is_unlocked("night_market"):
		ui.content.add_child(ui._label(life.lock_reason("night_market"),17))
		return
	if FestivalSystem.scheduled("feast",int(ui.game.state.day)):
		_note_feast(ui.game.state.day)
	for i in range(4):
		var index=i
		var box=ui._column(ui._panel(ui.content),6)
		box.add_child(ui._label("招牌槽 %d · %s"%[i+1,life.data.night_market.slots[i].name if i<life.data.night_market.slots.size() else "待备菜"],18))
		if i<life.data.night_market.slots.size(): _button(box,"取回食材",func():_do(func():return life.night_take_back(index),"食材已取回。"))
	for i in range(life.data.bag.size()):
		var index=i
		var item=life.data.bag[i]
		if item.kind in ["fish","fruit","ingredient"]: _button(ui.content,("主题 ×4 · " if FestivalSystem.featured(item,int(ui.game.state.day)) else "供货 · ")+item.name,func():_do(func():return life.night_supply(index),"老板娘已收下今日食材。"))
		if item.get("species","") in ["tiger_food","aurora_lotus"] or item.kind == "fish" and item.get("rarity",0) >= 3:
			_button(ui.content,"制成远征秘膳 · " + item.name,func():_do(func(): return life.cook_expedition_meal(index),"秘膳已备好，本趟远征生效。"))
	ui.content.add_child(ui._label(life.data.night_market.report,17,UITheme.GREEN))


func _note_feast(day: int) -> void:
	ui._note(ui.content,"wheat",FestivalSystem.THEMES[FestivalSystem.feast_theme(day)],"今日符合主题的招牌食材按估值 4 倍结算。")
