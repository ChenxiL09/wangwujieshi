class_name SynergyService
extends RefCounted
## §4.8 奇物协同：人鱼之眼 → 观察槽 → 每天可对 1 块未购买原石查看额外线索。
## 首发垂直切片只实现人鱼之眼的完整链路；框架预留槽位与效果配置。

var state: Dictionary

func _init(shared_state: Dictionary) -> void:
	state = shared_state

func own_relic(relic_id: String) -> bool:
	return relic_id in state.relics.owned

func is_researched(relic_id: String) -> bool:
	return relic_id in state.relics.researched

func equipped(relic_id: String) -> bool:
	return state.relics.equipped.get("observation", "") == relic_id

func equip(relic_id: String) -> String:
	if not _is_equippable(relic_id):
		return "该奇物尚未研究完成或不属于观察槽。"
	state.relics.equipped["observation"] = relic_id
	return ""

func _is_equippable(relic_id: String) -> bool:
	if not own_relic(relic_id) or not is_researched(relic_id):
		return false
	if relic_id != "relic_mermaid_eye":
		return false
	return true

func observation_bonus_available() -> bool:
	## 人鱼之眼装备后每天 1 次，对未购买原石额外一条线索。
	if not equipped("relic_mermaid_eye"):
		return false
	if state.get("mermaid_used_today", 0) >= state.cfg.relic.mermaid_eye.daily_uses:
		return false
	return true

func consume_observation_bonus() -> void:
	state["mermaid_used_today"] = state.get("mermaid_used_today", 0) + 1

func research(relic_id: String) -> String:
	## §12.3.1 轻研究流程：花钱 + 花 AP 完成研究（垂直切片简化为一次确认研究）。
	if not own_relic(relic_id):
		return "尚未拥有该奇物。"
	if is_researched(relic_id):
		return "该奇物已完成研究。"
	var fee: int = state.cfg.relic.mermaid_eye.research_fee
	if state.cash < fee:
		return "研究费用不足。"
	if state.ap < 1:
		return "今日行动点不足。"
	state.cash -= fee
	state.ap -= 1
	state.relics.researched.append(relic_id)
	state.ledger.append({"id": state.ledger.size() + 1, "day": state.day, "phase": state.phase,
		"reason": "研究奇物_人鱼之眼", "cash_delta": -fee, "cash_after": state.cash,
		"detail": {"relic_id": relic_id}})
	return ""

func relic_hint_card() -> Dictionary:
	var m: Dictionary = state.cfg.relic.mermaid_eye
	return {"id": "relic_mermaid_eye", "name": "人鱼之眼", "hint": m.hint, "price": m.price,
		"slot": m.slot, "researched": is_researched("relic_mermaid_eye"),
		"equipped": equipped("relic_mermaid_eye")}