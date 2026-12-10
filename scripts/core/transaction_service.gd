class_name TransactionService
extends RefCounted

var state: Dictionary
var ledger: LedgerService

func _init(shared_state: Dictionary, book: LedgerService) -> void:
	state = shared_state
	ledger = book

func commit(reason: String, cash_delta: int, ap_cost: int, updates: Dictionary = {}, detail: Dictionary = {}, internal: bool = false) -> String:
	if not internal and state.phase == "report":
		return "请先查看日报，进入下一个经营日。"
	if ap_cost < 0 or state.ap < ap_cost:
		return "今日行动点不足，风险管理仍可免费操作。"
	# Incoming sales must still work when daily fees have left a cash shortfall.
	if cash_delta < 0 and state.cash + cash_delta < 0:
		return "可用现金不足。"
	for key in updates:
		if key in ["cash", "ap", "ledger", "day", "phase"] or not state.has(key):
			return "交易包含无效状态字段。"
	var before = state.inventory.duplicate(true) if updates.has("inventory") else []
	state.cash += cash_delta
	state.ap -= ap_cost
	for key in updates:
		state[key] = updates[key]
	var entry = detail.duplicate(true)
	entry["ap_cost"] = ap_cost
	if updates.has("inventory"):
		entry["inventory_before"] = _inventory_summary(before)
		entry["inventory_after"] = _inventory_summary(state.inventory)
	ledger.record(reason, cash_delta, entry)
	return ""

func _inventory_summary(items: Array) -> Array:
	var result = []
	for item in items:
		result.append({"id": item.id, "kind": item.kind, "quantity": item.get("quantity", 1)})
	return result

