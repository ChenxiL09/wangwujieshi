class_name FarmSystem
extends RefCounted

const SOILS = {
	"loam": {"name": "沃土", "level": 1, "cost": 1500, "color": "906240"},
	"sand": {"name": "砂壤", "level": 2, "cost": 4000, "color": "b68e5a"},
	"marsh": {"name": "湿泥地", "level": 2, "cost": 3800, "color": "665e47"},
	"cold": {"name": "冻土", "level": 3, "cost": 6500, "color": "747e8c"}
}
const LEVEL_COST = [0, 0, 29000, 68000, 125000]
const LEVEL_HARVESTS = [0, 0, 3, 9, 17]

var state: Dictionary
var tx: TransactionService
var life: LifeSystem
var data: Dictionary:
	get: return state.farm

func _init(shared_state: Dictionary, tx_service: TransactionService, living: LifeSystem) -> void:
	state = shared_state
	tx = tx_service
	life = living
	var defaults = {"level": clampi(ceili(data.unlocked / 3.0), 1, 4), "seeds": {"hay": 2, "carrot": 1}, "outputs": {"hay": 10}, "harvested": 0, "selected_seed": "hay", "special_crops":{}}
	data.merge(defaults)
	for i in range(data.plots.size()):
		var plot: Dictionary = data.plots[i]
		if not plot.has("soil"): plot.soil = "loam" if i < 2 or (plot.crop != "" and i < data.unlocked) else ""

func crop_info(id: String) -> Dictionary:
	if id == "wheat":
		return {"id": "wheat", "name": "小麦", "soil": "loam", "days": state.cfg.wheat.days, "level": 1, "shape": "wheat"}
	return LifeCatalog.find("crops", id)

static func produce_info(id: String) -> Dictionary:
	var info = LifeCatalog.find("crops", id)
	return LifeCatalog.find("farm_goods", id) if info.is_empty() else info

func upgrade_error() -> String:
	var next = int(data.level) + 1
	if next >= LEVEL_COST.size(): return "耕地已扩大到 12 块。"
	if data.harvested < LEVEL_HARVESTS[next]: return "需要累计收获 %d 次。" % LEVEL_HARVESTS[next]
	return life.guard(0, LEVEL_COST[next])

func upgrade_land() -> String:
	var err = upgrade_error()
	if not err.is_empty(): return err
	var next = int(data.level) + 1
	err = life.pay("农庄扩建_耕地", LEVEL_COST[next])
	if err.is_empty():
		data.level = next
		data.unlocked = mini(data.plots.size(), 3 * next)
	return err

func prepare_error(index: int, soil: String) -> String:
	if index < 0 or index >= data.unlocked: return "先扩建农庄，才能开垦这里。"
	if not SOILS.has(soil): return "没有这种土壤。"
	var plot: Dictionary = data.plots[index]
	if not plot.crop.is_empty(): return "有作物时不能改造土壤。"
	if plot.soil == soil: return "已经是这种土壤。"
	if data.level < SOILS[soil].level: return "需要 %d 级耕地。" % SOILS[soil].level
	return life.guard(4, SOILS[soil].cost)

func prepare(index: int, soil: String) -> String:
	var err = prepare_error(index, soil)
	if not err.is_empty(): return err
	err = life.pay("开垦_" + SOILS[soil].name, SOILS[soil].cost)
	if err.is_empty():
		data.plots[index].soil = soil
		life.spend(4, 12)
	return err

func store_seeds(id: String, count: int) -> void:
	data.seeds[id] = data.seeds.get(id, 0) + count
	if not life.data.collections.plants.has(id):
		life.record("plants", {"species": id, "name": crop_info(id).name})

func buy_seeds(id: String) -> String:
	var prices = {"hay": 1800, "carrot": 3500}
	if not prices.has(id): return "这种种子需要去野外采集。"
	var err = life.pay("农庄种子_" + crop_info(id).name, prices[id])
	if err.is_empty(): store_seeds(id, 3)
	return err

func trade_output(id: String, quantity: int) -> String:
	var info = produce_info(id)
	if info.is_empty() or quantity < 1 or data.outputs.get(id, 0) < quantity: return "农庄仓库没有这么多产品。"
	var err = tx.commit("农产出货_" + info.name, roundi(info.price * quantity * (1.12 if "market" in state.civic.projects else 1.0)*(1.15 if life.data.revival_bundles.get("wild",{}).get("complete",false) else 1)), 0)
	if err.is_empty(): data.outputs[id] -= quantity
	return err

func sell(index: int, price: float) -> String:
	if index < 0 or index >= state.inventory.size() or state.inventory[index].kind != "wheat":
		return "请选择仓库里的小麦。"
	var item: Dictionary = state.inventory[index]
	var value = roundi(item.quantity * price * state.cfg.wheat.sale_factor*(1.15 if life.data.revival_bundles.get("wild",{}).get("complete",false) else 1))
	var inventory: Array = state.inventory.duplicate(true)
	inventory.remove_at(index)
	return tx.commit("出售小麦", value, 1, {"inventory": inventory}, {"item": item.id, "value": value})

# ---------- 种植 ----------
func plant_error(plot_index: int, crop: String) -> String:
	if plot_index < 0 or plot_index >= data.unlocked: return "该地块未解锁。"
	var plot: Dictionary = data.plots[plot_index]
	var info = crop_info(crop)
	if info.is_empty(): return "没有这种作物。"
	if not plot.crop.is_empty(): return "该地块已有作物。"
	if data.level < info.level: return "需要 %d 级耕地。" % info.level
	if plot.soil != info.soil: return "需要%s。" % SOILS[info.soil].name
	if crop == "wheat":
		if state.ap < 1: return "今日行动点不足。"
		return life.guard(0, state.cfg.wheat.seed_cost)
	if data.seeds.get(crop, 0) < 1: return "没有这种种子。"
	return life.guard(3)

func plant(plot_index: int, crop: String) -> String:
	var err = plant_error(plot_index, crop)
	if not err.is_empty(): return err
	var plot: Dictionary = data.plots[plot_index]
	var info = crop_info(crop)
	if crop == "wheat":
		var cost: int = state.cfg.wheat.seed_cost
		err = tx.commit("种植小麦_地块%d" % plot_index, -cost, 1)
		if not err.is_empty(): return err
	else:
		data.seeds[crop] -= 1
		life.spend(3, 8)
	data.selected_seed = crop
	plot.merge({"crop": crop, "planted_day": state.day, "progress": 0.0, "days_needed": float(info.days), "mature": false,
		"fertilized": false, "quality": "普通", "days_mature": 0, "watered":0}, true)
	return ""

func fertilize(plot_index: int) -> String:
	if state.phase != "operate": return "今天已经结束。"
	if plot_index < 0 or plot_index >= state.farm.unlocked:
		return "该地块未解锁。"
	var plot: Dictionary = state.farm.plots[plot_index]
	if plot.crop == "" or plot.mature:
		return "只可在生长期施肥。"
	if plot.get("fertilized", false):
		return "该地块已施肥。"
	var cost: int = state.cfg.wheat.fertilize_cost
	if state.cash < cost:
		return "肥料费用不足。"
	if state.ap < 1:
		return "今日行动点不足。"
	state.cash -= cost
	state.ap -= 1
	plot["fertilized"] = true
	state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
		"reason": "施肥_地块%d" % plot_index, "cash_delta": -cost, "cash_after": state.cash,
		"detail": {"plot": plot_index}})
	return ""

# ---------- 收获 ----------
func harvest(plot_index: int) -> String:
	if plot_index < 0 or plot_index >= state.farm.unlocked:
		return "该地块未解锁。"
	var plot: Dictionary = state.farm.plots[plot_index]
	if plot.crop == "":
		return "该地块没有作物。"
	if not plot.mature:
		return "作物尚未成熟。"
	if plot.crop != "wheat": return _harvest_crop(plot)
	if state.phase != "operate": return "今天已经结束。"
	if state.ap < 1:
		return "今日行动点不足。"
	if state.inventory.size() >= state.cfg.inventory_capacity: return "仓库已满。"
	state.ap -= 1
	var base_yield: int = state.cfg.wheat.yield
	var quality_mult := 1.0
	var fermented: bool = plot.get("fertilized", false) or plot.get("quality") == "优良"
	if fermented:
		quality_mult = 1.2
	var qty := floori(base_yield * quality_mult)
	var item := {"id": "wheat_%d_%d" % [plot_index, state.day], "kind": "wheat",
		"name": "小麦", "quantity": qty, "quality": plot.get("quality", "普通"),
		"harvested_day": state.day, "days_stored": 0}
	state.inventory.append(item)
	state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
		"reason": "收获小麦_地块%d" % plot_index, "cash_delta": 0, "cash_after": state.cash,
		"detail": {"plot": plot_index, "quantity": qty, "quality": item.quality}})
	plot["crop"] = ""
	plot["mature"] = false
	plot["quality"] = "普通"
	data.harvested += 1
	life.record("plants", {"species": "wheat"})
	return ""

func harvest_row(row: int) -> int:
	if row < 0 or row > 2: return 0
	var count = 0
	for index in range(row*4,mini(row*4+4,int(data.unlocked))):
		if data.plots[index].mature and harvest(index).is_empty(): count += 1
	return count

func water_row(row: int) -> int:
	if row < 0 or row > 2 or not life.guard(3).is_empty(): return 0
	var count = 0
	for index in range(row*4,mini(row*4+4,int(data.unlocked))):
		var plot: Dictionary = data.plots[index]
		if plot.crop.is_empty() or plot.mature or int(plot.get("watered",0)) == int(state.day): continue
		plot["watered"] = int(state.day)
		count += 1
	if count > 0: life.spend(3,5)
	return count

func cold_chain() -> String:
	if not life.is_unlocked("night_market") or not life.data.revival_bundles.get("farm",{}).get("complete",false): return "良田牧歌包竣工后开放冷链车。"
	var err = life.guard()
	if not err.is_empty(): return err
	var night: Dictionary = life.data.night_market
	if night.settled == state.day or night.slots.size() >= 4: return "春来今晚没有空槽。"
	var moved = 0
	for id in ["aurora_lotus","snowberry","frost_bloom","milk","egg","carrot","tomato","taro"]:
		if night.slots.size() >= 4: break
		if int(data.outputs.get(id,0)) <= 0: continue
		var info = crop_info(id)
		if info.is_empty(): info = LifeCatalog.find("farm_goods",id)
		if info.is_empty(): continue
		var item = {"uid":life.uid("cold_chain"),"kind":"ingredient","species":id,"name":info.name,"value":info.get("price",2500),
			"rarity":3 if int(data.special_crops.get(id,0)) > 0 else 1,"origin":"ranch"}
		data.outputs[id] -= 1
		if data.special_crops.has(id): data.special_crops[id] = maxi(0,int(data.special_crops[id])-1)
		night.slots.append(item)
		moved += 1
	return "" if moved > 0 else "谷仓暂无适合今晚的鲜货。"

func _harvest_crop(plot: Dictionary) -> String:
	var err = life.guard(2)
	if not err.is_empty(): return err
	var info = crop_info(plot.crop)
	var units = int(info.yield) + (1 if plot.quality != "普通" else 0)
	data.outputs[info.id] = data.outputs.get(info.id, 0) + units
	if plot.quality in ["优质","完美","星辉"]: data.special_crops[info.id]=data.special_crops.get(info.id,0)+units
	store_seeds(info.id, 1)
	life.record("plants", {"species": info.id, "name": info.name})
	data.harvested += 1
	life.spend(2, 6)
	plot.merge({"crop": "", "mature": false, "quality": "普通"}, true)
	return ""

# ---------- 日推进 ----------
func advance_growth(weather: String, event_manager: EventManager) -> void:
	## §9.4/§9.5 每日期末推进生长；天气与事件影响生长速度。
	var growth_mult := 1.0
	var quality_bonus := 0.0
	match weather:
		"晴朗":
			growth_mult = 1.0
		"降雨":
			growth_mult = 1.1
		"干旱":
			growth_mult = 0.8
			quality_bonus = -0.1
		"寒潮":
			growth_mult = 0.9
		"暴雨":
			growth_mult = 0.9
			quality_bonus = -0.15
	growth_mult += event_manager.active_effects("wheat_growth")
	quality_bonus += event_manager.active_effects("wheat_quality")
	for plot in state.farm.plots:
		if plot.crop == "":
			continue
		if plot.mature:
			plot["days_mature"] += 1  # 延迟收获品质开始下降
			continue
		var step: float = growth_mult
		if (weather == "寒潮" and plot.soil == "cold") or (weather == "干旱" and plot.soil == "sand"): step = 1.16
		if weather == "降雨" and plot.soil == "marsh": step = 1.22
		if "irrigation" in state.civic.projects: step += 0.15
		if life.data.revival_bundles.get("farm",{}).get("complete",false): step+=.2
		if int(plot.get("watered",0)) == int(state.day): step+=.24
		if plot.get("fertilized", false):
			step += 0.15
		plot["progress"] += step
		if plot.progress >= plot.days_needed:
			plot["mature"] = true
			plot["days_mature"] = 0
			_roll_quality(plot, quality_bonus)

func _roll_quality(plot: Dictionary, bonus: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = state.seed * 31 + plot.index * 17 + state.day * 101
	var p := r.randf() + bonus
	if plot.get("fertilized", false):
		p += 0.15
	plot["quality"] = "优良" if p >= 0.75 else ("优良" if p >= 0.45 else "普通")
	if p >= 0.85:
		plot["quality"] = "优质"

# ---------- 腐损（仓库） ----------
func spoil_inventory() -> void:
	if life.data.get("zero_spoilage",false): return
	## §9.5 仓库易腐品逐日损耗：小麦 10 天保质期，逾期按 20%/日腐损。
	var to_remove := []
	for i in range(state.inventory.size()):
		var item = state.inventory[i]
		if item.kind != "wheat":
			continue
		item["days_stored"] = item.get("days_stored", 0) + 1
		var shelf: int = state.cfg.wheat.shelf_life
		if item.days_stored > shelf:
			var loss := maxi(1, floori(item.quantity * 0.2))
			item["quantity"] -= loss
			state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
				"reason": "库存腐损_%s" % item.id, "cash_delta": 0, "cash_after": state.cash,
				"detail": {"loss": loss}})
			if item.quantity <= 0:
				to_remove.append(i)
	to_remove.reverse()
	for i in to_remove:
		state.inventory.remove_at(i)

func quick_interact(index: int) -> String:
	if index < 0 or index >= data.unlocked: return "这块地尚未开放。"
	var plot: Dictionary = data.plots[index]
	if plot.mature: return harvest(index)
	if plot.crop.is_empty(): return plant(index, data.selected_seed)
	return "作物正在生长，Shift+E 打开地块管理。"
