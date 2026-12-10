class_name TownPages
extends RefCounted

var ui

func _init(owner) -> void:
	ui = owner

func contact(npc: String) -> void:
	var person = LifeCatalog.find("townfolk",npc)
	if person.is_empty(): return
	var civic: CivicSystem = ui.game.civic
	var voice = civic.chat(npc)
	var hearts = CivicSystem.hearts_for(ui.game.state,npc)
	var body = "♥".repeat(hearts)+"♡".repeat(5-hearts)+"   "+person.role+"\n\n「"+voice+"」"
	var pet: Dictionary = ui.town.town_pet()
	if not pet.is_empty() and ui.town.player.distance_to(ui.town.pet_position()) < 100:
		body += "\n「你家%s也出来逛街了，今天这身毛色真亮。」" % pet.get("nickname",pet.name)
	var perk = {"lao_zhou":"三心 · 每天免费照一块原石","lin":"三心 · 每天多一件尘封盲件","captain":"四心 · 航前暗礁与黑帆预报",
		"herbalist":"四心 · 杏林医院提供纸人替身符与解毒香囊"}.get(npc,"")
	if not str(perk).is_empty(): body += "\n\n"+perk
	var box = ui._confirm(person.name,body,"道别",func(): pass,"",false)
	var close_row = box.get_child(box.get_child_count()-1)
	box.add_child(ui._label("喜欢 "+person.wants,16,UITheme.MUTED))
	var ready = int(civic.data.relationships[npc].gift_day) != int(ui.game.state.day)
	var gifts = civic.gift_choices(npc)
	if ready and not gifts.is_empty():
		var row = ui._row(box)
		var choices = OptionButton.new()
		choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for gift in gifts: choices.add_item(gift.name + (" · 心意相合" if gift.liked else ""))
		row.add_child(choices)
		row.add_child(ui._button("递上礼物","leaf",func():
			var gift: Dictionary = gifts[choices.selected]
			var err = civic.gift(npc,gift.source,gift.index)
			ui._close_modal()
			if err.is_empty(): contact(npc)
			else: ui._flash(err,true)))
	if ui.game.life.is_unlocked("civic") and npc in ui.game.civic.data.offers.map(func(e): return e.npc):
		box.add_child(ui._button("看看居民委托","book",func():
			ui._close_modal()
			ui.game.life.data.selected = "npc:"+npc
			ui._navigate(17)))
	box.move_child(close_row,box.get_child_count()-1)

func bell() -> void:
	var box = ui._confirm("青铜驿站铃","在这里候时。林溪百味包竣工后可直达已走过的街区。","继续走路",func(): pass,"",false)
	var wait_row = ui._row(box)
	for moment in [[990,"候至暮色"],[1080,"候至拍卖"],[1170,"候至灯市"]]:
		var until: int = moment[0]
		ui.life_pages._button(wait_row,moment[1],func():
			ui._close_modal()
			ui._life_act(func():return ui.game.life.wait_at_bell(until),"驿铃报时，等到了约定的时辰。"),0,"已过这个时辰" if ui.game.life.data.minute >= until else "")
	if not ui.game.civic.bundle_complete("forest"): return
	var routes = ui._row(box)
	for area in DistrictPlan.BELLS:
		var destination: String = area
		if destination == ui.town.region or int(ui.game.civic.data.visits.get(destination,0)) <= 0: continue
		routes.add_child(ui._button(ui._area_name(destination),"arrow",func():
			ui._close_modal()
			ui._travel(destination,true)))

func calendar() -> void:
	var box = ui._confirm("临川盛会日历","逢七日拍卖、十日珍馐、十五日品鉴、月底花灯。","合上日历",func(): pass,"",false)
	for id in FestivalSystem.EVENTS:
		var info: Array = FestivalSystem.EVENTS[id]
		var next = ceili(ui.game.state.day / float(info[1]))*int(info[1])
		box.add_child(ui._label("第 %d 天  %02d:%02d  ·  %s  ·  %s"%[next,int(info[2])/60,int(info[2])%60,info[0],ui._area_name(info[3])],16))

func festival(id: String) -> void:
	var data: Array = FestivalSystem.EVENTS[id]
	if not FestivalSystem.open_now(ui.game.state,id):
		ui._flash("今日 %02d:%02d 开场。可以到青铜驿站铃候时。"%[int(data[2])/60,int(data[2])%60])
		return
	match id:
		"auction": _auction()
		"feast":
			ui.life_pages.food_tab = 1
			ui._navigate(7)
		"contest": _contest()
		"lantern": _imports()

func _auction() -> void:
	var box = ui._confirm("临川奇珍拍卖会","高品相货可上台叫价。拍卖收入会即时入账。","离开广场",func():pass,"",false)
	var lot = ui.game.festivals.special_lot()
	box.add_child(ui._button("筛出仓库珍品送拍","crate",func():
		var count = ui.game.showcase.quick_display()
		ui._close_modal()
		ui._flash("已送拍 %d 件，展品继续保存在展台。"%count)
		_auction()))
	box.add_child(ui._button("敲锣 · 开始露天拍卖","coin",func():
		ui._close_modal()
		ui._open_market(true),true))
	ui.life_pages._button(box,"举牌买下 "+lot.title+" · "+UITheme.money(lot.price),func():
		ui._close_modal()
		ui._life_act(ui.game.festivals.bid_special,"今夜孤品已进入祖产仓库。"),lot.price,
		"孤品已经落槌" if ui.game.festivals.data.bid_day == ui.game.state.day else "")

func _contest() -> void:
	var system: FestivalSystem = ui.game.festivals
	var prior: Dictionary = system.data.contest
	if prior.get("day",0) == ui.game.state.day:
		ui._confirm("今日品鉴结果","%s · %d 分 / 对手 %d 分\n%s"%[prior.name,prior.score,prior.rival,
			"夺冠 · 金匾入仓，七天内万物行成交溢价 +20%" if prior.won else "取得参展奖，欢迎下届再来。"],"好",func():pass,"",false)
		return
	var box = ui._confirm("临川斗鱼与珍兽品鉴会","体型、异色、稀有度和亲密度都会计入评分。","回到广场",func():pass,"",false)
	var candidates: Array = system.entrants()
	if candidates.is_empty():
		box.add_child(ui._label("先养一只宠物、家畜，或在鱼缸里养鱼。",17))
		return
	var row = ui._row(box)
	var choices = OptionButton.new()
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for each in candidates: choices.add_item("%s · %s · %d 分" % [each.name,each.variant,each.score])
	row.add_child(choices)
	row.add_child(ui._button("带它参展","check",func():
		var uid: String = candidates[choices.selected].id
		var err = system.enter_contest(uid)
		ui._close_modal()
		if err.is_empty(): _contest()
		else: ui._flash(err,true),true))

func _imports() -> void:
	var box = ui._confirm("花灯夜市 · 舶来摊","每样货只在今夜售一份。","沿河看灯",func():pass,"",false)
	for id in FestivalSystem.MARKET_GOODS:
		var key: String = id
		var offer: Array = FestivalSystem.MARKET_GOODS[key]
		var bought: Dictionary = ui.game.festivals.data.bought
		var unavailable = "已收录" if key == "skin" and bought.has(key) else ("今夜售罄" if bought.get(key,0) == ui.game.state.day else "")
		ui.life_pages._button(box,"买下 "+offer[0]+" · "+UITheme.money(offer[1]),func():
			ui._close_modal()
			ui._life_act(func():return ui.game.festivals.buy_night_import(key),"舶来货已收妥。")
			_imports(),offer[1],unavailable)

func lamp(stone: Dictionary) -> void:
	var box = ui._confirm("老周的压灯台","沿石皮移动灯光，观察透色和暗纹。","收起灯盏",func():pass,"",false)
	var actions = box.get_child(box.get_child_count()-1)
	var work = ShopWorkbench.new()
	work.specimen = stone
	work.light_mode = true
	box.add_child(work)
	box.move_child(actions,box.get_child_count()-1)

func inspect_antique(index: int) -> void:
	var item: Dictionary = ui.game.state.antique_cases[index]
	if ui.game.life.home.has_set("curio") and item.review.is_empty(): ui.game.antique.review_case(index,0)
	var title = "尘封盲件" if item.sealed else "蒙尘古物 %02d"%(index+1)
	var box = ui._confirm(title,"按住刷子掠过器壁和底款。再凭所见选择议价或买下。","放回柜台",func():pass,"",false)
	var actions = box.get_child(box.get_child_count()-1)
	var work = ShopWorkbench.new()
	var art: Dictionary = LifeCatalog.find("treasures",item.id).duplicate()
	art.species = item.id
	work.specimen = art
	work.marks = item.review
	box.add_child(work)
	var notes = ui._label(_clues(item),16,UITheme.MUTED)
	box.add_child(notes)
	var row = ui._row(box)
	var markup = ui._button("依旧器议价","coin",func():_bargain(index,false))
	var defect = ui._button("指出仿制破绽","eye",func():_bargain(index,true))
	for button in [markup,defect]:
		button.disabled = item.bargained or item.review.is_empty()
		row.add_child(button)
	work.examined.connect(func(zone):
		ui.game.antique.review_case(index,zone)
		notes.text = _clues(item)
		markup.disabled = item.bargained
		defect.disabled = item.bargained
		ui.audio.play("cut"))
	ui.life_pages._button(box,"购入 · "+UITheme.money(item.price),func():
		ui._close_modal()
		var err: String = ui.game.antique.buy_case(index)
		var finding = "真品 · "+LifeCatalog.find("treasures",item.id).name if item.genuine else "釉下藏着新轮纹。这是一件仿品。"
		ui._flash(finding if err.is_empty() else err,not err.is_empty())
		ui._refresh(),item.price)
	box.move_child(actions,box.get_child_count()-1)

func _clues(item: Dictionary) -> String:
	var marks: Array[String] = []
	for i in range(2):
		if item.review.has(str(i)): marks.append(item.marks[i])
	return "两处细节仍盖着薄灰。" if marks.is_empty() else "\n".join(marks)

func _bargain(index: int, fake: bool) -> void:
	var before = ui.game.state.antique_cases[index].price
	var err = ui.game.antique.bargain_case(index,fake)
	ui._close_modal()
	var reduced = ui.game.state.antique_cases[index].price < before
	ui._flash(("林掌柜认可你看出的细节，降了价。" if reduced else "掌柜摇摇头，仍照原价。") if err.is_empty() else err,not err.is_empty())
	inspect_antique(index)
