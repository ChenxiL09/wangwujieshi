class_name CivicPages
extends RefCounted

var ui
var tab = 0
var archive_tab = 0

func _init(owner) -> void:
	ui = owner

func render(page: int) -> void:
	if page == 21:
		ui.life_pages._tabs(["百业复兴","馆藏陈列"],archive_tab,func(i):archive_tab=i)
		if archive_tab == 0: _bundles()
		else: _museum()
	elif page == 17: _board()
	else: _office()

func _board() -> void:
	var civic: CivicSystem = ui.game.civic
	var data = civic.data
	var selected = str(ui.game.life.data.selected)
	var npc = selected.substr(4) if selected.begins_with("npc:") else ""
	if not npc.is_empty():
		var person = LifeCatalog.find("residents", npc)
		ui.life_pages._tile(ui.content, person, person.role + "\n「" + person.line + "」")
	ui._section(ui.content, "今日委托", "book", "第 %d 天 · 居民每日轮换" % ui.game.state.day)
	var offers = data.offers.filter(func(q): return q.npc == npc) if not npc.is_empty() else data.offers
	var grid = ui._grid(ui.content, 2, 345)
	for order in offers:
		var id: String = order.id
		var box = _order_card(grid, order)
		ui.life_pages._button(box, "接受委托", func(): ui._life_act(func(): return civic.accept(id), "已接下委托。完成后可到镇务街告示栏交付。"), 0,
			"委托栏已满" if data.active.size() >= 5 else "")
	if offers.is_empty():
		ui._note(ui.content, "book", "眼下没有新委托", "明天会有不同的居民与委托。")
	ui._section(ui.content, "已接委托", "check", "%d / 5 · 可在告示栏交付" % data.active.size())
	if data.active.is_empty(): return
	grid = ui._grid(ui.content, 2, 345)
	for order in data.active:
		var id: String = order.id
		var task: String = order.task
		var box = _order_card(grid, order)
		var goal = int(CivicSystem.TASKS[task][2])
		var done = clampi(civic.progress(order), 0, goal)
		var row = ui._row(box, 8)
		row.add_child(ui._label("进度 %d / %d" % [done, goal], 16, UITheme.GREEN if done == goal else UITheme.MUTED))
		ui.life_pages._button(row, "交付委托", func(): _civic_action(func(): return civic.deliver(id)), 0,
			"目标尚未完成" if done < goal else "")
		if CivicSystem.TASKS[task][1] == "visit" and done < goal:
			row.add_child(ui._button("标记目的地", "arrow", func(): ui._mark_area(task)))
		if done < goal:
			box.add_child(ui._button("放弃委托", "back", func():
				ui._confirm("放弃这份委托？", "委托将从手账移除。", "确认放弃", func():
					ui._life_act(func(): return civic.abandon(id), "已放弃委托。"))))

func _order_card(parent: Node, order: Dictionary) -> VBoxContainer:
	var task: Array = CivicSystem.TASKS[order.task]
	var person = LifeCatalog.find("residents", order.npc)
	var box = ui._column(ui._panel(parent), 8)
	box.add_child(ui._label(task[0], 19, UITheme.GOLD))
	box.add_child(ui._label("%s · 第 %d 天截止\n报酬 %s · 声望 +%d" % [person.name, order.due, UITheme.money(order.cash), order.rep], 16, UITheme.MUTED))
	return box

func _office() -> void:
	var data = ui.game.civic.data
	ui._note(ui.content, "shop", "%s · 声望 %d" % [CivicSystem.RANKS[data.rank], ui.game.state.reputation],
		"已完成居民委托 %d 件 · 公账建设点 %d" % [data.service, data.fund])
	ui.life_pages._tabs(["议事与竞选", "城镇建设"], tab, func(i): tab = i)
	if tab == 0: _election()
	else: _projects()

func _election() -> void:
	var civic: CivicSystem = ui.game.civic
	var data = civic.data
	var rank = int(data.rank)
	ui._section(ui.content, "临川议事会","calendar","繁荣 %d / 5" % CivicSystem.prosperity(ui.game.state))
	if rank < 3:
		var next = CivicSystem.RANKS[rank+1]
		ui._note(ui.content,"book","下一级 · "+next,"声望 %d · %s。条件达成当天即可议事。"%[CivicSystem.REPUTATION[rank],CivicSystem.REQUIREMENTS[rank]])
		ui.life_pages._button(ui.content,"登记竞选 "+next,func():
			ui._confirm("召集临川议事会","提交任职记录，当天公布结果。","确认参加",func():_civic_action(civic.stand)),0,civic.election_error())
	if rank >= 2: _edicts()
	for result in data.elections.duplicate().slice(-6):
		ui.content.add_child(ui._label("第 %d 天 · %s · %s"%[result.day,result.position,"议事通过" if result.won else "未通过"],16,UITheme.MUTED))

func _edicts() -> void:
	var civic: CivicSystem = ui.game.civic
	var data = civic.data
	var current = CivicSystem.EDICTS.get(data.edict.get("id",""),[])
	ui._section(ui.content,"临川商令","book","效力至第 %d 天"%data.edict.until if not current.is_empty() and data.edict.until >= ui.game.state.day else "每七天可颁一条")
	for id in CivicSystem.EDICTS:
		var key: String = id
		var decree: Array = CivicSystem.EDICTS[key]
		var box = ui._column(ui._panel(ui.content), 6)
		box.add_child(ui._label(decree[0],18,UITheme.GOLD))
		box.add_child(ui._label(decree[1],15))
		var delay: int = maxi(0,int(data.edict_day)+7-int(ui.game.state.day)) if data.edict_day > 0 else 0
		ui.life_pages._button(box,"颁布此令",func():_civic_action(func():return civic.issue_edict(key)),0,"还有 %d 天可再颁令"%delay if delay > 0 else "")

func _museum() -> void:
	var civic: CivicSystem = ui.game.civic
	for id in CivicSystem.GALLERIES:
		var key: String = id
		var items = civic.gallery(key)
		var found = items.filter(func(item):return civic.gallery_seen(key,item.id)).size()
		ui._section(ui.content,CivicSystem.GALLERIES[key],"book","%d/%d 件 · 25%% / 50%% / 100%%"%[found,items.size()])
		ui.life_pages._button(ui.content,"领取馆藏奖励",func():
			ui._life_act(func(): return civic.claim_gallery(key),"许书岚递来奖状。馆藏礼已发放。"),0,
			"当前进度已领奖" if civic.gallery_level(key) <= int(civic.data.museum.get(key,0)) else "")
		var grid = ui._grid(ui.content,4,200)
		for item in items:
			var entry: Dictionary = item.duplicate()
			entry.species = item.id
			var seen = civic.gallery_seen(key,item.id)
			entry.name = item.name if seen else "尚未收录"
			entry["unknown"] = not seen
			ui.life_pages._tile(grid,entry,"已收入图卷" if seen else "")

func _projects() -> void:
	var civic: CivicSystem = ui.game.civic
	var data = civic.data
	var grid = ui._grid(ui.content, 2, 345)
	for key in CivicSystem.PROJECTS:
		var id: String = key
		var project: Array = CivicSystem.PROJECTS[id]
		var done = id in data.projects
		var box = ui._column(ui._panel(grid), 8)
		box.add_child(ui._label(project[0], 20, UITheme.GOLD))
		box.add_child(ui._label(project[1], 16, UITheme.MUTED))
		var error = "已完工" if done else ("担任镇长后可立项" if data.rank < 3 else ("建设点不足" if data.fund < project[2] else ""))
		ui.life_pages._button(box, "已完工" if done else "立项 · %d 建设点" % project[2], func():
			ui._confirm("立项建设" + project[0], "从公账支出 %d 建设点。" % project[2], "确认立项", func():
				_civic_action(func(): return civic.build(id))), 0, error)

func _civic_action(action: Callable, bundle_id: String = "") -> void:
	var completed: bool = not bundle_id.is_empty() and ui.game.civic.bundle_complete(bundle_id)
	var before = CivicSystem.prosperity(ui.game.state)
	var err: String = action.call()
	ui._flash(ui.game.civic.data.news if err.is_empty() else err, not err.is_empty())
	if err.is_empty(): ui.town.celebrate()
	ui._refresh()
	if err.is_empty() and not bundle_id.is_empty() and not completed and ui.game.civic.bundle_complete(bundle_id):
		var bundle = LifeCatalog.find("revival_bundles",bundle_id)
		var place: String = {"farm":"ranch","voyage":"harbor"}.get(bundle_id,"market")
		if place != ui.town.region: ui._travel(place)
		else: ui._return_town()
		ui._reveal_landmark(WorldArt.LANDMARKS[bundle_id],bundle.name+" · 竣工",bundle.reward)
	elif err.is_empty() and CivicSystem.prosperity(ui.game.state) > before:
		ui._return_town()
		ui._reveal_landmark(DistrictPlan.BELLS.get(ui.town.region,ui.town.player),"临川繁荣  %d / 5" % CivicSystem.prosperity(ui.game.state),"新商客已上岸，街巷渐见人烟。")

func _bundles() -> void:
	var civic=ui.game.civic
	for info in LifeCatalog.all("revival_bundles"):
		var id: String=info.id
		var progress=civic.bundle_progress(id)
		var box=ui._column(ui._panel(ui.content),8)
		box.add_child(ui._label(info.name+(" · 已竣工" if progress.complete else ""),22,UITheme.GOLD))
		box.add_child(ui._label(info.reward,16))
		for key in info.needs:
			var need: String=key
			var submitted=int(progress.submitted.get(key,0))
			var goal=int(info.needs[key])
			var available=civic.available_for_bundle(need)
			box.add_child(ui._label("%s · %d/%d · 持有 %d"%[CivicSystem.NEED_NAMES[key],submitted,goal,available],16))
			if submitted<goal:
				var amount=mini(goal-submitted,available)
				ui.life_pages._button(box,"提交"+CivicSystem.NEED_NAMES[key],func():_civic_action(func():return civic.submit_bundle(id,need,amount),id),0,"物资不足" if amount<=0 else "")
