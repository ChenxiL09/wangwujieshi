extends Node

func _ready() -> void:
	print("START")
	var s: Script = load("res://scripts/economy/price_model.gd")
	if s == null:
		print("LOAD FAILED")
	else:
		var inst: Object = s.new()
		print("NEW OK: ", inst)
	get_tree().quit(0)