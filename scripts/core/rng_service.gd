class_name RNGService
extends RefCounted

const NAMES = ["market", "loot", "appraisal", "blindbox", "npc", "world", "casino", "civic", "forage", "combat", "boss", "sea_combat"]
var streams: Dictionary = {}

func _init(master_seed: int = 1) -> void:
	for i in range(NAMES.size()):
		var rng = RandomNumberGenerator.new()
		rng.seed = master_seed * 104729 + (i + 1) * 7919
		streams[NAMES[i]] = rng

func integer(stream: String, minimum: int, maximum: int) -> int:
	return streams[stream].randi_range(minimum, maximum)

func fraction(stream: String) -> float:
	return streams[stream].randf()

func snapshot() -> Dictionary:
	var result = {}
	for key in NAMES:
		# JSON numbers cannot preserve the RNG's 64-bit state exactly.
		result[key] = {"seed": str(streams[key].seed), "state": str(streams[key].state)}
	return result

func restore(saved: Dictionary, fallback_seed: int = 1) -> void:
	for key in NAMES:
		if not saved.has(key):
			streams[key].seed = fallback_seed * 104729 + (NAMES.find(key) + 1) * 7919
			continue
		streams[key].seed = int(saved[key].seed)
		streams[key].state = int(saved[key].state)

