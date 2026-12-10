extends Node

var passed = 0
var failed = 0

func _ready() -> void:
	var game = Game.new(404)
	game.save = SaveManager.new("user://tests/combat-saves")
	game.start_day()
	check(game.save.directory == "user://tests/combat-saves", "战斗验证使用隔离存档")
	check(UITheme.box(Color.WHITE, 8).corner_radius_top_left == 8, "圆角样式遵循传入半径")
	check(UITheme.rarity_color(5) == Color("9b52c7"), "星辉品质色阶")
	_business_checks()
	_combat_checks()
	_expedition_checks()
	_expanded_maps(game)
	_wayfinding_checks()
	await _ui_checks()
	var fruit = {"kind": "fruit", "rarity": 1, "quality": "普通"}
	check(game.life.ordinary_saleable(fruit), "普通野果可批量出售")
	game.civic.data.active.append({"task": "fruit"})
	check(not game.life.ordinary_saleable(fruit), "居民委托物品自动锁定")
	check(not game.life.ordinary_saleable({"kind": "trophy", "quality": "完美"}), "完美战利品自动锁定")
	print("战斗与经营验证：%d 通过，%d 失败" % [passed, failed])
	get_tree().quit(1 if failed else 0)

func check(ok: bool, title: String) -> void:
	if ok:
		passed += 1
		print("PASS " + title)
	else:
		failed += 1
		push_error("FAIL " + title)

func _ui_checks() -> void:
	var ui = load("res://scenes/main.tscn").instantiate()
	add_child(ui)
	ui.game.save = SaveManager.new("user://tests/combat-saves/ui")
	ui.game.life.set_free_mode(true)
	for viewport_size in [Vector2i(1280, 800), Vector2i(960, 640)]:
		get_window().size = viewport_size
		for i in range(8): await get_tree().process_frame
		var area = 0.0
		for control in [ui.hud, ui.layout.get_node("Clock"), ui.layout.get_node("QuickBar")]:
			area += control.size.x * control.size.y
		check(area / (viewport_size.x * viewport_size.y) <= 0.15, "常驻 HUD 占屏不超过 15% " + str(viewport_size))
	ui._map_menu()
	check(ui.modal.find_child("WorldMapView", true, false) != null or ui.modal.find_children("*", "Control", true, false).any(func(n): return n is WorldMapView), "M 舆图使用可视化拓扑控件")
	ui._close_modal()
	ui.town.player = TownPlan.SIGNPOSTS[0].pos
	ui.town.interact()
	check(is_instance_valid(ui.modal), "靠近实体路牌按 E 打开方向签")
	ui._close_modal()
	ui._navigate(0)
	for i in range(8): await get_tree().process_frame
	check(ui.content.find_child("BagGrid", true, false).columns == 6, "行囊使用六列网格")
	ui._return_town()
	ui._travel("wild")
	var site = ui.town.places.filter(func(p): return p.get("selected", "") == "fruit")[0]
	ui.town.player = site.door
	var count = ui.game.life.data.bag.size()
	ui.town.interact()
	check(ui.game.life.data.bag.size() == count + 2 and not ui.shop_open and ui.town.enabled, "清晨 E 即时采得两份野果且地图保持操作")
	ui.town.facing = Vector2.RIGHT
	ui.mouse_aim = false
	var enemy = _enemy(ui.game,100,1000)
	enemy.x = ui.town.player.x+45
	enemy.y = ui.town.player.y
	ui.game.life.data.encounters.append(enemy)
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = ui.get_viewport_rect().size/2
	click.pressed = true
	get_viewport().push_input(click,true)
	for i in range(4): await get_tree().process_frame
	check(enemy.hp<100 and ui.game.combat.data.qi>=8,"实机鼠标左键命中并积攒灵气")
	var key = InputEventKey.new()
	key.keycode=KEY_SPACE
	key.pressed=true
	get_viewport().push_input(key,true)
	check(ui.game.combat.data.iframe>0,"实机 Space 触发翻滚无敌帧")
	get_window().size=Vector2i(960,640)
	ui._toggle_font()
	ui.game.life.set_free_mode(true)
	for page in range(MainUI.PAGES.size()):
		ui._navigate(page)
		for i in range(6): await get_tree().process_frame
		check(ui.content.get_combined_minimum_size().x<=ui.content_scroll.size.x+2,"v0.4 全页面 960×640 大字无溢出 "+str(page))
	for view in [1,2]:
		ui.home_view=view
		ui._navigate(0)
		for i in range(6):await get_tree().process_frame
		check(ui.content.get_combined_minimum_size().x<=ui.content_scroll.size.x+2,"万物行新页签大字无溢出 "+str(view))
	ui.life_pages.food_tab=1
	ui._navigate(7)
	for i in range(6):await get_tree().process_frame
	check(ui.content.get_combined_minimum_size().x<=ui.content_scroll.size.x+2,"晚市四槽供货大字无溢出")
	ui.queue_free()
	await get_tree().process_frame

func _wayfinding_checks() -> void:
	check(TownPlan.SIGNPOSTS.size() == 4, "中心街四座主路牌")
	for region in ["market"] + DistrictPlan.NAMES.keys() + HabitatPlan.REGIONS:
		for sign in WorldSignpost.signs(region):
			var valid: bool = TownPlan.walkable(sign.pos) if region == "market" else (DistrictPlan.walkable(region, sign.pos) if DistrictPlan.NAMES.has(region) else HabitatPlan.walkable(region, sign.pos))
			check(valid and not sign.entries.is_empty(), "路牌坐标与方向合法 " + region)

func _expanded_maps(game: Game) -> void:
	check(HabitatPlan.SIZE == Vector2(2560,1760), "六片野外坐标扩容")
	var ui = load("res://scenes/main.tscn").instantiate()
	add_child(ui)
	ui.game.save = SaveManager.new("user://tests/combat-saves/maps")
	for region in HabitatPlan.REGIONS:
		ui.game.life.data.region = region
		ui.town.sync(ui.game.state, true)
		var destinations: Array = HabitatPlan.places(region).map(func(p): return p.door)
		for start in [HabitatPlan.spawn(region)] + HabitatPlan.CAMPFIRES + [HabitatPlan.BOSS_GATE]:
			ui.town.player = start
			for point in destinations:
				ui.town.guide(13, point)
				ui.town._update_route(1)
				check(not ui.town.guide_path.is_empty(), "16px A* 出入口/篝火/领主门连通 " + region)
		check(ui.town.nav.cell_size == Vector2(16,16), "野外寻路采用 16px 网格 " + region)
	ui.free()
	game.life.data.region = "wild"
	game.life.data.health = 20
	game.life.data.energy = 10
	check(game.life.campfire_action(0,"rest") == "" and game.life.data.health == 55 and game.life.data.energy == 40, "篝火恢复 35 HP 和 30 精力")
	check(game.life.campfire_action(0,"rest") != "", "每座篝火每天仅休整一次")
	game.life.data.combat.expedition_bag.append({"name":"托运物", "kind":"trophy", "value":1000})
	check(game.life.campfire_action(0,"send") == "" and game.life.data.warehouse.size() == 1 and game.life.data.combat.expedition_bag.is_empty(), "信鸽托运锁定临时收获")
	game.life.data.positions.wild = [1280, 890]
	check(game.life.unlock_shortcut() == "" and game.life.data.shortcuts.wild, "北侧机关永久开启近路")
	check(game.life.teleport_campfire("wild:0") == "", "已点亮营地支持传送")
	var old = game.state.duplicate(true)
	old.life.habitats_version = 2
	old.life.positions.wild = [99999, -10]
	var migrated = Game.new(1, old)
	check(migrated.life.data.habitats_version == 3 and Vector2(migrated.life.data.positions.wild[0], migrated.life.data.positions.wild[1]) == HabitatPlan.spawn("wild"), "v2 地图迁移安全回退出生点")
	check(migrated.state.cash == game.state.cash and migrated.state.debt == game.state.debt and migrated.life.data.warehouse.size() == 1, "迁移保留资产和仓库")
	check(game.save_game() == "", "营地与近路保存成功")
	game.load_game()
	check(game.life.data.campfires.has("wild:0") and game.life.data.shortcuts.wild, "营地与近路无损读回")

func _enemy(g: Game, hp_value: float = 1000, posture: float = 1000) -> Dictionary:
	var enemy = {"uid":g.life.uid("test_beast"),"species":"boar","name":"栗壳猪","kind":"animal","habitat":"wild","x":40.0,"y":0.0,"danger":1,"size":1.0,"trait":"亲和","rarity":1,"value":6000,"variant":"原色","hp":hp_value,"max_hp":hp_value,"max_posture":posture}
	g.combat.prepare(enemy)
	return enemy

func _combat_checks() -> void:
	var g = Game.new(40404)
	g.save = SaveManager.new("user://tests/combat-saves/mechanics")
	g.start_day()
	g.life.set_free_mode(true)
	g.life.data.region = "wild"
	g.combat.position = Vector2.ZERO
	var c = g.combat
	var enemy = _enemy(g)
	var hits: Array = []
	for i in range(3):
		hits.append(c.attack([enemy],Vector2.RIGHT))
		c.tick(.21 if i<2 else .35,[enemy])
	check(hits[0].multiplier == 1.0 and hits[1].multiplier == 1.15 and hits[2].multiplier == 1.65 and hits[0].damage<hits[1].damage and hits[1].damage<hits[2].damage,"1 三段连击倍率与伤害递增")
	c.tick(1.0,[enemy])
	check(c.attack([enemy]).stage==1,"1 连击超时重置")
	c.data.block_time=99
	var hp = c.hp
	check(c.dodge(Vector2.RIGHT),"2 Space 翻滚启动")
	c.tick(.17)
	check(c.receive_hit(25)=="dodge" and c.hp==hp,"2 前 0.18 秒无敌帧不扣 HP")
	c.tick(.02)
	c.receive_hit(10)
	check(c.hp==hp-10,"2 无敌帧结束后受击")
	c.data.qi=0
	c.data.iframe=0
	c.block()
	c.tick(.17)
	var posture = enemy.posture
	hp=c.hp
	check(c.receive_hit(30,enemy)=="parry" and c.hp==hp and c.data.qi==18 and enemy.posture>=posture+38,"3 完美弹反自身零伤、回复灵气、削架势")
	g.projectiles.emit_shot(c.position,Vector2.LEFT,10)
	c.block()
	g.projectiles.tick(.001,c,[enemy])
	check(not g.projectiles.shots.is_empty() and g.projectiles.shots[-1].owner=="player" and g.projectiles.shots[-1].damage==20,"3 普通弹幕双倍反射")
	c.data.qi=80
	c.hp=40
	c.press_r()
	c.tick(.94)
	check(c.hp==40,"4 聚气未满 0.95 秒不回复")
	c.tick(.02)
	check(c.hp==68 and c.data.qi==30,"4 长按 R 消耗 50 灵气回复 28 HP")
	c.data.qi=75
	c.data.block_time=99
	c.press_r()
	c.tick(.3)
	c.receive_hit(5)
	check(not c.data.channeling and c.data.qi==50,"4 聚气受击打断并扣半灵气")
	c.data.dodge_cooldown=0
	enemy.peril="thrust"
	enemy.posture=0.0
	check(c.dodge(Vector2.RIGHT,[enemy]) and is_equal_approx(enemy.posture,enemy.max_posture*.45) and enemy.peril=="","5 迎面翻滚看破削减 45% 架势上限")
	c.data.iframe=0
	c.data.cooldown=0
	c.data.block_time=99
	enemy=_enemy(g,60,30)
	c.damage_enemy(enemy,1,30,Vector2.RIGHT)
	check(enemy.stagger==2.2,"6 架势满触发 2.2 秒失衡")
	var count = c.data.expedition_bag.size()
	c.attack([enemy])
	check(enemy.hp==0 and c.data.expedition_bag.size()>count and c.data.expedition_bag[count].quality in ["完整","完美"],"6 破势处决必掉完整或完美战利品")
	check(LifeCatalog.all("weapons").size()==5 and LifeCatalog.all("weapons").all(func(w): return w.names.size()==3 and w.damage.size()==3),"五系武器三阶数据完整")
	check(LifeCatalog.all("shrine_buffs").size()==12,"十二种石龛词条齐全")
	var offers = c.shrine_choices(0).duplicate()
	check(offers.size()==3 and offers==c.shrine_choices(0) and c.choose_shrine(0,offers[0])=="" and c.choose_shrine(0,offers[1])!="","石龛三选一固化且不能重复祈福")
	c.data.kill_streak=11
	c.data.cooldown=0
	enemy=_enemy(g,1)
	c.damage_enemy(enemy,2,0,Vector2.RIGHT)
	check(c.data.chests.has("wild") and c.open_streak_chest()=="" and c.open_streak_chest()!="","十二连斩生成唯一猎神宝箱")
	_boss_checks(g)
	_rescue_checks(g)
	_rng_checks()

func _boss_checks(g: Game) -> void:
	check(LifeCatalog.all("bosses").size()==6,"7 六大领主数据齐全")
	for info in LifeCatalog.all("bosses"):
		g.life.data.region=info.id
		check(g.bosses.start(info.id)=="" and g.bosses.current.hp==info.hp and g.bosses.current.max_posture==info.posture,"7 领主数值与入场 " + info.id)
		var boss = g.bosses.current
		boss.hp=boss.max_hp*.49
		g.bosses.tick(0,g.combat)
		check(boss.phase==2,"7 半血触发双阶段 " + info.id)
		for move in info.moves:
			boss.move=move
			boss.state="windup"
			boss.timer=0
			g.combat.position=Vector2(1100,680)
			g.bosses.tick(.01,g.combat)
		var cash = g.state.cash
		boss.hp=0
		boss.executed=true
		check(g.bosses.claim_victory()=="" and g.state.cash==cash+info.cash and g.life.data.unique_rewards.has("mark:"+info.id),"7 首通悬赏和领主印记到账 " + info.id)
		check(g.bosses.claim_victory()!="" and g.state.cash==cash+info.cash,"7 首通奖不可重复领取 " + info.id)
	check(g.life.data.mount_unlocked and g.life.data.unique_rewards.has("mount_whistle"),"7 唤风骨哨永久解锁坐骑")
	check(g.life.data.zero_spoilage and g.life.data.unique_rewards.has("cold_jade"),"7 万年寒玉髓零腐损奖励")
	check(g.life.data.warehouse.any(func(i): return i.name=="裂谷帝王星陨毛料" and i.value>=900000),"7 帝王毛料以整数分高额入库")
	check(g.life.data.warehouse.any(func(i): return i.get("species","")=="gold_seal" and i.value>=2000000),"7 传国金印入库")
	g.state.day+=1
	g.life.data.materials.glimmer=5
	g.life.data.region="wild"
	check(g.bosses.start("wild",true)=="" and g.bosses.current.max_hp==roundi(650*1.35),"凶煞复刷献祭并增加 35% 血量")
	var before = g.life.data.unique_rewards.size()
	g.bosses.current.hp=0
	g.bosses.claim_victory()
	check(g.life.data.unique_rewards.size()==before,"复刷不重复领取独家首通奖励")

func _rescue_checks(g: Game) -> void:
	var c = g.combat
	g.life.data.region="wild"
	c.position=Vector2(800,1000)
	c.data.expedition_bag.clear()
	for i in range(10): c.data.expedition_bag.append({"uid":str(i),"kind":"trophy","name":"战利品","value":1000})
	var weapons = c.data.weapons.duplicate(true)
	var cash = g.state.cash
	c.hp=1
	c.data.iframe=0
	c.data.block_time=99
	c.receive_hit(50)
	check(g.life.data.region=="market" and c.hp==40 and cash==g.state.cash and weapons==c.data.weapons,"8 力竭医院救援保留现金与永久武器")
	check(c.data.expedition_bag.size()==6 and c.data.grave.items.size()==4,"8 临时行囊遗失 40% 并生成行囊碑")
	g.life.data.region="wild"
	check(c.retrieve_grave()=="" and c.data.expedition_bag.size()==10 and c.retrieve_grave()!="","8 重返行囊碑可全额找回且不能重复领取")

func _rng_checks() -> void:
	var a = Game.new(9273)
	var b = Game.new(9273)
	a.start_day()
	b.start_day()
	for i in range(1000):
		a.rng.fraction("combat")
		a.rng.integer("boss",0,1000)
	for stream in ["market","loot","appraisal"]:
		var same = true
		for i in range(100):
			if a.rng.integer(stream,0,100000)!=b.rng.integer(stream,0,100000): same=false
		check(same,"10 战斗/Boss 随机抽样零污染 " + stream + ("（jade 原石流）" if stream=="loot" else ""))
	var old = a.rng.snapshot()
	old.erase("combat")
	old.erase("boss")
	a.rng.restore(old,9273)
	check(a.rng.streams.has("combat") and a.rng.streams.has("boss"),"旧存档缺少新增随机流时派生初始化")

func _business_checks() -> void:
	var g=Game.new(5504)
	g.save=SaveManager.new("user://tests/combat-saves/business")
	g.start_day()
	check(g.state.cash==50000 and g.state.debt==1800000 and g.life.data.house=="ancestral","v0.4 开局 ¥500 / ¥18000 债务 / 免租祖产")
	check(not g.life.is_unlocked("jade") and g.life.is_unlocked("wild") and not g.life.is_unlocked("harbor"),"第 1 天只开放主线初始系统")
	g.state.format_version = 4
	for day in [2,3,5,7,8]:
		g.state.day=day
		g.life.unlock_for_day()
		for id in LifeSystem.UNLOCKS[day]: check(g.life.is_unlocked(id),"渐进解锁 %d / %s"%[day,id])
	var bait=g.life.data.supplies.bait
	g.life.unlock_for_day()
	check(g.life.data.supplies.bait==bait,"第 2 天体验鱼饵不可重复领取")
	g.life.set_free_mode(true)
	check(g.life.is_unlocked("desert"),"老手自由模式立即解锁")
	g.life.set_free_mode(false)
	g.state.day=1
	g.state.cash=2000000
	for bill in g.state.cfg.debt_installments:
		var amount=int(bill.cumulative)-int(g.state.debt_plan.paid)
		check(g.showcase.repay(amount)=="","三期账单按累计金额偿还 " + str(bill.day))
		g.state.day=int(bill.day)
		g.end_day()
		check(not g.state.debt_plan.overdue,"达标账单不触发展期 " + str(bill.day))
		g.next_day()
	check(g.state.debt==0 and g.state.debt_plan.paid==1800000,"第 28 天结清剩余 ¥11000 后债务为零")
	var h=Game.new(510)
	h.start_day()
	h.state.day=7
	h.end_day()
	check(h.state.reputation==-10 and h.state.debt_plan.overdue and not h.time.is_game_over(),"逾期扣 10 声望并展期，不会死档")
	h.next_day()
	h.life.data.bag.append({"uid":"sale1","kind":"crafted","name":"试营业珍品","value":10000,"rarity":4,"slot":"decor"})
	check(h.showcase.list_item("bag",0)=="","珍品可上架祖产展台")
	var cash=h.state.cash
	h.showcase.settle()
	var sales=h.state.ledger.filter(func(e):return e.reason.begins_with("万物行展台成交"))
	var interest=h.state.ledger.filter(func(e):return e.reason=="商会展期抵息")
	check(sales.size()==1 and sales[0].cash_delta>=11500 and sales[0].cash_delta<=16500 and interest[0].cash_delta==-roundi(sales[0].cash_delta*.15),"展台 1.15—1.65 倍成交与 15% 抵息精确到分")
	var earned=h.state.cash
	h.showcase.settle()
	check(h.state.cash==earned and earned>cash,"展台同日结算幂等")
	h.state.cash=250000
	check(h.showcase.repay(180000)=="" and not h.state.debt_plan.overdue,"补齐当期累计还款可解除展期抽成")
	var n=Game.new(611)
	n.start_day()
	n.state.format_version=4
	n.state.day=2
	n.life.unlock_for_day()
	n.state.today_weather="晴朗"
	n.state.events.clear()
	for i in range(5): n.life.data.bag.append({"uid":str(i),"kind":"fish","name":"晚市鲜鱼","value":10000,"rarity":1,"water":"fresh"})
	for i in range(4): check(n.life.night_supply(0)=="","四槽备菜供货 "+str(i))
	check(n.life.night_supply(0)!="","第五份食材不得挤占四槽")
	cash=n.state.cash
	n.life.settle_night_market()
	check(n.state.cash==cash+88000 and n.life.data.night_market.slots.is_empty(),"四道晚市食材按 2.2 倍售空分红")
	n.life.settle_night_market()
	check(n.state.cash==cash+88000,"晚市重复结算不会重复发钱")
	_bundle_checks()

func _expedition_checks() -> void:
	var game = Game.new(1511)
	game.start_day()
	game.save = SaveManager.new("user://tests/expedition")
	game.state.day = 8
	game.life.unlock_for_day()
	check(not game.life.is_unlocked("jade") and game.life.is_unlocked("wild_boss"),"新档的虎王可直接挑战，日历不会开启买卖权限")
	game.life.data.region = "wild"
	game.bosses.start("wild")
	var b = game.bosses.current
	b.hp = 0
	game.bosses.claim_victory()
	check(not game.life.is_unlocked("harbor") and game.showcase.repay(180000) == "" and game.life.is_unlocked("harbor"),"首期还款及虎王印记共同开放航运")
	var c = game.combat
	var enemy = _enemy(game)
	var initial = c.expected_value(enemy)
	c.block()
	c.receive_hit(12,enemy)
	check(c.expected_value(enemy)>initial and CombatSystem.grade(enemy)==2,"完美弹反抬升可兑现品相")
	c.improve(enemy,-58)
	check(CombatSystem.grade(enemy)==0,"损毁减少实时估值")
	c.data.cooldown = .105
	c.counter_left = 0
	c.request_action("attack",Vector2.RIGHT,[enemy])
	check(not c.queued.is_empty(),"后摇内攻击进入输入缓冲")
	c.tick(.11,[enemy])
	check(c.queued.is_empty() and enemy.hp < enemy.max_hp,"冷却结束自动释放缓存")
	c.request_action("block",Vector2.RIGHT,[enemy])
	check(c.data.cooldown == 0 and c.data.block_time == 0,"连击首段可取消进入格挡")
	c.data.weapons["hammer"] = {"tier":1,"enhance":0}
	c.equip("hammer")
	var quake = c.attack([enemy],Vector2.RIGHT,.89)
	check(quake.get("form","") == "quake_perfect" and c.data.armor_time > 0,"重锤正时释放进入完美震地")
	c.data.weapons["bow"] = {"tier":1,"enhance":0}
	c.equip("bow")
	c.data.cooldown = 0
	var arrow = c.attack([],Vector2.RIGHT,.70)
	check(arrow.get("form","") == "star_arrow" and game.projectiles.shots.back().pierce == 3,"猎弓黄金松弦窗口产生贯星箭")
	c.data.weapons["gun"] = {"tier":1,"enhance":0}
	c.equip("gun")
	c.magazine = 1
	c.data.cooldown = 0
	c.attack([],Vector2.RIGHT)
	c.tick(.52)
	c.press_r()
	c.release_r([])
	check(c.magazine == 4 and c.empowered == 4,"符铳用正确时机完成强化换弹")
	game.state.cash = 900000
	game.life.data.region = "harbor"
	check(game.voyage.buy_boat("skiff")=="" and game.voyage.sail("coast")=="","购买小艇并出海")
	var sea = game.sea
	sea.enter()
	sea.at = SeaPlan.SPAWN
	sea.heading = Vector2.UP
	sea.drift(Vector2.LEFT)
	check(sea.drift_left > 0 and sea.velocity.length() > 100,"船尾甩尾保有速度及短规避窗")
	sea.broadside(sea.heading.orthogonal())
	check(sea.projectiles.shots.size()==5 and sea.projectiles.shots[2].v.normalized().dot(sea.heading) < .001,"舷炮由舷侧齐射")
	sea.projectiles.shots.clear()
	sea.at = SeaPlan.salvage_points("coast")[0]
	sea.ping()
	check(0 in sea.data.detected and sea.salvage(0,true)=="" and game.voyage.data.sea_hold.size()==1,"声呐发现沉船并装舱")
	check(sea.salvage(0,true)!="" and game.life.data.warehouse.all(func(i): return i.get("origin","")!="sea"),"沉船不可重复领取，未返航无法入仓")
	for i in range(3): sea.ritual(i)
	check(sea.data.enemies.any(func(e): return e.get("boss",false)) and sea.data.rites.size()==3,"港外三浮标激活黑帆旗舰")
	game.voyage.dock()
	check(game.life.data.warehouse.any(func(i): return i.get("origin","")=="sea" and i.quality=="绝世") and game.voyage.data.sea_hold.is_empty(),"返港一次性结算船舱")
	game.life.data.region = "harbor"
	game.voyage.sail("coast")
	sea.enter()
	sea.at = SeaPlan.salvage_points("coast")[0]
	sea.ping()
	sea.salvage(0,true)
	check(game.save_game()=="" and game.load_game().ok and game.voyage.data.sea_hold.size() == 1 and 0 in game.sea.data.salvaged,"航行中读档保留临时货舱与回波领取状态")
	game.voyage.wreck()
	check(game.voyage.data.sea_hold.is_empty() and not game.voyage.data.active,"沉船只清掉这一趟未返港的货舱")
	var price = game.futures.index_price("sea_fish")
	FuturesSystem.move_tomorrow(game.state,"sea_fish",.16)
	check(game.futures.index_price("sea_fish")==price and game.futures.open_position("long",1,3,"sea_fish")=="","深海珍鱼可开仓，远征影响在次日生效")
	game.end_day()
	game.next_day()
	check(game.futures.index_price("sea_fish")>price and game.state.futures.positions[0].cum_pnl>0,"海产指数次日开盘并计入真实持仓盈亏")

func _bundle_checks() -> void:
	var g=Game.new(633)
	g.save=SaveManager.new("user://tests/combat-saves/bundles")
	g.start_day()
	g.life.set_free_mode(true)
	for id in g.life.data.materials: g.life.data.materials[id]=100
	g.farm.data.outputs={"hay":20,"carrot":5,"milk":3}
	g.farm.data.special_crops={"hay":2}
	g.state.inventory.append({"id":"fine_wheat","kind":"wheat","name":"优质小麦","quantity":10,"quality":"优质","days_stored":0})
	g.state.inventory.append({"id":"fine_jade","kind":"jade","name":"冰种翡翠","cut":true,"value":450000,"hidden":{"quality":4}})
	for i in range(3):
		g.life.data.bag.append({"uid":"berry"+str(i),"kind":"fruit","name":"山野莓果","value":2500})
		g.life.data.bag.append({"uid":"fresh"+str(i),"kind":"fish","name":"河鱼","water":"fresh","value":4000})
	for i in range(5):g.life.data.bag.append({"uid":"sea"+str(i),"kind":"fish","name":"海鱼","water":"salt","value":6000})
	for i in range(2):
		g.life.data.bag.append({"uid":"boar"+str(i),"kind":"trophy","species":"boar","name":"栗壳猪牙角","part":"fang","quality":"普通","value":3000})
		g.life.data.bag.append({"uid":"perfect"+str(i),"kind":"trophy","name":"完美皮毛","part":"fur","quality":"完美","value":8000})
	g.life.data.bag.append({"uid":"antique","kind":"treasure","name":"古玩奇物","value":50000})
	g.life.data.bag.append({"uid":"decor","kind":"crafted","name":"完美摆件","slot":"decor","value":60000})
	g.life.data.bag.append({"uid":"ship","kind":"treasure","name":"海中遗迹宝物","origin":"sea","value":80000})
	for region in HabitatPlan.REGIONS:g.life.data.warehouse.append({"uid":"mark"+region,"kind":"boss_mark","name":"领主印记","species":region,"value":0})
	g.voyage.data.chart={"coast":1,"reef":2}
	for info in LifeCatalog.all("revival_bundles"):
		for need in info.needs:check(g.civic.submit_bundle(info.id,need,int(info.needs[need]))=="","收集包物资真实扣除 "+info.id+"/"+need)
		check(g.civic.bundle_complete(info.id),"复兴设施永久竣工 "+info.id)
	check(g.showcase.capacity()==6,"花灯长廊永久增加三个展台")
	check(g.civic.submit_bundle("forest","wood",1)!="","竣工收集包不可重复提交")
	g.state.cash=1000000
	g.combat.data.weapons.katana.enhance=8
	check(g.combat.enhance("katana")=="" and g.combat.data.weapons.katana.enhance==9,"星陨高炉开放 +9 终极突破")
	check(g.combat.reforge("katana")=="" and not g.combat.data.weapons.katana.get("affix","").is_empty(),"星陨高炉武器副词条重铸")
	var before=g.civic.chance()
	check(before>=.9,"镇岳金碑提供基础竞选支持加成")
	check(g.save_game()=="" and g.load_game().ok and g.civic.bundle_complete("voyage") and g.showcase.capacity()==6,"复兴图卷、世界设施与奖励无损存读")
	g.life.data.zero_spoilage=true
	g.state.inventory=[{"id":"oldwheat","kind":"wheat","quantity":20,"days_stored":20}]
	g.farm.spoil_inventory()
	check(g.state.inventory[0].quantity==20,"寒玉髓实际阻止过期库存腐损")
