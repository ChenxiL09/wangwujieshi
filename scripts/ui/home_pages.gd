class_name HomePages
extends RefCounted

var ui

func _init(owner) -> void:
	ui = owner

func interact(selected: String) -> void:
	var kind = selected.get_slice(":",1)
	var uid = selected.substr(6+kind.length())
	var home: EstateSystem = ui.game.life.home
	match kind:
		"bed": _bed()
		"pet": _pet(ui.game.life.data.pets.find_custom(func(p): return p.uid==uid))
		"tank": aquarium(ui.game.life.data.tanks.find_custom(func(t): return t.uid==uid))
		"starter": _finish(home.starter_tank,"祖传角缸注入清水，可以养三条淡水鱼。")
		"tea": _tea()
		"rack": _weapons()
		"dummy": practice()
		"scope": _observatory()
		"work": _workshop()
		"honor": _honors()
		"gift":
			var found: Dictionary = home.data.gifts[0]
			_finish(home.take_gift,"已收下 "+found.name)
		"guest":
			var guest: Dictionary = home.active_guest()
			ui._confirm(guest.name+" · 上门做客",home.greet_guest(),"送到门边",func():pass,"",false)
		"feeder": _finish(home.refill_feeder,"已为投食器补充饲料。")
		"show":
			ui.home_view = 1
			ui._navigate(0)

func _finish(action: Callable, message: String) -> void:
	ui._close_modal()
	var err: String = action.call()
	ui._flash(message if err.is_empty() else err,not err.is_empty())
	ui._refresh()

func _bed() -> void:
	var home: EstateSystem = ui.game.life.home
	if ui.game.state.phase!="operate": return
	var detail = "在自己的床上安眠。宅邸舒适度会影响明晨的吉梦，今夜的门票与经营一并入账。"
	ui._confirm("回后阁安眠",detail,"盖上被子 · 结算今天",func():
		home.prepare_sleep()
		ui.town.sleeping = true
		ui.town.enabled = false
		ui.presentation.reveal("万物歇息","窗外的水声慢了下来",1.3)
		var nap: Tween = ui.create_tween()
		nap.tween_interval(.45 if not ui.less_motion else .02)
		nap.tween_callback(ui._settle_day))

func _pet(index: int) -> void:
	if index<0: return
	var life: LifeSystem = ui.game.life
	var pet: Dictionary = life.data.pets[index]
	life.home.pet_interact(index)
	ui.town.animal_affection[pet.uid] = 1.55
	ui.audio.play("pet",posmod(hash(pet.species),4))
	var talent_hint = {"find":"寻宝 · 在秘境附近刨地发光","fight":"助战 · 趁敌人硬直撕咬架势","fish":"采集 · 放松鱼线，出海寻珍"}.get(EstateSystem.talent(pet),"")
	var detail = "饱食 %d / 100  ·  亲密 %d / 100"%[pet.hunger,pet.bond]
	if int(pet.bond)>=75: detail += "\n"+talent_hint
	if int(pet.bond)==100: detail += "\n灵兽蜕变 · 品鉴会额外加分"
	var box = ui._confirm(pet.get("nickname",pet.name),detail,"让它去玩吧",func():pass,"",false)
	var close = box.get_child(box.get_child_count()-1)
	ui.life_pages._button(box,"喂一份宠粮",func():_feed(index,func():return life.feed_pet(index)),0,"需要宠物与鱼粮" if int(life.data.supplies.feed)<=0 else "")
	var goods = []
	for i in life.data.bag.size():
		if life.data.bag[i].kind in ["fruit","fish"]: goods.append([i,life.data.bag[i].name])
	if int(ui.game.farm.data.outputs.get("milk",0))>0: goods.append([-1,"山原鲜奶"])
	if not goods.is_empty():
		var row = ui._row(box)
		var food = OptionButton.new()
		food.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for option in goods: food.add_item(option[1])
		row.add_child(food)
		row.add_child(ui._button("递给它","leaf",func():
			var at: int = goods[food.selected][0]
			_feed(index,func():return life.home.feed_pet_food(index,"milk" if at<0 else "bag",at))))
	var following = life.home.data.companion_pet_uid==pet.uid
	ui.life_pages._button(box,"在家休息" if following else "邀请随行",func():
		_finish(func():return life.home.set_companion(-1 if following else index),"它回到了自己的窝。" if following else "它今后会跟着你出门。"),0,
		"亲密 50 后可随行" if int(pet.bond)<50 else "")
	box.move_child(close,box.get_child_count()-1)

func _feed(index: int, action: Callable) -> void:
	var pet: Dictionary = ui.game.life.data.pets[index]
	var err: String = action.call()
	if err.is_empty():
		ui.town.animal_affection[pet.uid] = 1.55
		if ui.town.home_pets.has(pet.uid): ui.town.home_pets[pet.uid].eat_until = ui.town.elapsed+1.35
		ui.audio.play("pet",posmod(hash(pet.species),4))
	_finish(func():return err,"它低头吃掉了食物。")

func aquarium(index: int) -> void:
	if index<0: return
	var life: LifeSystem = ui.game.life
	var tank: Dictionary = life.data.tanks[index]
	ui.town.tank_ripples[tank.uid] = 1.6
	ui.audio.play("water_tap")
	var combos: Array = EstateSystem.aquarium_synergies(tank)
	var description = "%d / %d 条  ·  饲料 %d / 100"%[tank.fish.size(),tank.capacity,tank.food]
	for id in combos: description += "\n"+{"dragons":"双龙戏珠 · 生长翻倍","stars":"星夜流萤 · 门票 +45%","pearls":"珠贝生财 · 每三日凝珠"}[id]
	var box = ui._confirm("全景生态深水巨缸" if tank.water=="mixed" else "缸前观鱼",description,"离开缸前",func():pass,"",false)
	var close = box.get_child(box.get_child_count()-1)
	var tools = ui._row(box)
	tools.add_child(ui._button("近景观赏","eye",func(): _observe(tank)))
	tools.add_child(ui._button("撒一份鱼粮","leaf",func(): _finish(func():
		var err = life.feed_tank(index)
		if err.is_empty(): ui.town.tank_ripples[tank.uid] = -2.3
		return err,"鱼群围过来抢食。")))
	if tank.water=="mixed":
		tools.add_child(ui._button("换造景","refresh",func():
			tank.scape = posmod(int(tank.get("scape",0))+1,EstateSystem.TANK_SCAPES.size())
			ui._flash("水下造景 · "+EstateSystem.TANK_SCAPES[tank.scape])
			aquarium(index)))
	if tank.get("pearl_ready",false):
		box.add_child(ui._button("打捞缸底夜明珠","gem",func():_finish(func():return life.home.take_pearl(index),"深海夜明珠已收入行囊。")))
	var available = []
	for i in life.data.bag.size():
		var fish: Dictionary = life.data.bag[i]
		if fish.kind=="fish" and (tank.water=="mixed" or fish.water==tank.water): available.append([i,fish.name])
	if not available.is_empty() and tank.fish.size()<int(tank.capacity):
		var row = ui._row(box)
		var choices = OptionButton.new()
		choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for entry in available: choices.add_item(entry[1])
		row.add_child(choices)
		row.add_child(ui._button("放鱼入缸","water",func():_finish(func():return life.put_fish(available[choices.selected][0],index),"新来的鱼慢慢游进了鱼群。")))
	box.move_child(close,box.get_child_count()-1)

func _observe(tank: Dictionary) -> void:
	ui._close_modal()
	var view = TankView.new()
	view.tank = tank
	ui.modal = view
	ui.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.town.enabled = false
	view.tapped.connect(func(): ui.audio.play("water_tap"))

func _tea() -> void:
	var home: EstateSystem = ui.game.life.home
	var box = ui._confirm("起居茶案","用谷仓的金露草或粉荷脆藕煮茶。今日精力上限 +25，步行速度 +10%。","离开茶案",func():pass,"",false)
	box.add_child(ui._button("泡一壶早茶","leaf",func():
		ui._close_modal()
		var err = home.brew()
		if err.is_empty(): ui.presentation.craft("tea")
		ui._flash("茶饮暖身，精力和步速已经提高。" if err.is_empty() else err,not err.is_empty())
		ui._refresh()))

func _weapons() -> void:
	var combat: CombatSystem = ui.game.combat
	var box = ui._confirm("五系兵器架","主武器与副武器可在架前更换。庭院木桩可试招。","离开兵器架",func():pass,"",false)
	for spec in LifeCatalog.all("weapons"):
		if not combat.data.weapons.has(spec.id): continue
		var id: String = spec.id
		var name: String = spec.names[int(combat.data.weapons[id].tier)-1]
		var row = ui._row(box)
		row.add_child(ui._label(name,16,UITheme.GOLD))
		row.add_child(ui._button("主手","cut",func():_finish(func():return combat.equip(id),"主手已换为 "+name)))
		row.add_child(ui._button("副手","cut",func():_finish(func():return combat.equip(id,true),"副手已换为 "+name)))

func practice() -> void:
	var kind: String = ui.game.combat.data.main
	var effect: String = {"bow":"star_arrow","katana":"iaido","hammer":"quake_perfect","daggers":"daggers","gun":"gun"}.get(kind,"katana")
	var target = ui.town.fixtures().filter(func(f): return f.uid=="dummy")
	if target.is_empty(): return
	var at: Vector2 = target[0].box.get_center()
	ui.town.vfx.trigger(effect,at,Vector2.RIGHT,2)
	ui.town.celebrate(Color("efd7a1"),at)
	ui.audio.play("hit")
	ui._flash("木桩 · %s  ·  兵器威力 %d"%[ui.game.combat.weapon().name if ui.game.combat.weapon().has("name") else ui.game.combat.weapon().names[0],roundi(ui.game.combat.weapon_power())])

func _honors() -> void:
	var home: EstateSystem = ui.game.life.home
	var box = ui._confirm("山海战利品墙","印记刻下首通日期和最快战报。走近墙面就能查询。","离开战利品墙",func():pass,"",false)
	var grid = GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	for region in HabitatPlan.REGIONS+SeaPlan.ROUTES:
		var is_land = region in HabitatPlan.REGIONS
		var key = ("land:" if is_land else "sea:")+region
		var unlocked = home.honor_seen(key)
		var title: String = HabitatPlan.NAMES[region] if is_land else LifeCatalog.find("routes",region).name
		var name: String = LifeCatalog.find("bosses",region).name if is_land else SeaBossSystem.NAMES[region]
		var button: Button = ui._button(title if unlocked else title+" · 待讨伐","shield",func(): _honor_detail(key,name))
		button.disabled = not unlocked
		grid.add_child(button)

func _honor_detail(key: String, title: String) -> void:
	var record: Dictionary = ui.game.life.home.data.honors.get(key,{})
	var words = "已收入旧档的山海印记。下一次凯旋会补记用时。"
	if not record.is_empty():
		words = "首通 第 %d 天  ·  凯旋 %d 次\n最快 %.1f 秒  ·  品相 %s"%[record.first,record.wins,record.best,record.grade]
	var box = ui._confirm(title,words,"合上战报",func():pass,"",false)
	box.add_child(ui._button("重温凯旋战报","book",func():
		ui._close_modal()
		ui.presentation.reveal(title,"山海战绩 · "+words.split("\n")[-1],3,true)
		ui.town.celebrate(Color("f5d59b"))))

func _observatory() -> void:
	var phases = ["新月","初弦","盈月","望月","亏月","下弦","残月","晦月"]
	var night: String = phases[posmod(ui.game.state.day-1,phases.size())]
	var forecast = ui.game.festivals.upcoming()
	var next = "静下来，能听见湖边的船索声。"
	if not forecast.is_empty():
		next = "第 %d 天  ·  %s"%[forecast[0].day,FestivalSystem.EVENTS[forecast[0].id][0]]
	ui._confirm("临川观星 · "+night,next,"收起铜望镜",func():pass,"",false)

func _workshop() -> void:
	var box = ui._confirm("私家切玉与鉴宝台","远征原石和打捞盲匣都可以在这里处理。","收拾工作台",func():pass,"",false)
	box.add_child(ui._button("切割自有原石","cut",func():
		ui._close_modal()
		ui.jade_view = 1
		ui._navigate(1)))
	box.add_child(ui._button("制作家具","crate",func():
		ui._close_modal()
		furnishings()))
	box.add_child(ui._button("制一包鱼饵 · 野果 1 份","leaf",func():
		_finish(_bait,"已经制好 5 份新鲜鱼饵。")))
	for i in ui.game.life.data.bag.size():
		var item: Dictionary = ui.game.life.data.bag[i]
		if item.kind!="antique_relic": continue
		var index = i
		box.add_child(ui._button("上桌除尘 · "+item.name,"eye",func():_restore(index)))

func _bait() -> String:
	var life: LifeSystem = ui.game.life
	var index = life.data.bag.find_custom(func(item): return item.kind=="fruit")
	if index<0: return "包里没有可用来制饵的野果。"
	var err = life.guard()
	if not err.is_empty(): return err
	life.data.bag.remove_at(index)
	life.data.supplies.bait += 5
	return ""

func _restore(index: int) -> void:
	var item: Dictionary = ui.game.life.data.bag[index]
	var box = ui._confirm("台灯下的蒙尘盲匣","按住刷子，查看器壁与底款。","收回盲匣",func():pass,"",false)
	var work = ShopWorkbench.new()
	work.specimen = item
	work.marks = item.get_or_add("restore_marks",{})
	box.add_child(work)
	var clues = ui._label("海盐和旧泥还盖着表面。",16,UITheme.MUTED)
	box.add_child(clues)
	var done: Button = ui._button("完成鉴宝 · ¥50","gem",func():
		_finish(func():return ui.game.antique.research_loot(index),"盲匣杂质已除，可以收藏或上架。"))
	box.add_child(done)
	var update = func():
		var lines = []
		if work.marks.has("0"): lines.append("器壁覆着海盐，擦开处可见旧划痕。")
		if work.marks.has("1"): lines.append("底款刻痕深浅不一，边沿仍留有氧化色。")
		clues.text = "\n".join(lines) if not lines.is_empty() else "海盐和旧泥还盖着表面。"
		done.disabled = work.marks.size()<2
	work.examined.connect(func(zone): work.marks[str(zone)] = true; update.call())
	update.call()

func furnishings() -> void:
	var home: EstateSystem = ui.game.life.home
	var box = ui._confirm("家具工谱","制作后的家具可以从行囊摆入家中。套装共鸣由实际陈列决定。","合上工谱",func():pass,"",false)
	var options = OptionButton.new()
	var recipes = LifeCatalog.all("furnishings")
	for spec in recipes: options.add_item("%s · %d 阶"%[spec.name,spec.tier])
	box.add_child(options)
	var label = ui._label("",16,UITheme.MUTED)
	box.add_child(label)
	var button: Button = ui._button("制作选中家具","check",func():
		_finish(func():return home.craft(recipes[options.selected]),"家具已入行囊。"))
	box.add_child(button)
	var update = func(i):
		var spec: Dictionary = recipes[i]
		var extra: String = {"fur":"整皮","fang":"牙角","sea":"海底回收物","jade":"玉料边角","plant":"金露草"}.get(spec.source,"")
		label.text = "原木 %d · 铁矿 %d"%[spec.wood,spec.ore] + (" · "+extra if not extra.is_empty() else "")
		button.tooltip_text = home.craft_error(spec)
		button.disabled = not button.tooltip_text.is_empty()
	options.item_selected.connect(update)
	update.call(0)

func interior() -> void:
	var home: EstateSystem = ui.game.life.home
	var box = ui._confirm("宅邸装潢","家中按 T 进入网格。左键拖动，右键旋转，Shift+右键收回鱼缸或摆件。","收起装潢账册",func():pass,"",false)
	box.add_child(ui._button("进入布置","cut",func():ui._close_modal();ui._start_furniture()))
	for id in EstateSystem.THEMES:
		var key: String = id
		var active = home.data.theme==key
		ui.life_pages._button(box,EstateSystem.THEMES[key]+(" · 已使用" if active else ""),func():
			_finish(func():return home.decorate(key),"墙纸与地板已经更换。"),0,"尚未解锁" if not home.theme_available(key) else "")

func logbook() -> void:
	var home: EstateSystem = ui.game.life.home
	var visit: Dictionary = home.data.visitors
	var detail = "摆出奇珍和珍兽后，三阶宅邸可试营业，庄园可接待更多客人。"
	if not visit.is_empty():
		detail = "第 %d 天 · %d 位客人 · 门票 %s\n热门打卡点  %s\n「%s」"%[visit.day,visit.count,UITheme.money(visit.cash),visit.favorite,visit.quote]
	var box = ui._confirm("万宝馆游客留言簿",detail,"合上留言簿",func():pass,"",false)
	if home.tier()>=3:
		box.add_child(ui._button("今日停业" if home.data.museum_open else "打开馆门售票","shop",func():
			_finish(home.toggle_museum,"营业状态已更新。")))

class TankView extends Control:
	signal tapped
	var tank: Dictionary
	var time = 0.0
	var ripple = 0.0
	func _process(delta: float) -> void:
		time += delta
		ripple = maxf(0,ripple-delta)
		queue_redraw()
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			ripple = 1.4
			tapped.emit()
			accept_event()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("101f27"))
		var view = Rect2(size*.08,Vector2(size.x*.84,size.y*.76))
		HomeArt.aquarium(self,view,tank,time,ripple,true)
		draw_string(get_theme_default_font(),Vector2(view.position.x,view.end.y+38),
			"轻敲玻璃  ·  Esc 返回宅邸",HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("cde9d6"))
