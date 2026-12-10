class_name HarborPages
extends RefCounted

const TABS = ["登船", "船坞", "航运商会", "航海日志"]
var ui
var tab = 0

func _init(owner) -> void:
	ui = owner

func activate() -> void:
	tab = {"yard": 1, "cargo": 2}.get(ui.game.life.data.selected, 0)

func render(page: int) -> void:
	if page == 19:
		_at_sea()
		return
	var voyage: VoyageSystem = ui.game.voyage
	var boat = LifeCatalog.find("boats", ui.game.life.data.boat)
	ui._note(ui.content, "water", "临川港 · " + boat.get("name", "尚未购船"),
		"船体 %d / %d · 货舱 %d 箱。购船后可选航线。按 H 指路去港区或在海上返航。" %
		[voyage.data.hull if voyage.level() > 0 else 0, voyage.hull_max() if voyage.level() > 0 else 0, voyage.hold()])
	ui.life_pages._tabs(TABS, tab, func(i): tab = i)
	match tab:
		0: _routes()
		1: _shipyard()
		2: _shipping()
		3: _logbook()

func _routes() -> void:
	var voyage: VoyageSystem = ui.game.voyage
	if CivicSystem.hearts_for(ui.game.state,"captain") >= 4:
		var danger = "今日暴雨，过迷雾远海应减速。" if ui.game.state.today_weather == "暴雨" else "浅湾东侧、珊瑚南端有暗礁。"
		ui._note(ui.content,"water","阮船长的潮簿",danger+" 舱内珍货估值超 ¥1,450 时，留心黑帆包抄。")
	if voyage.data.get("galley_ready",false):
		ui._note(ui.content,"wheat","春来鱼脍已装进食篮","下一趟远航，船速与炮击装填速度 +20%。")
	var rations: bool = voyage.data.get("rations",false)
	_action(ui.content,"胡萝卜干粮 · " + ("启用" if rations else "停用"),func():
		voyage.data["rations"] = not rations
		return "", "开启后每趟消耗谷仓 2 份胡萝卜，增加 22 补给。")
	for route in LifeCatalog.all("routes"):
		var id: String = route.id
		var port = ui._column(ui._panel(ui.content), 8)
		var sites = SeaPlan.POINTS[id]
		port.add_child(ui._label("%s · %d km · %s / %s" % [route.name, route.km, sites[0][0], sites[1][0]], 18, UITheme.GOLD))
		var reason = "需要 %d 级船只" % route.level if voyage.level() < route.level else ""
		if id=="star" and not ui.game.civic.bundle_complete("voyage"): reason="潮平远航包竣工后开放"
		_action(port, "%s · 启航 %s" % [route.name, UITheme.money(route.fee)], func():
			var err = voyage.sail(id)
			if err.is_empty(): ui._travel("sea",true)
			return err, "左键蓄力鱼叉，右键舷炮，R 声呐搜寻沉船。", reason, route.fee)

func _shipyard() -> void:
	var voyage: VoyageSystem = ui.game.voyage
	var row = ui._grid(ui.content, 3, 260)
	for boat in LifeCatalog.all("boats"):
		var id: String = boat.id
		var art = boat.duplicate()
		art.shape = "boat"
		var box = ui.life_pages._tile(row, art, "最大航程 %d km · 基础货舱 %d 箱" % [boat.range, boat.level])
		_action(box, "购买 " + UITheme.money(boat.price), func(): return voyage.buy_boat(id), "船已停靠临川码头，可以去登船。", "已拥有同级或更好的船" if voyage.level() >= boat.level else "", boat.price)
	if voyage.level() < 1: return
	ui._section(ui.content, "维修和改装", "cut")
	var workbench = ui._grid(ui.content, 3, 260)
	var repair_cost = ceili((voyage.hull_max() - voyage.data.hull) * 75)
	_action(workbench, "修理船体 " + UITheme.money(repair_cost), voyage.repair, "龙骨和外板都修好了。", "船体完好" if repair_cost <= 0 else "", repair_cost)
	for part in [["hull", "龙骨"], ["hold", "货舱"]]:
		var kind: String = part[0]
		var tier = int(voyage.data[kind + "_upgrade"])
		var list = VoyageSystem.UPGRADE_COSTS
		var cost = list[tier] if tier < list.size() else 0
		_action(workbench, "%s %s" % [part[1], UITheme.money(cost) if cost > 0 else "已改满"], func(): return voyage.upgrade(kind),
			"改装完成。", "已改装三次" if cost == 0 else "", cost)
	ui.content.add_child(ui._label("每级龙骨增加 22 船体，每级货舱多装一箱。", 16, UITheme.MUTED))
	_armory(voyage)

func _armory(voyage: VoyageSystem) -> void:
	ui._section(ui.content,"四槽船用武装","cut","海兽硬鳞 %d" % voyage.data.sea_materials)
	var rack = ui._grid(ui.content,2,385)
	var slots = {"bow":"船首 · 左键","side":"舷炮 · 右键 / Q","stern":"船尾 · Space","mast":"桅杆 · R"}
	for slot in VoyageSystem.ARMAMENTS:
		var key: String = slot
		var group = ui._column(ui._panel(rack),7)
		group.add_child(ui._label(slots[key],18,UITheme.GOLD))
		for i in range(3):
			var tier = i
			var current = int(voyage.data.armaments[key])
			var title: String = VoyageSystem.ARMAMENTS[key][tier]
			var paid = tier == 0 or voyage.data.armed_parts.has("%s:%d"%[key,tier])
			var price = "" if paid else (" · 2 铁矿" if tier == 1 else " · 2 星陨矿 + 硬鳞")
			_action(group,title+price,func(): return voyage.fit_armament(key,tier),"武装已安装。","已安装" if current == tier else "",0 if paid else 8500*tier)

func _shipping() -> void:
	var voyage: VoyageSystem = ui.game.voyage
	var current = voyage.data.order
	if not current.is_empty():
		var route = LifeCatalog.find("routes", current.route)
		var detail = "第 %d 天前送到%s的%s。" % [current.due, route.name, SeaPlan.POINTS[current.route][1][0]]
		ui._note(ui.content, "crate", "舱内货物 · %s × %d" % [current.name, current.crates], detail)
		_action(ui.content, "取消当前货单", voyage.cancel_order, "货物已卸到航运商会。")
	for route in LifeCatalog.all("routes"):
		var id: String = route.id
		var order = voyage.order_for(id)
		var box = ui._column(ui._panel(ui.content), 8)
		box.add_child(ui._label("%s · %s × %d" % [SeaPlan.POINTS[id][1][0], order.name, order.crates], 19, UITheme.GOLD))
		box.add_child(ui._label("第 %d 天截止 · 运费 %s · 声望 +8" % [order.due, UITheme.money(order.pay)], 16, UITheme.MUTED))
		var reason = ""
		if voyage.level() < route.level or voyage.hold() < order.crates: reason = "航程或货舱容量不足"
		elif voyage.data.delivered.get(id, 0) == ui.game.state.day: reason = "该航线今天已交货"
		elif not current.is_empty() and current.due >= ui.game.state.day: reason = "还有一份未交付的货单"
		_action(box, "装货并接单", func(): return voyage.accept_order(id), "货物已装船。选对应航线，再到海岛货栈交付。", reason)

func _logbook() -> void:
	var v = ui.game.voyage.data
	ui._section(ui.content, "已测绘海图 %d / 4" % v.chart.size(), "book", "海王印记 %d / 4 · 往返 %d 趟" % [v.sea_marks.size(),v.returns])
	for route in LifeCatalog.all("routes"):
		var chart = "第 %d 天完成记录" % v.chart[route.id] if v.chart.has(route.id) else "航标尚未测绘"
		var king = "海王印记已入库" if v.sea_marks.has(route.id) else SeaBossSystem.NAMES[route.id]
		ui.content.add_child(ui._label("%s · %s · %s" % [route.name,chart,king],17,UITheme.MUTED))
	for entry in v.logs:
		ui.content.add_child(ui._label(entry, 16))

func _at_sea() -> void:
	var voyage: VoyageSystem = ui.game.voyage
	var selected: String = ui.game.life.data.selected
	var route: String = ui.game.life.data.route
	ui._section(ui.content, LifeCatalog.find("routes", route).name, "water",
		"船体 %d / %d · 补给 %d%%" % [voyage.data.hull, voyage.hull_max(), voyage.data.stores])
	match selected:
		"hold":
			ui._note(ui.content,"crate","船舱 %d / %d"%[voyage.data.sea_hold.size(),voyage.salvage_capacity()],"临时收获估值 %s。船体失守会遗失货物。按 H 标记返港航线。"%UITheme.money(voyage.cargo_value()))
			for i in range(voyage.data.sea_hold.size()):
				var item: Dictionary = voyage.data.sea_hold[i]
				var index = i
				var box = ui._column(ui._panel(ui.content),9)
				box.add_child(ui._label("%s · %s" % [item.name,UITheme.money(item.value)],18))
				_action(box,"弃货",func(): return voyage.jettison(index),"已卸下这份海货。")
		"survey":
			ui._note(ui.content, "book", SeaPlan.POINTS[route][0][0], "记录位置及海况，给临川港留下新的航标资料。每片海域首次测绘增加 5 声望。")
			_action(ui.content, "测绘航标", voyage.survey, "航标已记入海图，声望 +5。", "已绘入海图" if voyage.data.chart.has(route) else "")
		"cargo":
			ui._note(ui.content, "crate", SeaPlan.POINTS[route][1][0], "在限期内把航运商会指定的货箱带到这里，即可结算运费。")
			var order = voyage.data.order
			var active = order.get("route", "") == route and order.due >= ui.game.state.day
			if active: ui.content.add_child(ui._label("%s × %d · 运费 %s" % [order.name, order.crates, UITheme.money(order.pay)], 18))
			_action(ui.content, "交付货箱", voyage.deliver, "货物已送达，运费到账，声望 +8。", "这一站没有有效货单" if not active else "")
		"anchor":
			ui._note(ui.content, "water", SeaPlan.POINTS[route][2][0], "临时靠泊，修理 34 点船体并恢复 32% 补给。每天可用一次。")
			_action(ui.content, "靠泊补给 ¥55", voyage.berth, "船体修理和补给完成。", "今天已在此补给" if voyage.data.berth == "%d:%s" % [ui.game.state.day, route] else "", 5500)
		"rescue":
			ui._note(ui.content, "water", "接引遇险渔船", "接引需消耗 12% 补给，拖带时航速降低。安全送回临川港后领取 ¥480 和 9 点声望。")
			_action(ui.content, "放下拖缆", func():
				var err = voyage.rescue()
				if err.is_empty(): ui._mark_area("harbor")
				return err, "渔船已接上拖缆。沿金色返航路线送它回临川港。", "今天已接引过" if voyage.data.escort or voyage.data.rescue.get(route, 0) == ui.game.state.day else "")

func _action(parent: Node, label: String, callback: Callable, message: String, reason: String = "", cost: int = 0) -> void:
	ui.life_pages._button(parent, label, func(): ui._life_act(callback, message), cost, reason)
