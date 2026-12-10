extends "res://tests/gui_drive.gd"

func _ready() -> void:
	get_window().size = Vector2i(1280, 800)
	Engine.max_fps = 60
	take_shots = "--shots" in OS.get_cmdline_user_args()
	ui = load("res://scenes/main.tscn").instantiate()
	add_child(ui)
	await _frames()
	ui.game.save = SaveManager.new("user://tests/life-ui-saves")
	ui.new_game(20261113)
	ui.game.life.set_free_mode(true)
	ui.game.state.cash=1200000
	ui.audio.enabled = false
	_check(ui.town_view.stretch_shrink == 1 and ui.town_labels.get_viewport() == ui.get_viewport(), "地点与 E 提示使用屏幕分辨率")
	var legacy = ui.game.state.duplicate(true)
	legacy.life["town_layout"] = 0
	legacy.life.region = "district"
	legacy.life.positions.district = [365, 244]
	ui.town.sync(legacy, true)
	_check(legacy.life.region == "market" and ui.town.player == TownPlan.EAST_SPAWN, "旧生活街存档迁入统一小镇")
	ui.town.sync(ui.game.state, true)
	_check_paths()
	ui._update_quest()
	_check(ui.quest_label.text.contains("林口失货") and ui.town.guide_page == 13, "新手进入城镇显示祖产与竹林微教学目标")
	await _frames()
	await _shot("life-market")
	_walk_to(TownPlan.EAST_SPAWN)
	_check(ui.town.region == "market" and ui.town.player.distance_to(TownPlan.EAST_SPAWN) < 8, "主街直接步行连通生活设施")
	await _shot("life-district")
	ui.game.life.data.materials.wood = 30
	await _visit(9)
	await _click("买断扩建 ¥1500")
	await _click("确认买断")
	_check(ui.game.life.data.house == "cottage" and ui.game.life.data.paid_until==0, "宅契界面一次买断两进宅")
	await _shot("life-housing")
	await _key(KEY_ESCAPE)
	await _visit(6)
	for i in range(5): await _click("购买 ¥230")
	await _click("购买 ¥10")
	await _click("购买 ¥20")
	await _key(KEY_ESCAPE)
	await _visit(11)
	await _shot("life-blacksmith")
	for cost in ["¥200", "¥80", "¥150", "¥60", "¥100"]:
		await _click("购买 " + cost)
	_check(ui.game.wild.level("weapon") == 1 and ui.game.wild.level("net") == 1, "铁匠铺工具装备成功")
	await _key(KEY_ESCAPE)
	await _visit(7)
	await _click("坐下吃一份  ¥45")
	_check(ui.game.life.data.hunger > 90, "饭店用餐实际恢复饱食")
	await _key(KEY_ESCAPE)
	ui.game.life.data.health = 35
	ui.game.life.data.sick = true
	await _visit(8)
	await _click("接受治疗")
	_check(not ui.game.life.data.sick, "医院界面治疗疾病")
	await _key(KEY_ESCAPE)
	await _take_path("wild")
	await _frames()
	await _shot("life-wild")
	await _wild_encounter()
	var attempts = 0
	while ui.game.life.data.bag.filter(func(i): return i.kind == "cub").is_empty() and attempts < 5:
		var cubs = ui.game.wild.residents("wild").filter(func(i): return i.kind == "cub")
		if cubs.is_empty(): break
		var animal = cubs[0]
		ui.town.player = Vector2(animal.x, animal.y)
		await _key(KEY_E)
		await _shot("life-capture")
		await _click("星纹捕捉器")
		await _key(KEY_ESCAPE)
		_check(ui.modal is ActivityOverlay and ui.modal.resolved, "捕捉揭晓过程只结算一次")
		await _click("收好，继续")
		await _key(KEY_ESCAPE)
		attempts += 1
	var cub_count = ui.game.life.data.bag.filter(func(i): return i.kind == "cub").size()
	_check(cub_count == 1, "通过界面捕获幼崽")
	await _key(KEY_B)
	await _select_bag("cub")
	await _click("安置为宠物")
	_check(ui.game.life.data.pets.size() == 1, "行囊里的幼崽可安置回家")
	await _key(KEY_ESCAPE)
	var ore = ui.town.places.filter(func(p): return p.get("selected", "") == "ore")[0]
	ui.town.player = ore.door
	await _key(KEY_E)
	_check(ui.game.life.data.materials.ore > 0 and not ui.shop_open and not is_instance_valid(ui.modal), "采矿直接入库且不打开弹窗")
	await _field_visit("fish")
	await _click("抛竿钓鱼")
	await _shot("life-fishing")
	for i in range(26):
		if ui.modal.resolved: break
		await _key(KEY_SPACE)
	_check(ui.modal.resolved and ui.game.life.data.last_fishing.get("landed", false), "连续按空格成功收线")
	await _shot("field-fish-caught")
	await _click("收好，继续")
	_check(ui.game.life.data.bag.any(func(i): return i.kind == "fish" and i.water == "fresh"), "真实界面钓到河鱼")
	var amount = ui.game.life.data.bag.size()
	await _click("抛竿钓鱼")
	var escaped_name: String = ui.game.wild.hooked_fish.name
	ui.modal.reel_progress = 0.03
	await _frames()
	_check(ui.modal.resolved and ui.modal.result_text.text.contains(escaped_name) and ui.game.life.data.bag.size() == amount, "停按跑鱼时显示鱼名，行囊不增加")
	await _shot("field-fish-escape")
	await _click("收好，继续")
	await _key(KEY_ESCAPE)
	await _take_path("meadow")
	await _walk_and_shot(Vector2(1760, 1000), "field-meadow")
	await _take_path("snow")
	await _walk_and_shot(Vector2(800, 1000), "field-snow")
	await _take_path("meadow")
	await _take_path("wild")
	await _take_path("market")
	ui._travel("home")
	await _frames()
	await _visit(10)
	await _click("喂一份饲料")
	_check(ui.game.life.data.pets[0].bond == 5, "居家宠物喂养")
	await _click("家庭水族馆")
	await _click("建造家庭水族馆")
	await _click("购买淡水缸")
	await _click("购买海水缸")
	await _key(KEY_ESCAPE)
	await _key(KEY_B)
	await _select_bag("fish")
	await _frames()
	await _click("放入鱼缸")
	_check(ui.game.life.data.tanks[0].fish.size() == 1, "行囊河鱼可以放入淡水缸")
	await _key(KEY_ESCAPE)
	await _shot("life-home")
	ui.town.player = Vector2(443, 339)
	await _shot("town-home-prompt")
	ui._travel("market")
	await _frames()
	await _take_path("harbor")
	await _shot("expansion-harbor")
	await _visit(12)
	await _click("船坞")
	await _click("购买 ¥900")
	await _shot("life-harbor")
	await _click("登船")
	await _click("浅湾渔场")
	_check(ui.town.region == "sea", "选航线后驾驶船只出海")
	await _shot("life-sea")
	await _field_visit("fish")
	await _click("撒网捕鱼")
	await _click("收网！")
	await _click("收好，继续")
	_check(ui.game.life.data.bag.filter(func(i): return i.kind == "fish" and i.water == "salt").size() == 3, "海上渔网捕获三条海鱼")
	await _key(KEY_ESCAPE)
	ui.town.player = SeaPlan.salvage_points("coast")[0]
	await _key(KEY_R)
	await _key(KEY_E)
	_check(ui.modal is SalvageRing, "声呐显露的沉船可用机械抓钩打捞")
	if ui.modal is SalvageRing:
		ui.modal.elapsed = 1.30
		await _key(KEY_SPACE)
	_check(ui.game.life.data.resource_uses.get("treasure_coast", 0) == 1, "海上遗迹探索消耗次数")
	await _key(KEY_ESCAPE)
	ui._travel("district")
	await _frames()
	await _visit(14)
	await _shot("life-casino")
	await _click("购入 100 枚")
	await _click("猜大")
	await _key(KEY_ESCAPE)
	await _click("收好，继续")
	await _click("开一局")
	for i in range(3): await _click("看牌 / 过牌")
	await _shot("life-poker")
	await _click("摊牌")
	_check(ui.game.casino.data.round.finished, "牌桌可完成德州摊牌")
	await _click("兑换限额内筹码")
	_check(ui.game.casino.data.redeemed <= 80, "界面兑换不突破投入上限")
	await _key(KEY_ESCAPE)
	await _key(KEY_J)
	_check(ui.current_page == 15, "图鉴快捷键")
	await _shot("life-album")
	await _click("鱼类图鉴")
	_check(ui.game.life.data.collections.fish.size() >= 2, "图鉴记录河鱼与海鱼")
	await _key(KEY_ESCAPE)
	await _visit(6)
	await _click("出售收获")
	var count = ui.game.life.data.bag.size()
	await _select_bag("fish")
	await _click("出售这件收获")
	_check(ui.game.life.data.bag.size() == count - 1, "商店收购并从行囊移除")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _click("保存进度")
	await _key(KEY_ESCAPE)
	await _click("读取存档")
	await _click("确认读档")
	_check(ui.game.life.data.pets.size() == 1 and ui.game.life.data.tanks[0].fish.size() == 1, "二期游玩存读后宠物与鱼不丢失")
	await _expansion()
	get_window().size = Vector2i(960, 640)
	ui._toggle_font()
	await _frames()
	for page in range(6, 22):
		ui._navigate(page)
		await _frames()
		_check(ui.content.get_combined_minimum_size().x <= ui.content_scroll.size.x + 2, "二期页面大字小窗口无横向溢出 " + str(page))
	await _shot("life-small-album")
	ui._return_town()
	ui._travel("home")
	ui.town.player = Vector2(443, 339)
	await _shot("town-small-prompt")
	print("二期界面验证：%d 通过，%d 失败" % [passed, failed])
	get_tree().quit(1 if failed else 0)

func _expansion() -> void:
	ui.new_game(20261113)
	ui.game.life.set_free_mode(true)
	ui.game.state.cash=1200000
	await _frames()
	await _key(KEY_F)
	_check(ui.marked_area == "ranch" and ui.town.guide_page == 3, "按 F 从中心街标记农庄")
	await _take_path("ranch")
	await _visit(3)
	await _click("种苜蓿牧草")
	_check(ui.game.farm.data.plots[0].crop == "hay", "农庄原生界面播种牧草")
	await _key(KEY_ESCAPE)
	await _walk_and_shot(Vector2(412, 310), "expansion-ranch")
	await _visit(16)
	await _click("建造畜栏")
	_check(ui.game.ranch.capacity() == 4, "牧场原生界面建造畜栏")
	await _key(KEY_ESCAPE)
	await _take_path("market")
	await _take_path("wild")
	await _take_path("meadow")
	await _take_path("gobi")
	await _walk_and_shot(Vector2(1760, 1000), "expansion-gobi")
	await _take_path("desert")
	var seed = ui.town.targets().filter(func(p): return p.has("crop"))[0]
	_walk_to(seed.door)
	await _key(KEY_E)

	_check(ui.game.farm.data.seeds.has(seed.crop) and not ui.shop_open, "沙漠种子从地图采摘进入种子柜")
	await _shot("expansion-desert")
	await _take_path("gobi")
	await _take_path("meadow")
	await _take_path("wild")
	await _take_path("market")
	await _take_path("civic")
	await _walk_and_shot(Vector2(406, 338), "expansion-civic")
	ui.game.life.data.minute = 480
	await _frames()
	var contacts = ui.game.civic.data.offers.map(func(order): return "npc:"+order.npc)
	var resident = ui.town.targets().filter(func(p): return p.get("selected", "") in contacts)[0]
	_walk_to(resident.door)
	await _key(KEY_E)
	_check(is_instance_valid(ui.modal) and _text_has(ui.modal, resident.title), "靠近当班镇民打开好感与赠礼")
	await _click("看看居民委托")
	_check(ui.current_page == 17 and _text_has(ui.content, resident.title), "靠近轮换居民打开对话与委托")
	await _click("接受委托")
	_check(ui.game.civic.data.active.size() == 1, "居民委托从对话进入已接列表")
	await _key(KEY_ESCAPE)
	await _visit(18)
	_check(_text_has(ui.content, "完成 2 件居民委托") and _find_button("登记竞选").disabled, "首日可查议事会里程碑和报名资格")
	await _shot("expansion-election")
	await _key(KEY_ESCAPE)
	await _take_path("harbor")
	await _take_path("wetland")
	await _walk_and_shot(Vector2(800, 1000), "expansion-wetland")
	await _take_path("harbor")
	await _visit(12)
	await _click("船坞")
	await _click("购买 ¥900")
	await _click("航运商会")
	await _click("装货并接单")
	await _click("登船")
	await _click("浅湾渔场")
	var cargo = ui.town.places.filter(func(p): return p.get("selected", "") == "cargo")[0]
	_walk_to(cargo.door)
	await _key(KEY_E)
	await _click("交付货箱")
	_check(ui.game.voyage.data.order.is_empty() and ui.game.voyage.data.delivered.has("coast"), "驾驶到海上货栈执行运输委托")
	await _key(KEY_ESCAPE)
	await _take_path("harbor")

func _visit(page: int) -> void:
	var matches = ui.town.places.filter(func(p): return p.page == page and not p.has("region"))
	_check(not matches.is_empty(), "地图上存在场所 " + str(page))
	if matches.is_empty(): return
	_walk_to(matches[0].door)
	_check(ui.town.player.distance_to(matches[0].door) < 6, "步行到达店门 " + str(page))
	if page == 9: await _shot("town-inn-prompt")
	await _key(KEY_E)
	_check(ui.shop_open and ui.current_page == page, "靠近按 E 进入场所 " + str(page))

func _field_visit(selected: String) -> void:
	var place = ui.town.places.filter(func(p): return p.get("selected", "") == selected)[0]
	ui.town.player = place.door
	await _key(KEY_E)
	_check(ui.shop_open and ui.current_page == 13 and ui.game.life.data.selected == selected, "野外互动入口：" + selected)

func _walk_and_shot(target: Vector2, filename: String) -> void:
	_walk_to(target)
	await _shot(filename)

func _wild_encounter() -> void:
	var local = ui.game.wild.residents("wild")
	var gentle: Dictionary = local[0]
	var start = Vector2(gentle.x, gentle.y)
	await _advance_wildlife(0.35)
	_check(Vector2(gentle.x, gentle.y).distance_to(start) > 1.0, "野外动物实际巡游")
	var predator: Dictionary = local.filter(func(a): return a.aggressive)[0]
	var safe: Vector2 = ui.town.player
	ui.town.player = Vector2(predator.x + 10.0, predator.y)
	var health: float = ui.game.life.data.health
	await _advance_wildlife(0.12)
	var alert: float = ui.town.animal_motion.get(predator.uid, {}).get("alert", -1.0)
	_check(alert > 0.0 and ui.game.life.data.health == health, "凶猛动物靠近先警告")
	await _shot("field-warning")
	await _advance_wildlife(1.25)
	_check(ui.game.life.data.health < health, "一直站在警戒动物身边会被攻击")
	ui.town.player = safe

func _advance_wildlife(seconds: float) -> void:
	if DisplayServer.get_name() == "headless" or get_window().has_focus():
		await get_tree().create_timer(seconds).timeout
		return
	# Capture runners can render in an inactive window while gameplay is paused.
	for step in range(ceili(seconds * 60)):
		ui.game.wild.tick(1.0 / 60, ui.town.player)
		ui.town._tick_animals(1.0 / 60)

func _check_paths() -> void:
	ui.game.life.data.house = "cottage"
	for region in ["market", "home"] + DistrictPlan.NAMES.keys() + HabitatPlan.REGIONS + ["coast", "reef", "abyss", "star"]:
		var sea = region in ["coast", "reef", "abyss", "star"]
		ui.game.life.data.region = "sea" if sea else region
		if sea: ui.game.life.data.route = region
		ui.town.sync(ui.game.state, true)
		for place in ui.town.targets():
			ui.town.guide(place.page, place.door, place.title)
			ui.town._update_route(1.0)
			_check(not ui.town.guide_path.is_empty() and ui.town.guide_path[-1].distance_to(place.door) < 25, "步行连通：" + place.title)

	ui.game.life.data.house = ""
	ui.game.life.data.region = "market"
	ui.game.life.data.route = "coast"
	ui.town.sync(ui.game.state, true)

func _select_bag(kind: String) -> void:
	for item in ui.game.life.data.bag:
		if item.kind!=kind:continue
		for cell in _nodes_of(ui.content,"Button"):
			if cell.tooltip_text==item.name:
				await _click("网格 · "+item.name,cell)
				return
	_check(false,"行囊网格中存在 "+kind)
