class_name FuturesSystem
extends RefCounted
## §8 期货：粮食指数做多/做空、保证金、开/收盘双时点盯市、预警/强平、穿仓风险准备金、到期结算。
## 实现要点：
##  - 保证金账户与经营现金分账（margin_cash 独立）
##  - 开仓/加仓 1 AP；平仓/减仓/补保证金 0 AP
##  - 收盘时 Equity <= Maintenance 强制平仓；穿仓差额由风险准备金承担
##  - 到期只在收盘盯市后按收盘价结算一次，状态转 settled

var state: Dictionary
const MARKETS = {"grain":"粮食指数","wild":"荒野奇货","sea_relic":"海运古玩","sea_fish":"深海珍鱼"}

func _init(shared_state: Dictionary) -> void:
	state = shared_state
	if not state.futures.has("serial"):
		state.futures["serial"] = state.futures.positions.reduce(func(max_id, pos): return maxi(max_id,int(str(pos.id).substr(1))),0)
	state.market.merge({"expedition_indices":{},"expedition_pressure":{}})
	for id in MARKETS:
		if id != "grain":
			var anchor = 11200.0 if id == "wild" else (13000.0 if id == "sea_relic" else 9800.0)
			state.market.expedition_indices.merge({id:{"open":anchor,"close":anchor,"prev_close":anchor,"history":[anchor],"daily_change":0.0}})

# ---------- 工具 ----------
func cfg() -> Dictionary:
	return state.cfg.futures

func market_index(id: String = "grain") -> Dictionary:
	return state.market.expedition_indices.get(id, state.market.grain_index)

func index_price(id: String = "grain") -> float:
	return market_index(id).close

static func move_tomorrow(shared: Dictionary, id: String, amount: float) -> void:
	var pressure: Dictionary = shared.market.get_or_add("expedition_pressure", {})
	pressure[id] = clampf(float(pressure.get(id,0)) + amount, -.18, .18)

static func lock_bulletin(shared: Dictionary, id: String) -> Dictionary:
	var market: Dictionary = shared.market
	var existing: Dictionary = market.get("locked_bulletin",{})
	if int(existing.get("day",0)) == int(shared.day)+1: return existing
	var bulletin = {"id":id,"day":int(shared.day)+1,"change":float(market.expedition_pressure.get(id,0))}
	market["locked_bulletin"] = bulletin
	market.expedition_pressure.erase(id)
	return bulletin

func open_expedition_markets() -> void:
	var pending: Dictionary = state.market.expedition_pressure
	var forecast: Dictionary = state.market.get("locked_bulletin",{})
	for id in state.market.expedition_indices:
		var index = market_index(id)
		var locked = forecast.get("id","") == id and int(forecast.get("day",0)) == int(state.day)
		var change = float(forecast.change) if locked else float(pending.get(id,0))
		if not locked: pending.erase(id)
		index.prev_close = index.close
		index.open = maxf(1,index.prev_close*(1+change))
		index.close = index.open
		index.daily_change = change
		index.history.append(index.close)
		if index.history.size() > 30: index.history.pop_front()
	if int(forecast.get("day",0)) <= int(state.day): state.market.erase("locked_bulletin")

func market_cfg() -> Dictionary:
	return {"volatility": state.cfg.grain.volatility, "limit": state.cfg.grain.limit,
		"shock_limit": state.cfg.grain.shock_limit, "open_share": state.cfg.grain.open_share}

# ---------- 开仓 ----------
func open_position(side: String, lots: int, duration_days: int, market: String = "grain") -> String:
	## side: "long"/"short"
	if state.cfg.grain.get("trading_open", true) == false:
		return "交易所尚未开放。"
	if market not in MARKETS or side not in ["long","short"]: return "合约无效。"
	if lots <= 0:
		return "手数必须为正整数。"
	if not [3, 7, 14].has(duration_days):
		duration_days = cfg().default_duration
	if state.ap < 1:
		return "今日行动点不足（开仓消耗 1 AP）。"
	var price := index_price(market)
	var multiplier: int = cfg().multiplier
	var notional := roundi(price * multiplier * lots)
	if notional <= 0:
		return "名义金额无效。"
	if state.futures.positions.size() >= 8:
		return "持仓数量已达上限。"
	var max_notional: int = cfg().max_notional
	if notional > max_notional:
		return "该手数超过当前商行名义金额上限（%d 元）。" % (max_notional / 100)
	var margin := roundi(notional * cfg().margin_rate)
	var fee := roundi(notional * cfg().fee_rate)
	if state.cash < margin + fee:
		return "现金不足：初始保证金 %d 元 + 开仓手续费 %d 元。" % [margin / 100, fee / 100]
	state.cash -= margin + fee
	state.ap -= 1
	state.futures.margin_cash += margin
	state.futures.serial += 1
	var pos := {
		"id": "F%d" % state.futures.serial,
		"side": side, "lots": lots, "entry": price, "multiplier": multiplier, "market":market,
		"notional": notional, "margin": margin, "equity": margin,
		"open_day": state.day, "duration": duration_days,
		"expiry_day": state.day + duration_days,
		"fees_paid": fee, "status": "open", "cum_pnl": 0, "last_price": price,
	}
	state.futures.positions.append(pos)
	state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
		"reason": "期货开仓_%s_%d手" % [side, lots], "cash_delta": -(margin + fee), "cash_after": state.cash,
		"detail": {"pos_id": pos.id, "entry": price, "margin": margin, "fee": fee}})
	return ""

# ---------- 加仓/减仓 ----------
func add_margin(pos_id: String, amount: int) -> String:
	## 补保证金 0 AP；从经营现金转入保证金账户。
	for pos in state.futures.positions:
		if pos.id == pos_id and pos.status == "open":
			if amount <= 0:
				return "补仓金额必须为正。"
			if state.cash < amount:
				return "现金不足。"
			state.cash -= amount
			pos.margin += amount
			pos.equity += amount
			state.futures.margin_cash += amount
			state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
				"reason": "补保证金_%s" % pos_id, "cash_delta": -amount, "cash_after": state.cash,
				"detail": {"pos_id": pos_id, "amount": amount}})
			return ""
	return "找不到该持仓。"

func close_position(pos_id: String, ratio: float = 1.0) -> String:
	## 平仓 0 AP。按当前收盘价结算未实现盈亏，返还剩余保证金权益（不低于 0）。
	for i in range(state.futures.positions.size()):
		var pos = state.futures.positions[i]
		if pos.id != pos_id or pos.status != "open":
			continue
		var price := index_price(pos.get("market","grain"))
		# Equity already contains earlier marks; only add the unmarked difference.
		var pnl := _pnl(pos, price) - float(pos.cum_pnl)
		var pnl_ratio := pnl * ratio
		if pos.lots <= 1:
			ratio = 1.0
		if ratio >= 1.0:
			var fee := roundi(pos.notional * cfg().fee_rate)
			var retire := maxi(0, roundi(pos.equity + pnl_ratio - fee))
			state.cash += retire
			state.futures.margin_cash -= pos.margin
			pos.status = "closed"
			state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
				"reason": "期货平仓_%s" % pos_id, "cash_delta": retire, "cash_after": state.cash,
				"detail": {"pos_id": pos_id, "pnl": pnl_ratio, "fee": fee, "ratio": ratio}})
			state.futures.positions.remove_at(i)
			return ""
		return "垂直切片仅支持整手平仓。"
	return "找不到该持仓。"

func _pnl(pos: Dictionary, price: float) -> float:
	if pos.side == "long":
		return float(pos.lots) * pos.multiplier * (price - pos.entry)
	return float(pos.lots) * pos.multiplier * (pos.entry - price)

# ---------- 盯市 ----------
func mark_to_market(is_open: bool) -> void:
	## 开盘盯市 + 收盘盯市。收盘后检查维持保证金并强平。
	for pos in state.futures.positions:
		if pos.status != "open":
			continue
		var price := index_price(pos.get("market","grain"))
		var pnl_today: float = _pnl(pos, price) - float(pos.cum_pnl)
		pos.equity += pnl_today
		pos.cum_pnl = _pnl(pos, price)
		pos.last_price = price
	if not is_open:
		_liquidate_check()

func _liquidate_check() -> void:
	## 收盘强平：Equity <= Maintenance → 按收盘价平仓。
	var i := 0
	while i < state.futures.positions.size():
		var pos = state.futures.positions[i]
		if pos.status != "open":
			i += 1
			continue
		var maintenance := roundi(pos.notional * cfg().maintenance_rate)
		var equity := roundi(pos.equity)
		if equity <= maintenance:
			var price := index_price(pos.get("market","grain"))
			# 强平：按收盘价可成交（考虑滑点）平仓；权益最低为 0，穿仓差额由风险准备金承担
			var slippage: float = cfg().slippage
			var exec_price: float
			if pos.side == "long":
				exec_price = maxf(1.0, price * (1.0 - slippage))
			else:
				exec_price = maxf(1.0, price * (1.0 + slippage))
			var pnl_final := _pnl(pos, exec_price)
			var retire := maxi(0, roundi(pos.equity + (pnl_final - pos.cum_pnl)))
			var liq_fee := roundi(pos.notional * cfg().liquidation_fee)
			var shortfall := maxi(0, -roundi(pos.equity + (pnl_final - pos.cum_pnl)))
			state.cash += retire
			state.futures.margin_cash -= pos.margin
			if shortfall > 0:
				state.futures.risk_fund = maxi(0, state.futures.risk_fund - shortfall)
				state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
					"reason": "期货强平_%s（穿仓）" % pos.id, "cash_delta": retire, "cash_after": state.cash,
					"detail": {"pos_id": pos.id, "shortfall": shortfall, "risk_fund": state.futures.risk_fund,
						"liq_fee": liq_fee}})
			else:
				state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
					"reason": "期货强平_%s" % pos.id, "cash_delta": retire, "cash_after": state.cash,
					"detail": {"pos_id": pos.id, "retire": retire, "liq_fee": liq_fee}})
			# 强平剩余保证金权益全部退回（不含穿仓）
			pos.status = "liquidated"
			state.futures.positions.remove_at(i)
		else:
			i += 1

# ---------- 到期结算 ----------
func settle_expired() -> void:
	## 收盘盯市完成后，仅对 open 且当天到期的合约按收盘价结算一次。
	var i := 0
	while i < state.futures.positions.size():
		var pos = state.futures.positions[i]
		if pos.status != "open":
			i += 1
			continue
		if pos.expiry_day == state.day:
			var price := index_price(pos.get("market","grain"))
			var pnl_final := _pnl(pos, price)
			var settle := maxi(0, roundi(pos.equity + (pnl_final - pos.cum_pnl)))
			# 到期结算：权益低于 0 由风险准备金吸收，玩家不产生额外债务
			var shortfall := maxi(0, -roundi(pos.equity + (pnl_final - pos.cum_pnl)))
			state.cash += settle
			state.futures.margin_cash -= pos.margin
			if shortfall > 0:
				state.futures.risk_fund = maxi(0, state.futures.risk_fund - shortfall)
			state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
				"reason": "期货到期结算_%s" % pos.id, "cash_delta": settle, "cash_after": state.cash,
				"detail": {"pos_id": pos.id, "pnl": pnl_final, "settle": settle,
					"shortfall": shortfall, "risk_fund": state.futures.risk_fund}})
			pos.status = "settled"
			state.futures.positions.remove_at(i)
		else:
			i += 1

# ---------- 风险状态 ----------
func risk_status(pos: Dictionary) -> Dictionary:
	var maintenance := roundi(pos.notional * cfg().maintenance_rate)
	var equity := roundi(pos.equity)
	var warning := roundi(maintenance * cfg().warning_ratio)
	if equity <= maintenance:
		return {"level": "强平", "maintenance": maintenance, "equity": equity, "warning": warning}
	if equity <= warning:
		return {"level": "预警", "maintenance": maintenance, "equity": equity, "warning": warning}
	return {"level": "正常", "maintenance": maintenance, "equity": equity, "warning": warning}

func margin_shortfall() -> int:
	## 开盘预警：返回需要补充的保证金金额（>0 表示进入预警/强平区）。
	var total := 0
	for pos in state.futures.positions:
		var rs := risk_status(pos)
		if rs.level != "正常":
			total += maxi(0, rs.warning - rs.equity)
	return total
