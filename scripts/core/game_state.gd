class_name GameState
extends RefCounted
## 共享状态字典的构造与初始化。所有金额为 ×100 整数分。

static func load_config() -> Dictionary:
	var f = FileAccess.open("res://data/balance.json", FileAccess.READ)
	if f == null:
		push_error("balance.json 读取失败")
		return {}
	return JSON.parse_string(f.get_as_text())

static func fresh(seed: int = 1, test_override_cfg: Dictionary = {}) -> Dictionary:
	var cfg := load_config()
	cfg.merge(test_override_cfg, true)
	var state := {
		"cfg": cfg,
		"format_version": 5,
		"debt_plan": {"principal":cfg.initial_debt, "paid":0, "checked":[], "overdue":false, "notice":""},
		"seed": seed,
		"day": 1,
		"max_days": cfg.get("days", 7),
		"phase": "open",
		"ap": cfg.get("daily_ap", 4),
		"max_ap": cfg.get("daily_ap", 4),
		"cash": cfg.get("initial_cash", 1200000),
		"debt": cfg.get("initial_debt", 800000),
		"reputation": 0,
		"shop_level": 1,
		"inventory": [],
		"ledger": [],
		"farm": _fresh_farm(cfg),
		"market": _fresh_market(cfg),
		"futures": _fresh_futures(cfg),
		"events": [],
		"relics": {"owned": [], "researched": [], "equipped": {"observation": ""}},
		"npc": _fresh_npc(cfg),
		"jade_stall": [],
		"antique_stall": [],
		"today_weather": "晴朗",
		"settled_day": 0,
	}
	state["today_weather"] = _roll_weather(seed, 1)
	return state

static func _fresh_farm(cfg: Dictionary) -> Dictionary:
	var plots := []
	var max_plots: int = cfg.wheat.get("max_plots", 12)
	for i in range(max_plots):
		plots.append({"index": i, "crop": "", "planted_day": 0, "progress": 0.0,
			"days_needed": 0, "mature": false, "fertilized": false, "quality": "普通",
			"days_mature": 0})
	return {"plots": plots, "unlocked": cfg.wheat.get("plots", 3)}

static func _fresh_market(cfg: Dictionary) -> Dictionary:
	var base: int = cfg.grain.base_index
	var grain := {"prev_close": float(base), "open": float(base), "close": float(base),
		"history": [float(base)], "supply": float(cfg.grain.base_supply),
		"demand": float(cfg.grain.base_demand), "sentiment": 0.0, "shock": 0.0}
	var wheat := {"prev_close": float(cfg.wheat.unit_price), "open": float(cfg.wheat.unit_price),
		"close": float(cfg.wheat.unit_price)}
	return {"grain_index": grain, "wheat_price": wheat, "export_budget": cfg.market.export_budget}

static func _fresh_futures(cfg: Dictionary) -> Dictionary:
	return {"positions": [], "risk_fund": cfg.futures.risk_fund, "margin_cash": 0}

static func _fresh_npc(cfg: Dictionary) -> Dictionary:
	return {
		"lao_zhou": {"cash": cfg.npc.lao_zhou.cash, "inventory": [],
			"capacity": cfg.npc.lao_zhou.capacity, "daily_budget": cfg.npc.lao_zhou.daily_budget,
			"daily_spent": 0, "stock": cfg.npc.lao_zhou.stock},
		"chen_shu": {"daily_out": cfg.npc.chen_shu.daily_out},
	}

static func _roll_weather(seed: int, day: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = seed * 7919 + day * 104729
	var rv := r.randf()
	if rv < 0.35:
		return "晴朗"
	if rv < 0.6:
		return "多云"
	if rv < 0.8:
		return "降雨"
	if rv < 0.9:
		return "干旱"
	if rv < 0.97:
		return "寒潮"
	return "暴雨"
static func complete_loaded(state: Dictionary) -> void:
	var defaults = fresh(int(state.get("seed",1)))
	# Monetary balances and existing possessions are never derived from the new-game defaults.
	for key in defaults:
		if key in ["cash","debt","debt_plan","format_version"]: continue
		if not state.has(key): state[key] = defaults[key]
