class_name LedgerService
extends RefCounted

var state: Dictionary

func _init(shared_state: Dictionary) -> void:
	state = shared_state

func record(reason: String, cash_delta: int = 0, detail: Dictionary = {}) -> void:
	state.ledger.append({"id": state.ledger.size() + 1, "day": state.day,
		"phase": state.phase, "reason": reason, "cash_delta": cash_delta,
		"cash_after": state.cash, "detail": detail.duplicate(true)})

