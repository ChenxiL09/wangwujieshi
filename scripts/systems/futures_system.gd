class_name FuturesSystem
extends RefCounted
## §8 期货：粮食指数做多/做空、保证金、开/收盘双时点盯市、预警/强平、穿仓风险准备金、到期结算。
## 实现要点：
##  - 保证金账户与经营现金分账（margin_cash 独立）
##  - 开仓/加仓 1 AP；平仓/减仓/补保证金 0 AP
##  - 收盘时 Equity <= Maintenance 强制平仓；穿仓差额由风险准备金承担
##  - 到期只在收盘盯市后按收盘价结算一次，状态转 settled

var state: Dictionary

func _init(shared_state: Dictionary) -> void:
	state = shared_state

# ---------- 工具 ----------
func cfg() -> Dictionary:
	return state.cfg.futures

func index_price() -> float:
	return state.market.grain_index.close

func market_cfg() -> Dictionary:
	return {"volatility": state.cfg.grain.volatility, "limit": state.cfg.grain.limit,
		"shock_limit": state.cfg.grain.shock_limit, "open_share": state.cfg.grain.open_share}

# ---------- 开仓 ----------
func open_position(side: String, lots: int, duration_days: int) -> String:
	## side: "long"/"short"
	if state.cfg.grain.get("trading_open", true) == false:
		return "交易所尚未开放。"
	if lots <= 0:
		return "手数必须为正整数。"
	if not [3, 7, 14].has(duration_days):
		duration_days = cfg().default_duration
	if state.ap < 1:
		return "今日行动点不足（开仓消耗 1 AP）。"
	var price := index_price()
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
	var pos := {
		"id": "F%d" % (state.futures.positions.size() + 1),
		"side": side, "lots": lots, "entry": price, "multiplier": multiplier,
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
		var price := index_price()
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
	var price := index_price()
	for pos in state.futures.positions:
		if pos.status != "open":
			continue
		var pnl_today: float = _pnl(pos, price) - float(pos.cum_pnl)
		pos.equity += pnl_today
		pos.cum_pnl = _pnl(pos, price)
		pos.last_price = price
	if not is_open:
		_liquidate_check(price)

func _liquidate_check(price: float) -> void:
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
			var price := index_price()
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
