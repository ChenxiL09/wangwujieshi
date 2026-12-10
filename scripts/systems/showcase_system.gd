class_name ShowcaseSystem
extends RefCounted

const CAPACITY = [0,3,6,10]
const BUYERS = ["识货行家", "阔绰富商", "古玩老饕"]
var state: Dictionary
var life: LifeSystem
var rng: RNGService
var data: Dictionary:
	get: return life.data.showcase

func _init(shared: Dictionary, living: LifeSystem, randoms: RNGService) -> void:
	state = shared
	life = living
	rng = randoms
	life.data.merge({"showcase":{}, "revival_bundles":{}})
	data.merge({"level":1,"slots":[],"settled":0,"report":[],"revenue":0,"reputation":0,"last_auction":[],"open_market":{}})
	for slot in data.slots:
		if not slot.has("id"): slot["id"] = life.uid("display")

func capacity() -> int:
	return capacity_for(life.data)

static func capacity_for(living: Dictionary) -> int:
	var level = int(living.get("showcase",{}).get("level",1))
	var house_tier = int(LifeCatalog.find("houses",living.get("house","ancestral")).get("tier",1))
	var hall_space = [0,0,1,4,7][house_tier]
	return CAPACITY[level]+hall_space+(3 if living.revival_bundles.get("lantern",{}).get("complete",false) else 0)

func completed(id: String) -> bool:
	return life.data.revival_bundles.get(id,{}).get("complete",false)

func eligible(item: Dictionary) -> bool:
	if item.kind=="jade": return item.get("cut",false)
	if item.kind=="trophy": return item.get("quality","") in ["完整","完美","绝世"]
	return item.kind in ["antique","crafted","treasure"]

func base_value(item: Dictionary) -> int:
	if item.kind=="antique" and item.get("id","")=="relic_mermaid_eye": return int(state.cfg.relic.mermaid_eye.resale)
	return int(item.get("value",item.get("price",0)))

func list_item(source: String, index: int, asking: int = 0) -> String:
	if not data.open_market.is_empty(): return "开市中，收槌后可再整理展台。"
	if source not in ["bag","inventory","warehouse"]: return "物品来源无效。"
	var items: Array = state.inventory if source=="inventory" else life.data[source]
	if index<0 or index>=items.size() or not eligible(items[index]): return "这件物品尚不能陈列。先切割原石或修复古物。"
	if data.slots.size()>=capacity(): return "展台槽位已满。"
	if data.settled==state.day: return "今天晚市已结束，明天再上架。"
	var err = life.guard()
	if not err.is_empty(): return err
	var item: Dictionary = items[index]
	var base = base_value(item)
	var price = asking if asking>0 else roundi(base*1.15)
	if base<=0 or price>base*3 or price<base: return "标价须为估值的 1 至 3 倍。"
	if item.get("id","")=="relic_mermaid_eye":
		if item.id in state.relics.owned: state.relics.owned.erase(item.id)
		if state.relics.equipped.get("observation","")==item.id: state.relics.equipped.observation=""
	data.slots.append({"id":life.uid("display"),"item":item,"asking":price})
	items.remove_at(index)
	return ""

func take_back(index: int) -> String:
	if not data.open_market.is_empty(): return "开市中，收槌后可再整理展台。"
	if index<0 or index>=data.slots.size(): return "展品不存在。"
	life.data.warehouse.append(data.slots[index].item)
	data.slots.remove_at(index)
	return ""

func premium(item: Dictionary) -> bool:
	if item.kind == "trophy": return item.get("quality","") in ["完美","绝世"]
	if item.kind == "jade": return int(item.get("hidden",{}).get("quality",0)) >= 3
	return int(item.get("rarity",0)) >= 4

func prepare_market(festival: bool = false) -> String:
	if not data.open_market.is_empty(): return "晚市正在营业。"
	if data.settled == state.day: return "今晚已经收市。"
	var err = life.guard()
	if not err.is_empty(): return err
	if festival and not FestivalSystem.open_now(state,"auction"): return "奇珍拍卖会还没开场。"
	var lots = data.slots.filter(func(slot): return not festival or premium(slot.item))
	if lots.is_empty(): return "先上架一件珍品。" if not festival else "露天拍卖接受高品相猎获与稀世奇物。"
	var official = CivicSystem.edict_active(state,"festival") and not state.civic.edict.get("used",false) and festival
	var seal: bool = data.slots.any(func(slot): return slot.item.get("species","") == "gold_seal")
	var lots_data: Array = []
	for slot in lots: lots_data.append(_make_lot(slot,festival,seal,official and lots_data.is_empty()))
	life.data.minute = maxf(1080,life.data.minute)
	data.report.clear()
	data.last_auction.clear()
	data.open_market = {"day":int(state.day),"festival":festival,"lots":lots_data}
	if official: state.civic.edict.used = true
	return ""

func _make_lot(slot: Dictionary, festival: bool, seal: bool, official: bool) -> Dictionary:
	var item: Dictionary = slot.item
	var base = base_value(item)
	var buyer = posmod(int(data.reputation) + data.slots.find(slot),BUYERS.size())
	var rate = clampf(1.15+rng.fraction("npc")*.4+minf(.1,data.reputation*.003)+(.05 if not state.events.is_empty() else 0),1.15,1.65)
	var bids: Array = [{"buyer":BUYERS[buyer],"amount":roundi(base*rate)}]
	var contest = premium(item)
	if festival:
		rate = 2.5 + rng.fraction("npc")*1.03
		bids = [{"buyer":"州府藏家","amount":roundi(base*2.5)}, {"buyer":"江上画商","amount":roundi(base*lerpf(2.5,rate,.55))},
			{"buyer":"临川商会","amount":roundi(base*rate)}]
		if official: bids.append({"buyer":"京城豪客","amount":roundi(base*minf(4,rate+.52))})
	elif contest:
		bids.append({"buyer":BUYERS[(buyer+1)%BUYERS.size()],"amount":roundi(base*(rate+.30))})
		if item.get("quality","") == "绝世": bids.append({"buyer":BUYERS[buyer],"amount":roundi(base*(rate+.60))})
	if life.home.has_set("curio"):
		for bid in bids: bid.amount = roundi(float(bid.amount)*1.10)
	var bonus = (1.2 if completed("lantern") else 1.0)*(1.15 if completed("wild") else 1.0)*(1.25 if seal else 1.0)
	if CivicSystem.edict_active(state,"trade"): bonus *= 1.30
	if state.day <= state.get("festival",{}).get("traffic_until",0): bonus *= 1.20
	var quote = int(bids.back().amount)
	var winner_cap = base*4 if festival else 0
	return {"id":slot.id,"name":item.name,"item":item.duplicate(true),"bids":bids,"asking":slot.asking,"quote":quote,
		"bonus":bonus,"cap":winner_cap,"risk":rng.fraction("npc"),"resolved":false,"gross":0,"net":0,"haggle":false}

func close_lot(index: int, ask_for_more: bool) -> Dictionary:
	var session: Dictionary = data.open_market
	var lots: Array = session.get("lots",[])
	if index < 0 or index >= lots.size(): return {}
	var lot: Dictionary = lots[index]
	if lot.resolved: return lot
	var slots = data.slots.filter(func(slot): return slot.id == lot.id)
	if slots.is_empty(): return {}
	lot.haggle = ask_for_more
	var accepted = int(lot.quote) >= int(lot.asking)
	if ask_for_more: accepted = accepted and float(lot.risk) >= .28
	if accepted:
		var gross = roundi(float(lot.quote)*float(lot.bonus)*(1.15 if ask_for_more else 1.0))
		if int(lot.cap) > 0: gross = mini(gross,int(lot.cap))
		if not life.tx.commit("万物行展台成交_"+lot.name,gross,0,{}, {},true).is_empty(): return {}
		var interest = roundi(gross*.15) if state.get("debt_plan",{}).get("overdue",false) else 0
		if interest > 0: life.tx.commit("商会展期抵息",-interest,0,{}, {},true)
		lot.gross = gross
		lot.net = gross-interest
		data.revenue += lot.net
		data.reputation += 1
		state.reputation += 1
		if lot.item.get("origin","") == "sea": FuturesSystem.move_tomorrow(state,"sea_relic",.035)
		data.report.append("%s · 成交 %s%s" % [lot.name,UITheme.money(gross)," · 抵息 "+UITheme.money(interest) if interest > 0 else ""])
		data.slots.erase(slots[0])
	else:
		data.report.append(lot.name+" · 流拍，展品留待明日。")
	lot.resolved = true
	return lot

func finish_market() -> void:
	if data.open_market.is_empty(): return
	var lots: Array = data.open_market.lots
	for i in range(lots.size()): close_lot(i,false)
	data.last_auction = lots.duplicate(true)
	data.open_market.clear()
	data.settled = int(state.day)

func settle() -> void:
	if data.settled == state.day: return
	if not data.open_market.is_empty() or prepare_market().is_empty():
		finish_market()
	else:
		data.settled = int(state.day)
		data.report.clear()
		data.last_auction.clear()

func quick_display() -> int:
	var candidates = life.data.warehouse.filter(func(item): return eligible(item) and premium(item) and base_value(item) > 0)
	candidates.sort_custom(func(a,b): return base_value(a) > base_value(b))
	var moved = 0
	for item in candidates:
		var index = life.data.warehouse.find(item)
		if not list_item("warehouse",index).is_empty(): break
		moved += 1
	return moved

func upgrade() -> String:
	if data.level>=3: return "已是三级万物行。"
	var err = life.pay("万物行展台扩建",60000 if data.level==1 else 150000)
	if err.is_empty(): data.level+=1
	return err

func claim_warehouse(index: int) -> String:
	if index<0 or index>=life.data.warehouse.size(): return "仓库物品不存在。"
	var item: Dictionary = life.data.warehouse[index]
	var err = life.guard()
	if not err.is_empty(): return err
	if item.kind=="coins": err=life.tx.commit("远征铜钱入账",int(item.value),0)
	elif item.kind=="jade":
		if state.inventory.size()>=state.cfg.inventory_capacity: return "原石仓库已满。"
		state.inventory.append(item)
	else:
		if life.data.bag.size()>=60: return "行囊已满。"
		life.data.bag.append(item)
	if err.is_empty(): life.data.warehouse.remove_at(index)
	return err

func repay(amount: int) -> String:
	if amount<=0 or amount>state.debt: return "请输入有效还款金额。"
	var err = life.tx.commit("偿还商会债务",-amount,0,{"debt":state.debt-amount})
	if not err.is_empty(): return err
	if state.has("debt_plan"):
		state.debt_plan.paid+=amount
		var needed = 0
		for bill in state.cfg.debt_installments:
			if bill.day in state.debt_plan.checked: needed=int(bill.cumulative)
		if state.debt_plan.paid>=needed: state.debt_plan.overdue=false; state.debt_plan.notice="本期还款已达标。"
	life.unlock_for_day()
	return ""
