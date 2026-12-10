class_name TimeManager
extends RefCounted
## §16.5 每日结算顺序（唯一实现顺序）+ 幂等保护。
## 步骤：
##  1. 开盘事件与开盘报价  2. 期货开盘盯市  3. 玩家经营阶段（UI）
##  4. NPC 与外部市场  5. 农业生长与库存  6. 收盘价格更新
##  7. 期货收盘盯市与强平  8. 到期合约处理  9. 费用与利息
##  10. 债务/流动性检查  11. 账本/日报/存档
## 幂等：state.settled_day == state.day 时重复触发直接返回。

var state: Dictionary
var rng: RNGService
var price_model: PriceModel
var events: EventManager
var jade: JadeSystem
var farm: FarmSystem
var futures: FuturesSystem
var npc: NPCSystem

func _init(shared_state: Dictionary, randoms: RNGService, pm: PriceModel, em: EventManager,
		js: JadeSystem, fs: FarmSystem, fu: FuturesSystem, npc_sys: NPCSystem) -> void:
	state = shared_state
	rng = randoms
	price_model = pm
	events = em
	jade = js
	farm = fs
	futures = fu
	npc = npc_sys

func day_open() -> void:
	## 开盘：排期事件 → 供需 → 生成开盘/收盘路径 → 开盘盯市。
	if state.phase == "operate":
		return
	events.roll_day_events(state.day)
	events.apply_to_market(state.market)
	state.market.grain_index["direct_shock"] = events.active_effects("grain_shock")
	# 价格路径：先按供需/情绪/事件生成当日涨跌幅（开盘价与收盘价共用同一 daily_change）
	var grain_cfg := {"volatility": state.cfg.grain.volatility, "limit": state.cfg.grain.limit,
		"shock_limit": state.cfg.grain.shock_limit}
	var res := price_model.daily_change(state.market.grain_index, grain_cfg, rng)
	state.market.grain_index["daily_change"] = res.change
	state.market.grain_index["signal"] = res.signal
	state.market.grain_index["components"] = res.components
	PriceModel.apply_open_close(state.market.grain_index, res.change, state.cfg.grain.open_share)
	futures.open_expedition_markets()
	futures.mark_to_market(true)  # 开盘盯市：触发预警
	state.phase = "operate"

func end_day() -> void:
	## 收市结算。幂等：同日已结算则返回。
	if state.settled_day == state.day:
		return
	_npc_and_market()
	farm.advance_growth(state.today_weather, events)
	farm.spoil_inventory()
	# 收盘价格：复用开盘固化的噪声重算（不抽取随机流，保持开盘/收盘同源）
	var grain: Dictionary = state.market.grain_index
	var gcfg := {"volatility": state.cfg.grain.volatility, "limit": state.cfg.grain.limit,
		"shock_limit": state.cfg.grain.shock_limit}
	var res := price_model.compute_change(grain, gcfg)
	grain["daily_change"] = res.change
	# 只更新收盘价：开盘价已在 day_open 确定，不得事后改写
	grain["close"] = maxf(1.0, grain["prev_close"] * (1.0 + res.change))
	grain["history"].append(grain.close)
	if grain.history.size() > 30:
		grain.history = grain.history.slice(-30)
	# prev_close 滚动为当日收盘价，作为次日开盘基准（价格连续）
	grain["prev_close"] = grain["close"]
	# 小麦现货价 = 指数折算 * 供需修正
	var wheat: Dictionary = state.market.wheat_price
	var supply_ratio: float = grain.supply / float(state.cfg.grain.base_supply)
	var demand_ratio: float = grain.demand / float(state.cfg.grain.base_demand)
	var w_price: float = float(state.cfg.wheat.unit_price) * (grain.close / float(state.cfg.grain.base_index)) * (demand_ratio / maxf(supply_ratio, 0.05))
	wheat["prev_close"] = wheat.close
	wheat["close"] = maxf(1.0, w_price)
	futures.mark_to_market(false)  # 收盘盯市 + 强平
	futures.settle_expired()       # 到期结算（幂等：状态转 settled 才移除）
	_fees_and_interest()
	_debt_check()
	state.settled_day = state.day
	state.phase = "report"

func _npc_and_market() -> void:
	npc.step()

func _fees_and_interest() -> void:
	## 债务利息（日利率 0.15%）+ 每日设施维护。
	var interest := 0 if state.has("debt_plan") else roundi(state.debt * state.cfg.interest_rate)
	state.debt += interest
	state.cash -= state.cfg.daily_maintenance
	# 利息并入债务本金（不扣现金），账目以 cash_delta=0 记流水、债务变化写入 detail
	state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
		"reason": "债务利息", "cash_delta": 0, "cash_after": state.cash,
		"detail": {"interest": interest, "debt": state.debt}})
	state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
		"reason": "设施维护", "cash_delta": -state.cfg.daily_maintenance, "cash_after": state.cash,
		"detail": {"maintenance": state.cfg.daily_maintenance}})

func _debt_check() -> void:
	## 流动性危机检查：现金为负则提示重组（垂直切片仅记录，不终止）。
	if state.has("debt_plan"):
		for bill in state.cfg.debt_installments:
			if state.day<int(bill.day) or bill.day in state.debt_plan.checked: continue
			state.debt_plan.checked.append(bill.day)
			if state.debt_plan.paid<int(bill.cumulative):
				state.reputation-=10
				state.debt_plan.overdue=true
				state.debt_plan.notice="商会债务展期协议：声望 -10，展台收益 15% 抵息。建议讨伐领主、切割毛料并开启晚市，补齐还款。"
				state.ledger.append({"id":state.ledger.size()+1,"day":state.day,"phase":state.phase,"reason":"商会债务展期协议","cash_delta":0,"cash_after":state.cash,"detail":{"due":bill.day,"paid":state.debt_plan.paid,"required":bill.cumulative}})
	if state.cash < 0:
		state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
			"reason": "资金周转危机提醒", "cash_delta": 0, "cash_after": state.cash,
			"detail": {"notice": "现金不足，请尽快变现资产或偿还部分债务。"}})

func next_day() -> void:
	## 进入下一天：重置 AP、天气、原石摊与古董摊补货。
	state.day += 1
	state.ap = state.max_ap
	state.phase = "open"
	state["mermaid_used_today"] = 0
	state.today_weather = GameState._roll_weather(state.seed, state.day)
	jade.refresh_stall()
	# 日结幂等标记随新一天重置
	state["settled_day"] = 0

func is_game_over() -> bool:
	return not state.has("life") and state.day > state.max_days
