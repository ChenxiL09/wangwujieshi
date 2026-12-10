class_name AntiqueSystem
extends RefCounted

const SPECIAL = "relic_mermaid_eye"
const DAILY_COUNT = 4

var state: Dictionary
var synergy: SynergyService
var tx: TransactionService
var life: LifeSystem
var rng: RNGService

func _init(shared_state: Dictionary, relic_service: SynergyService, tx_service: TransactionService, living: LifeSystem, randoms: RNGService) -> void:
	state = shared_state
	synergy = relic_service
	tx = tx_service
	life = living
	rng = randoms

func refresh_stall() -> void:
	refresh_cases()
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

func refresh_cases() -> void:
	if int(state.get("case_day",0)) != int(state.day):
		state["case_day"] = int(state.day)
		state["antique_cases"] = []
	var stock: Array = state.antique_cases
	var catalog = LifeCatalog.all("treasures").filter(func(item): return item.id != SPECIAL and item.get("rarity",0) >= 2)
	var limit = 6 if CivicSystem.hearts_for(state,"lin") >= 3 else 5
	while stock.size() < limit:
		var sealed = stock.size() == 5
		var model: Dictionary = catalog[rng.integer("blindbox",0,catalog.size()-1)]
		var genuine = rng.fraction("blindbox") < (.80 if sealed else .49)
		if not sealed:
			var real = stock.filter(func(item): return item.genuine).size()
			if real >= 3: genuine = false
			elif stock.size()-real >= 3: genuine = true
		stock.append({"id":model.id,"genuine":genuine,"sealed":sealed,"sold":false,"bargained":false,"review":{},
			"price":rng.integer("blindbox",185,278)*100,"marks":_case_marks(genuine,model)})

func _case_marks(genuine: bool, model: Dictionary) -> Array:
	match model.id:
		"vase":
			return ["光从釉层散开，细裂沿着器壁。","底足有旧窑火石红，款字与器形相合。"] if genuine else ["亮处有大小相同的现代气泡。","印章款识倒置，底足见新磨轮纹。"]
		"shell","crown","orb":
			return ["凸棱由深及浅，细纹顺着生长方向。","凹处的沉积薄厚不一，沾着细盐粒。"] if genuine else ["看似自然的划痕以同一间隔重复。","背面有模线和大小相同的气泡。"]
		"map":
			return ["颜料渗进纸中，转角处留着旧折痕。","旧潮印透到背面，纸纤维疏密不一。"] if genuine else ["字迹浮在纸面，边缘有规则的色点。","正面有潮印，背面仍白而平整。"]
	return ["包浆沿常摸的位置变浅，接缝处颜色更深。","暗处的刻痕深浅有序，磨耗与朝向相合。"] if genuine else ["氧化色处处相同，边角也没有磨耗。","刻字末端平直，背面留着等距的新磨纹。"]

func review_case(index: int, zone: int) -> String:
	if index < 0 or index >= state.antique_cases.size() or zone not in [0,1]: return ""
	var item: Dictionary = state.antique_cases[index]
	if item.sold: return ""
	item.review[str(zone)] = true
	return item.marks[zone]

func bargain_case(index: int, observed_fake: bool) -> String:
	if index < 0 or index >= state.antique_cases.size(): return "这件货已换过。"
	var item: Dictionary = state.antique_cases[index]
	if item.sold or item.bargained or item.review.is_empty(): return "看过实物后，每件货可以议价一次。"
	var err = life.guard()
	if not err.is_empty(): return err
	item.bargained = true
	var fair: bool = observed_fake != item.genuine
	if fair: item.price = roundi(item.price * (.68 if observed_fake else .88))
	return ""

func buy_case(index: int) -> String:
	if index < 0 or index >= state.antique_cases.size(): return "这件货已换过。"
	var item: Dictionary = state.antique_cases[index]
	if item.sold or life.data.bag.size() >= 60: return "已经售出，或行囊已满。"
	var info = LifeCatalog.find("treasures",item.id)
	var err = life.pay("古玩斋盲件购入",int(item.price))
	if not err.is_empty(): return err
	item.sold = true
	if item.genuine: life.acquire_treasure(info)
	else: life.data.bag.append({"uid":life.uid("copy"),"name":"仿件 · "+info.name,"kind":"replica","species":info.id,"value":3300,"shape":"treasure","rarity":1})
	return ""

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
