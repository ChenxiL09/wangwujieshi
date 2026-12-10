class_name MarketRegistry
extends RefCounted
## §4.5 统一市场注册：参考价、买卖价差、市场容量与日需求。
## 所有玩法模块通过本注册表查询市场信息，价差/容量不散落在系统中。
## 价差目标（GDD §4.5）：农产品 5%-10%；普通原石 10%-18%；古董 15%-25%；盲盒 10%-20%。

var state: Dictionary
var rng: RNGService

const SPREADS := {
	"agri": {"buy": 0.06, "sell": 0.05, "liquidity": 0.90},
	"jade_rough": {"buy": 0.12, "sell": 0.15, "liquidity": 0.72},
	"antique": {"buy": 0.18, "sell": 0.20, "liquidity": 0.50},
	"blindbox": {"buy": 0.12, "sell": 0.15, "liquidity": 0.75},
	"futures": {"buy": 0.0, "sell": 0.0, "liquidity": 1.0},
}

func _init(shared_state: Dictionary, randoms: RNGService) -> void:
	state = shared_state
	rng = randoms

func grain_index() -> Dictionary:
	return state.market.grain_index

func wheat() -> Dictionary:
	return state.market.wheat_price

func buy_price(category: String, ref: int) -> int:
	var s: Dictionary = SPREADS.get(category, SPREADS["agri"])
	return maxi(1, roundi(ref * (1.0 + s.buy)))

func sell_price(category: String, ref: int) -> int:
	var s: Dictionary = SPREADS.get(category, SPREADS["agri"])
	return maxi(1, roundi(ref * (1.0 - s.sell)))

func liquidity_factor(category: String) -> float:
	return SPREADS.get(category, SPREADS["agri"]).liquidity

func daily_demand(category: String) -> int:
	## §4.9 外部市场每日需求池（终端顾客抽象）。
	match category:
		"wheat": return state.cfg.market.get("wheat_daily_demand", 6)
		"jade": return state.cfg.market.get("jade_daily_demand", 4)
		"antique": return state.cfg.market.get("antique_daily_demand", 2)
		_: return 0