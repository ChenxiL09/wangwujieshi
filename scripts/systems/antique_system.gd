class_name AntiqueSystem
extends RefCounted

const SPECIAL = "relic_mermaid_eye"
const DAILY_COUNT = 4

var state: Dictionary
var synergy: SynergyService
var tx: TransactionService
var life: LifeSystem

func _init(shared_state: Dictionary, relic_service: SynergyService, tx_service: TransactionService, living: LifeSystem) -> void:
	state = shared_state
	synergy = relic_service
	tx = tx_service
	life = living

func refresh_stall() -> void:
	if state.get("antique_day", 0) == state.day: return
	var legacy_sale = not state.has("antique_day") and not state.antique_stall.is_empty() and state.antique_stall[0].get("sold", false)
	state.antique_day = state.day
	state.antique_stall = [{"id": SPECIAL, "name": "人鱼之眼", "kind": "antique",
		"price": state.cfg.relic.mermaid_eye.price, "hint": state.cfg.relic.mermaid_eye.hint,
		"sold": legacy_sale or synergy.own_relic(SPECIAL)}]
	var catalog = LifeCatalog.all("treasures").filter(func(item): return item.id != SPECIAL)
	var start = posmod(int(state.seed) + (int(state.day) - 1) * DAILY_COUNT, catalog.size())
	for offset in range(DAILY_COUNT):
		var item = catalog[(start + offset) % catalog.size()]
		state.antique_stall.append({"id": item.id, "price": roundi(item.price * 1.35), "sold": false})

func buy(id: String = SPECIAL) -> String:
	var available = state.antique_stall.filter(func(offer): return offer.id == id)
	if available.is_empty(): return "这件古玩今天没有上架。"
	var item: Dictionary = available[0]
	if item.sold: return "这件古玩今天已经卖出。"
	if id != SPECIAL:
		if life.data.bag.size() >= 60: return "行囊已满。"
		var info = LifeCatalog.find("treasures", id)
		var purchase = life.pay("购入古董_" + info.name, item.price)
		if purchase.is_empty():
			life.acquire_treasure(info)
			item.sold = true
		return purchase
	var price: int = item.price
	if state.cash < price:
		return "现金不足。"
	var err := tx.commit("购入古董_人鱼之眼", -price, 1, {"inventory": _append(item)}, {"item": item.id, "price": price})
	if err != "":
		return err
	item["sold"] = true
	synergy.state.relics.owned.append(SPECIAL)
	return ""

func _append(item: Dictionary) -> Array:
	var copy: Dictionary = item.duplicate(true)
	copy["acquired_day"] = state.day
	var inventory: Array = state.inventory.duplicate(true)
	inventory.append(copy)
	return inventory

func sell(index: int) -> String:
	if index < 0 or index >= state.inventory.size():
		return "请选择藏品。"
	var item = state.inventory[index]
	if item.kind != "antique":
		return "这不是古董。"
	var resale: int = roundi(state.cfg.relic.mermaid_eye.resale*(1.15 if life.data.revival_bundles.get("wild",{}).get("complete",false) else 1))
	var err := tx.commit("出售古董_%s" % item.id, resale, 1, {"inventory": _remove(index)}, {"item": item.id, "price": resale})
	if err != "":
		return err
	if item.id == SPECIAL and SPECIAL in synergy.state.relics.owned:
		synergy.state.relics.owned.erase(SPECIAL)
		if synergy.equipped(SPECIAL):
			synergy.state.relics.equipped.observation = ""
	return ""

func _remove(index: int) -> Array:
	var inventory: Array = state.inventory.duplicate(true)
	inventory.remove_at(index)
	return inventory

func research_loot(index: int) -> String:
	if index<0 or index>=life.data.bag.size() or life.data.bag[index].kind!="antique_relic": return "请选择蒙尘古物。"
	var err=life.pay("古玩斋研究修复",5000)
	if not err.is_empty(): return err
	var item: Dictionary=life.data.bag[index]
	item.kind="treasure"
	item["restored"]=true
	item["slot"]=item.get("slot","decor")
	item["price"]=item.value
	item["shape"]="treasure"
	return ""
