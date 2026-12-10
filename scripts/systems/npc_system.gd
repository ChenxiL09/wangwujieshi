class_name NPCSystem
extends RefCounted
## §11 NPC 轻量实现：老周（原石摊贩）——有限现金/容量/日预算，买入玩家原石后需周转。
## §4.9 外部市场：老周买入的货物进入其库存，售出给终端市场（每日回笼部分现金）。

var state: Dictionary
var rng: RNGService

func _init(shared_state: Dictionary, randoms: RNGService) -> void:
	state = shared_state
	rng = randoms

func step() -> void:
	var lao = state.npc.lao_zhou
	lao["daily_spent"] = 0
	lao["cash"] += _turnover(lao)  # 库存周转回笼资金
	# 外部市场消耗一部分库存
	var sold := mini(lao.inventory.size(), 2)
	for i in range(sold):
		lao.inventory.remove_at(0)
	lao["cash"] = mini(lao.cash, state.cfg.npc.lao_zhou.cash)  # 资金有上限

func _turnover(lao: Dictionary) -> int:
	## 库存周转：按库存数量回笼少量资金（垂直切片简化）。
	var n: int = lao.inventory.size()
	var gain := 0
	for i in range(n):
		gain += min(rng.integer("npc", 150000, 300000), 300000)
	return gain

func offer_buy(item: Dictionary) -> Dictionary:
	## 老周是否收购玩家原石：库存容量 + 日预算 + 资金上限。
	var lao = state.npc.lao_zhou
	if lao.inventory.size() >= lao.capacity:
		return {"ok": false, "reason": "老周库存已满，暂时不收。"}
	if lao.daily_spent >= lao.daily_budget:
		return {"ok": false, "reason": "老周今日预算已用完。"}
	var price := maxi(1, roundi(item.get("value", item.get("price", 1)) * 0.75))
	if price > lao.cash:
		return {"ok": false, "reason": "老周现金不足。"}
	return {"ok": true, "price": price}

func complete_sale(item: Dictionary) -> int:
	var lao = state.npc.lao_zhou
	var price := maxi(1, roundi(item.get("value", item.get("price", 1)) * 0.75))
	lao.cash -= price
	lao.daily_spent += price
	lao.inventory.append({"id": item.id, "kind": item.kind})
	return price