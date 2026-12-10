class_name AssetRegistry
extends RefCounted

var cfg: Dictionary
var rng: RNGService

func _init(config: Dictionary, randoms: RNGService) -> void:
	cfg = config
	rng = randoms

func stone(id: String) -> Dictionary:
	var quality = rng.integer("loot", 1, 5)
	var color = rng.integer("loot", 1, 5)
	var clarity = rng.integer("loot", 1, 5)
	var cracks = rng.integer("loot", 0, 3)
	var weight = rng.integer("loot", 8, 16)
	var grain = quality + rng.integer("loot", -2, 2)
	var light = clarity + rng.integer("loot", -1, 1)
	var clues = ["皮壳细密，砂粒较匀" if grain >= 3 else "皮壳粗粝，砂粒不均",
		"局部透光，边缘有微光" if light >= 3 else "皮壳厚重，透光较弱",
		"色带断续，走向仍需观察" if cracks >= 2 else "浅色纹路沿表面延伸"]
	var price = roundi(cfg.jade.base_price * weight / 12.0)
	var value = roundi(cfg.jade.quality_values[quality - 1] * (0.8 + color * 0.08) * (0.8 + clarity * 0.08) * (1.0 - cracks * 0.18) * weight / 12.0)
	return {"id": id, "kind": "jade", "name": "河床原石", "weight": weight,
		"price": price, "cost": 0, "cut": false, "inspected": false,
		"clues": clues, "extra": "", "inspection": "", "value": value,
		"hidden": {"quality": quality, "color": color, "clarity": clarity, "cracks": cracks}}

func sale_value(item: Dictionary, wheat_price: float = 0.0) -> int:
	if item.kind == "wheat":
		var p: float = wheat_price if wheat_price > 0.0 else cfg.wheat.unit_price
		return roundi(item.quantity * p * cfg.wheat.sale_factor)
	return roundi((item.value if item.cut else item.price) * cfg.jade.resale_factor)

func public_stone(item: Dictionary) -> Dictionary:
	var result = item.duplicate(true)
	result.erase("hidden")
	if not item.cut:
		result.erase("value")
	else:
		result["result"] = "种质 %d / 色泽 %d / 透度 %d / 裂纹 %d" % [item.hidden.quality, item.hidden.color, item.hidden.clarity, item.hidden.cracks]
	return result
