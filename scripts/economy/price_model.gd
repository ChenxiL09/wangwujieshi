class_name PriceModel
extends RefCounted
## §4.4 统一价格模型：五归一化因子 + 开盘/收盘双检查点 + 涨跌限制。
## 输入：市场条目（含 prev_close / supply / demand / sentiment / shock / noise_n）、波动参数。
## 随机噪声在开盘时抽取一次并固化到 entry.noise_n；收盘重算不消耗随机流
## （保证当日 open/close 分解与随机流隔离语义）。

func daily_change(entry: Dictionary, cfg: Dictionary, rng) -> Dictionary:
	## 开盘调用：抽取噪声并计算当日涨跌幅。
	var n: float = (rng.fraction("market") * 2.0 - 1.0) * 0.4
	n = clampf(n, -1.0, 1.0)
	entry["noise_n"] = n
	return compute_change(entry, cfg)

func compute_change(entry: Dictionary, cfg: Dictionary) -> Dictionary:
	## 收盘调用：复用开盘噪声，仅按当前供需/情绪/事件重算（不消耗随机流）。
	var t: float = clampf(_trend(entry), -1.0, 1.0)
	var sd: float = clampf(_supply_demand(entry, cfg), -1.0, 1.0)
	var s: float = clampf(entry.get("sentiment", 0.0), -1.0, 1.0)
	var e: float = clampf(entry.get("shock", 0.0), -1.0, 1.0)
	var n: float = clampf(entry.get("noise_n", 0.0), -1.0, 1.0)
	var sig := 0.20 * t + 0.35 * sd + 0.15 * s + 0.20 * e + 0.10 * n
	var vol: float = cfg.get("volatility", 0.03)
	var limit: float = cfg.get("limit", 0.06)
	var shock_limit: float = cfg.get("shock_limit", 0.15)
	var direct: float = entry.get("direct_shock", 0.0)
	var change := clampf(sig * vol + direct, -limit, limit)
	return {"signal": sig, "change": change,
		"components": {"t": t, "sd": sd, "s": s, "e": e, "n": n},
		"limit_hit": absf(change) >= limit or absf(sig * vol + direct) >= shock_limit}

func _trend(entry: Dictionary) -> float:
	var hist: Array = entry.get("history", [])
	if hist.size() < 2:
		return 0.0
	var window := hist.slice(maxi(0, hist.size() - 4), hist.size())
	var first: float = window[0]
	var last: float = window[window.size() - 1]
	if first <= 0.0:
		return 0.0
	var mom := (last - first) / first
	return clampf(mom / 0.05, -1.0, 1.0)  # ±5% 动量视为极值

func _supply_demand(entry: Dictionary, cfg: Dictionary) -> float:
	var supply: float = entry.get("supply", 100.0)
	var demand: float = entry.get("demand", 100.0)
	if supply <= 0.0:
		supply = 0.01
	var ratio := (demand - supply) / supply
	return clampf(ratio * 1.5, -1.0, 1.0)

static func apply_open_close(entry: Dictionary, change: float, open_share: float = 0.5, min_price: float = 1.0) -> void:
	## 当日总涨跌幅以 close/prev_close - 1 为准；open 只是中间检查点。
	var prev: float = entry["prev_close"]
	entry["open"] = maxf(min_price, prev * (1.0 + change * open_share))
	entry["close"] = maxf(min_price, prev * (1.0 + change))