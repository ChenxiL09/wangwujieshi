class_name JadeSystem
extends RefCounted
## §5 赌石：观察 → 购买 → 检测（擦窗/专业）→ 切割揭晓 → 出售/收藏。
## 隐藏属性在生成时固化，检测只揭示线索，切割只揭晓真实值（不重新掷骰）。

var state: Dictionary
var rng: RNGService
var registry: AssetRegistry
var synergy: SynergyService
var tx: TransactionService

func _init(shared_state: Dictionary, randoms: RNGService, asset_reg: AssetRegistry,
		relic_service: SynergyService, tx_service: TransactionService) -> void:
	state = shared_state
	rng = randoms
	registry = asset_reg
	synergy = relic_service
	tx = tx_service

func refresh_stall() -> void:
	## 每日补货：保留未售出的石头，补足摊位数。
	var cfg: Dictionary = state.cfg.jade
	var wanted: int = cfg.shelf_size
	var keep := []
	for stone in state.jade_stall:
		if not stone.get("sold", false):
			keep.append(stone)
	for i in range(wanted - keep.size()):
		keep.append(registry.stone("jade_%s_%d" % [state.day, i]))
	state.jade_stall = keep

# ---------- 购买 ----------
func buy(index: int) -> String:
	if index < 0 or index >= state.jade_stall.size():
		return "请选择一块原石。"
	var stone: Dictionary = state.jade_stall[index]
	if stone.get("sold", false):
		return "该原石已被买走。"
	var price: int = stone.price
	if state.cash < price:
		return "现金不足。"
	var err := tx.commit("买入原石_" + stone.id, -price, 1, {"inventory": _append_inventory(stone)}, {"stone": stone.id, "price": price})
	if err != "":
		return err
	stone["sold"] = true
	stone["cost"] = price
	return ""

func _append_inventory(stone: Dictionary) -> Array:
	var item: Dictionary = stone.duplicate(true)
	item["acquired_day"] = state.day
	item["cost"] = stone.price
	var inventory: Array = state.inventory.duplicate(true)
	inventory.append(item)
	return inventory

# ---------- 检测 ----------
func inspect(index: int, mode: String, extra_clue: bool = false) -> String:
	## mode: "wipe" 擦窗(100) / "pro" 专业(350)
	if index < 0 or index >= state.inventory.size():
		return "请选择仓库中的原石。"
	var item = state.inventory[index]
	if item.kind != "jade":
		return "这不是原石。"
	if item.get("cut", false):
		return "原石已经切割。"
	var cfg: Dictionary = state.cfg.jade
	var fee: int = cfg.inspect_fee if mode == "wipe" else cfg.pro_inspect_fee
	var relation: Dictionary = state.get("civic",{}).get("relationships",{}).get("lao_zhou",{})
	var courtesy = mode == "wipe" and CivicSystem.hearts_for(state,"lao_zhou") >= 3 and int(relation.get("wipe_day",0)) != int(state.day)
	if courtesy: fee = 0
	if state.cash < fee:
		return "检测费用不足。"
	if state.ap < 1:
		return "今日行动点不足。"
	state.cash -= fee
	state.ap -= 1
	if courtesy: relation["wipe_day"] = state.day
	var hidden: Dictionary = item.hidden
	var lines := []
	if mode == "wipe":
		var pick: int = rng.integer("appraisal", 0, 1)
		var attr := "color" if pick == 0 else "clarity"
		lines.append("擦窗观察：「%s」%s" % [_attr_label(attr), _range_hint(hidden[attr])])
	else:
		lines.append("专业检测：「种质」%s" % _range_hint(hidden.quality))
		lines.append("专业检测：「透度」%s" % _range_hint(hidden.clarity))
		lines.append("裂纹风险提示：%s" % ("裂纹明显，可能影响成品" if hidden.cracks >= 2 else "未见深层裂纹"))
	if extra_clue and synergy.observation_bonus_available():
		lines.append("[人鱼之眼] 镜片折射下：「颜色」%s" % _range_hint(hidden.color))
		synergy.consume_observation_bonus()
	item["inspection"] = "\n".join(lines) if not item.get("inspection", "") else item.inspection + "\n" + "\n".join(lines)
	state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
		"reason": "原石检测_%s" % mode, "cash_delta": -fee, "cash_after": state.cash,
		"detail": {"stone": item.id, "mode": mode}})
	return ""

func _attr_label(attr: String) -> String:
	match attr:
		"quality": return "种质"
		"color": return "颜色"
		"clarity": return "透明度"
		_ : return attr

func _range_hint(v: int) -> String:
	if v <= 2:
		return "偏低/中等"
	if v == 3:
		return "中等"
	return "偏高"

# ---------- 切割 ----------
func cut(index: int) -> String:
	if index < 0 or index >= state.inventory.size():
		return "请选择仓库中的原石。"
	var item = state.inventory[index]
	if item.kind != "jade":
		return "这不是原石。"
	if item.get("cut", false):
		return "该原石已切割。"
	if state.ap < 1:
		return "今日行动点不足。"
	state.ap -= 1
	item["cut"] = true
	item["cut_day"] = int(state.day)
	var home: Dictionary = state.life.home_layout
	if home.dream=="jade" and rng.fraction("appraisal") < (.23 if "warm" in home.sets else .15):
		item.hidden.quality = mini(5,int(item.hidden.quality)+1)
		item.hidden.clarity = mini(5,int(item.hidden.clarity)+1)
	if int(item.hidden.quality)<=2 or int(item.hidden.cracks)>=3:
		var offcut = {"uid":"offcut_"+item.id,"kind":"jade_scrap","name":"切石玉料边角","species":"jade_scrap","value":2600,"rarity":1}
		var storage: Array = state.life.bag if state.life.bag.size()<60 else state.life.warehouse
		storage.append(offcut)
	item["result"] = "种质 %d / 颜色 %d / 透明度 %d / 裂纹 %d" % [item.hidden.quality, item.hidden.color, item.hidden.clarity, item.hidden.cracks]
	return ""

func sale_value(item: Dictionary) -> int:
	return roundi(registry.sale_value(item)*(1.15 if state.life.revival_bundles.get("wild",{}).get("complete",false) else 1))

# ---------- 出售 ----------
func sell(index: int, urgent: bool = false) -> String:
	if index < 0 or index >= state.inventory.size():
		return "请选择仓库中的原石。"
	var item = state.inventory[index]
	if item.kind != "jade":
		return "这不是原石。"
	if urgent and not hot_cut(item): return "急客只收刚切开的冰种以上成品。"
	var val = urgent_offer(item) if urgent else sale_value(item)
	var err := tx.commit(("急客买断_" if urgent else "出售原石_") + item.id, val, 0 if urgent else 1, {"inventory": _remove_inventory(index)}, {"stone": item.id, "value": val})
	if err != "":
		return err
	return ""

func hot_cut(item: Dictionary) -> bool:
	return item.get("cut",false) and int(item.get("hidden",{}).get("quality",0)) >= 4 and int(item.get("cut_day",0)) == int(state.day)

func urgent_offer(item: Dictionary) -> int:
	return roundi(sale_value(item)*1.22)

func _remove_inventory(index: int) -> Array:
	var inventory: Array = state.inventory.duplicate(true)
	inventory.remove_at(index)
	return inventory
