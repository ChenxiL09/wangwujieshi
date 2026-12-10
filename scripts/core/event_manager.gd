class_name EventManager
extends RefCounted
## §10 市场事件：配置化事件池、抽取、持续时间、对市场供需/情绪/作物生长的影响。

var state: Dictionary
var rng: RNGService

func _init(shared_state: Dictionary, randoms: RNGService) -> void:
	state = shared_state
	rng = randoms

func roll_day_events(day: int) -> void:
	## 每天开盘前从事件池抽取（垂直切片首发 1-2 个事件按种子抽取）。
	for active in state.events:
		active["days_left"] -= 1
		if active["days_left"] <= 0:
			active["expired"] = true
	state.events = state.events.filter(func(e): return not e.get("expired", false))
	var pool: Array = state.cfg.events
	var rolled := []
	for ev in pool:
		var chance := 0.30
		if ev.severity == "major":
			chance = 0.18
		if rng.fraction("market") < chance:
			var copy: Dictionary = ev.duplicate(true)
			copy["days_left"] = ev.duration_days
			copy["start_day"] = day
			rolled.append(copy)
	state.events += rolled

func active_effects(tag: String) -> float:
	## 聚合某标签下所有活跃事件的效果，例如 "grain" 类事件的供给修正。
	var total := 0.0
	for ev in state.events:
		var eff: Dictionary = ev.get("effects", {})
		total += eff.get(tag, 0.0)
	return total

func apply_to_market(market: Dictionary) -> void:
	## 事件影响进入谷物供需与情绪。
	var demand_s := active_effects("grain_demand")
	var supply_s := active_effects("grain_supply")
	var grain: Dictionary = market.grain_index
	grain["demand"] = float(state.cfg.grain.base_demand) * (1.0 + demand_s)
	grain["supply"] = float(state.cfg.grain.base_supply) * (1.0 + supply_s)
	grain["sentiment"] = clampf(demand_s - supply_s, -1.0, 1.0)

func summary() -> Array:
	var out := []
	for ev in state.events:
		out.append({"title": ev.title, "days_left": ev.days_left, "severity": ev.severity, "tags": ev.tags})
	return out