class_name CivicPages
extends RefCounted

var ui
var tab = 0

func _init(owner) -> void:
	ui = owner

func render(page: int) -> void:
	if page == 21: _bundles()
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
	var day = int(ui.game.state.day)
	var evaluated = data.elections.any(func(result): return result.day == day)
	var next_day = ceili(day / 30.0) * 30 + (30 if evaluated else 0)
	ui._section(ui.content, "临川议事会", "calendar")
	ui._note(ui.content, "book", "  →  ".join(CivicSystem.RANKS),
		"临川游戏内的镇务晋升制度。每 30 天登记一轮，每次可竞选下一级。")
	if rank < 3:
		var next = CivicSystem.RANKS[rank + 1]
		var eligible = ui.game.state.reputation >= CivicSystem.REPUTATION[rank] and data.service >= CivicSystem.SERVICE[rank]
		var support = "满足资格后按声望计算支持率。" if not eligible else "预计支持率 %d%%。" % roundi(civic.chance() * 100)
		ui._note(ui.content, "calendar", "第 %d 天 · 竞选%s" % [next_day, next],
			"报名要求：声望 %d，完成委托 %d 件。%s" % [CivicSystem.REPUTATION[rank], CivicSystem.SERVICE[rank], support])
		ui.life_pages._button(ui.content, "登记竞选 " + next, func():
			ui._confirm("参加本轮竞选", "本轮只能登记一次。议事会会根据你的声望与完成的委托投票。", "确认参加", func(): _civic_action(civic.stand)),
			0, civic.election_error())
	for result in data.elections.duplicate().slice(-6):
		ui.content.add_child(ui._label("第 %d 天 · %s · %s" % [result.day, result.position, "当选" if result.won else "未通过"], 16, UITheme.MUTED))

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

func _civic_action(action: Callable) -> void:
	var err: String = action.call()
	ui._flash(ui.game.civic.data.news if err.is_empty() else err, not err.is_empty())
	if err.is_empty(): ui.town.celebrate()
	ui._refresh()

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
				ui.life_pages._button(box,"提交"+CivicSystem.NEED_NAMES[key],func():_civic_action(func():return civic.submit_bundle(id,need,amount)),0,"物资不足" if amount<=0 else "")
