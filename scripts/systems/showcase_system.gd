class_name ShowcaseSystem
extends RefCounted

const CAPACITY = [0,3,6,10]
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
	data.merge({"level":1,"slots":[],"settled":0,"report":[],"revenue":0,"reputation":0})

func capacity() -> int:
	return CAPACITY[int(data.level)] + (3 if completed("lantern") else 0)

func completed(id: String) -> bool:
	return life.data.revival_bundles.get(id,{}).get("complete",false)

func eligible(item: Dictionary) -> bool:
	if item.kind=="jade": return item.get("cut",false)
	if item.kind=="trophy": return item.get("quality","") in ["完整","完美"]
	return item.kind in ["antique","crafted","treasure"]

func base_value(item: Dictionary) -> int:
	if item.kind=="antique" and item.get("id","")=="relic_mermaid_eye": return int(state.cfg.relic.mermaid_eye.resale)
	return int(item.get("value",item.get("price",0)))

func list_item(source: String, index: int, asking: int = 0) -> String:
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
	data.slots.append({"item":item,"asking":price})
	items.remove_at(index)
	return ""

func take_back(index: int) -> String:
	if index<0 or index>=data.slots.size(): return "展品不存在。"
	life.data.warehouse.append(data.slots[index].item)
	data.slots.remove_at(index)
	return ""

func settle() -> void:
	if data.settled==state.day: return
	data.settled=state.day
	data.report.clear()
	life.data.minute=maxf(1080,life.data.minute)
	var seal: bool = data.slots.any(func(s): return s.item.get("species","")=="gold_seal")
	for slot in data.slots.duplicate():
		var item: Dictionary = slot.item
		var rate = clampf(1.15+rng.fraction("npc")*.4+minf(.1,data.reputation*.003)+(.05 if not state.events.is_empty() else 0),1.15,1.65)
		var offered = roundi(base_value(item)*rate)
		if offered<int(slot.asking): data.report.append(item.name+"：藏家暂未应价，展品继续保留。"); continue
		var bonus = (1.2 if completed("lantern") else 1.0)*(1.15 if completed("wild") else 1.0)*(1.25 if seal else 1.0)
		var gross = roundi(offered*bonus)
		life.tx.commit("万物行展台成交_"+item.name,gross,0,{}, {},true)
		var interest = roundi(gross*.15) if state.get("debt_plan",{}).get("overdue",false) else 0
		if interest>0: life.tx.commit("商会展期抵息",-interest,0,{}, {},true)
		data.revenue+=gross-interest
		data.reputation+=1
		state.reputation+=1
		data.report.append("%s · 藏家成交 %s%s" % [item.name,UITheme.money(gross)," · 抵息 "+UITheme.money(interest) if interest>0 else ""])
		data.slots.erase(slot)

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
	return ""
