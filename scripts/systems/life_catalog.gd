class_name LifeCatalog
extends RefCounted

static var data: Dictionary = {}
static var artwork: Dictionary = {}

static func all(category: String) -> Array:
	if data.is_empty():
		data = JSON.parse_string(FileAccess.get_file_as_string("res://data/life.json"))
	return data.get(category, [])

static func find(category: String, id: String) -> Dictionary:
	for entry in all(category):
		if entry.id == id:
			return entry
	return {}

static func art(id: String) -> Dictionary:
	if artwork.is_empty():
		for category in ["animals", "fish", "treasures", "foods", "supplies", "shop_icons", "crops", "farm_goods", "residents"]:
			for entry in all(category): artwork[entry.id] = entry
	return artwork.get(id, {})

static func materials() -> Dictionary:
	all("animals")
	return data.materials

static func rarity(value: int) -> String:
	return ["", "常见", "少见", "稀有", "奇珍"][clampi(value, 1, 4)]
