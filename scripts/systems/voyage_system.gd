class_name VoyageSystem
extends RefCounted

const GOODS = ["盐茶箱", "青瓷器皿", "药草包", "烘干稻种", "丝布卷"]
const UPGRADE_COSTS = [26000, 56000, 96000]
var state: Dictionary
var life: LifeSystem
var data: Dictionary:
	get: return state.voyage

func _init(shared: Dictionary, living: LifeSystem) -> void:
	state = shared
	life = living
	if not state.has("voyage"):
		state.voyage = {"hull": 100.0, "stores": 100.0, "hull_upgrade": 0, "hold_upgrade": 0, "order": {},
			"active": life.data.region == "sea", "escort": false, "chart": {}, "rescue": {}, "delivered": {}, "berth": "",
			"returns": 0, "surveys": 0, "logs": [], "sailed": 0.0, "notice": ""}

func level() -> int:
	return int(LifeCatalog.find("boats", life.data.boat).get("level", 0))

func hull_max() -> int:
	return 100 + maxi(0, level() - 1) * 18 + int(data.hull_upgrade) * 22

func hold() -> int:
	return level() + int(data.hold_upgrade)

func buy_boat(id: String) -> String:
	var info = LifeCatalog.find("boats", id)
	if info.is_empty() or info.level <= level(): return "已拥有同级或更好的船。"
	var err = life.pay("购买船只_" + info.name, info.price)
	if not err.is_empty(): return err
	life.data.boat = id
	data.hull = float(hull_max())
	return ""

func upgrade(kind: String) -> String:
	if kind not in ["hull", "hold"] or level() == 0: return "请先在船坞购置一艘船。"
	var key = kind + "_upgrade"
	var tier = int(data[key])
	if tier >= UPGRADE_COSTS.size(): return "这项改装已完成。"
	var err = life.pay("船坞改装_" + ("龙骨" if kind == "hull" else "货舱"), UPGRADE_COSTS[tier])
	if err.is_empty():
		data[key] += 1
		if kind == "hull": data.hull = float(hull_max())
	return err

func order_for(route_id: String) -> Dictionary:
	var route = LifeCatalog.find("routes", route_id)
	if route.is_empty(): return {}
	return {"route": route_id, "name": GOODS[posmod(int(state.seed) + int(state.day) + int(route.depth), GOODS.size())],
		"crates": int(route.level) + (1 if int(state.day) % 3 == 0 else 0), "due": state.day + 3, "pay": 30000 + int(route.depth) * 26000}

func accept_order(route_id: String) -> String:
	var order = order_for(route_id)
	if order.is_empty(): return "这条航线没有货单。"
	if not data.order.is_empty() and data.order.due >= state.day: return "请先交完现有货单，或取消委托。"
	if data.delivered.get(route_id, 0) == state.day: return "这条航线今天的货物已送达。"
	if order.crates > hold() or LifeCatalog.find("routes", route_id).level > level(): return "船只航程或货舱容量不足。"
	var err = life.guard()
	if not err.is_empty(): return err
	data.order = order
	return ""

func cancel_order() -> String:
	if life.data.region == "sea": return "请返港后取消货单。"
	data.order = {}
	return ""

func wind() -> Vector2:
	var directions = [Vector2.RIGHT, Vector2(1, -1), Vector2.UP, Vector2(-1, -1), Vector2.LEFT, Vector2(1, 1)]
	return directions[posmod(int(state.day) + int(LifeCatalog.find("routes", life.data.route).depth), directions.size())].normalized()

func sail(route_id: String) -> String:
	if route_id=="star" and not life.data.revival_bundles.get("voyage",{}).get("complete",false): return "潮平远航包竣工后开放沉星海渊。"
	var route = LifeCatalog.find("routes", route_id)
	if route.is_empty(): return "这条航线不存在。"
	if data.active: return "请先返港结算这一趟航程。"
	if level() < route.level: return "船只航程不足，请购买更高等级的船。"
	if data.hull < 25: return "船体受损，请先在船坞修理。"
	var err = life.guard(10, route.fee)
	if not err.is_empty(): return err
	err = life.pay("出海补给_" + route.name, route.fee)
	if not err.is_empty(): return err
	life.spend(10, 30 + route.depth * 20)
	life.data.route = route_id
	life.data.region = "sea"
	life.data.positions.erase("sea")
	data.merge({"active": true, "escort": false, "sailed": 0.0, "stores": 100.0, "notice": "准备启航。"}, true)
	return ""

func travel(position: Vector2, distance: float, delta: float, fast: bool) -> String:
	if not data.active: return ""
	var route: String = life.data.route
	data.sailed += distance
	var reach = (66.0 - 8.0 * float(LifeCatalog.find("routes", route).depth)) * (0.82 if data.escort else 1.0)
	data.stores = maxf(0, data.stores - distance / reach)
	var rough = SeaPlan.hazards(route, position) or (route == "abyss" and state.today_weather == "暴雨" and fast)
	if rough:
		var loss = (3.0 + float(LifeCatalog.find("routes", route).depth) * 1.8) * delta * (1.8 if fast else 1.0)
		if "beacon" in state.civic.projects or life.data.revival_bundles.get("voyage",{}).get("complete",false): loss *= 0.6
		data.hull = maxf(0, data.hull - loss)
		data.notice = "进入暗礁或风浪区。减速，尽快驶离。"
	else: data.notice = "船况平稳。" if not data.escort else "正在拖带遇险船只，请返航。"
	if data.hull > 0 and data.stores > 0: return ""
	data.order = {} if data.order.get("route", "") == route else data.order
	data.active = false
	data.escort = false
	data.hull = 25.0
	_log("遇险拖回临川港。该航线货单作废。")
	return "船只无法继续航行，已由救援拖回临川港。该航线货单作废。"

func survey() -> String:
	var route: String = life.data.route
	if data.chart.has(route): return "该航标已绘入航海图。"
	var err = life.guard(4)
	if not err.is_empty(): return err
	life.spend(4, 12)
	data.chart[route] = state.day
	data.surveys += 1
	state.reputation += 5
	_log("勘测" + SeaPlan.POINTS[route][0][0] + "，声望 +5。")
	return ""

func deliver() -> String:
	var route: String = life.data.route
	if data.order.is_empty() or data.order.route != route: return "这一站没有待交付的货单。"
	if data.order.due < state.day: return "这份货单已超过交货日期。"
	var err = life.tx.commit("航海交货_" + data.order.name, int(data.order.pay), 0)
	if not err.is_empty(): return err
	_log("送达%s × %d，声望 +8。" % [data.order.name, data.order.crates])
	data.delivered[route] = state.day
	data.order = {}
	state.reputation += 8
	return ""

func rescue() -> String:
	var route: String = life.data.route
	if data.escort or data.rescue.get(route, 0) == state.day: return "今天已救援过这片海域的渔船。"
	if data.stores < 12: return "余粮不足 12，无法接引。"
	var err = life.guard()
	if not err.is_empty(): return err
	data.stores -= 12
	data.escort = true
	return ""

func berth() -> String:
	var stamp = "%d:%s" % [state.day, life.data.route]
	if data.berth == stamp: return "今天已在这处岛礁补给。"
	var err = life.pay("岛礁泊位补给", 5500)
	if not err.is_empty(): return err
	data.hull = minf(hull_max(), data.hull + 34)
	data.stores = minf(100, data.stores + 32)
	data.berth = stamp
	return ""

func repair() -> String:
	if level() == 0 or data.hull >= hull_max(): return "没有需要修理的船。"
	var err = life.pay("船坞维修", ceili((hull_max() - data.hull) * 75))
	if err.is_empty(): data.hull = float(hull_max())
	return err

func dock() -> void:
	if not data.active: return
	data.active = false
	if data.sailed >= 200: data.returns += 1
	_log("完成%s航程，驶过约 %.1f 海里。" % [LifeCatalog.find("routes", life.data.route).name, data.sailed / 105.0])
	if not data.escort: return
	data.escort = false
	data.rescue[life.data.route] = state.day
	state.reputation += 9
	life.tx.commit("平安带回遇险渔船", 48000, 0, {}, {}, true)
	_log("遇险渔船平安返港，赏金 ¥480，声望 +9。")

func _log(text: String) -> void:
	data.logs.push_front("第 %d 天 · %s" % [state.day, text])
	if data.logs.size() > 20: data.logs.resize(20)
