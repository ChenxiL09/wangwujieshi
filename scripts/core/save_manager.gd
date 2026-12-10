class_name SaveManager
extends RefCounted
## §16.6 存档：版本化 JSON、临时文件 + 原子替换、保留最近 3 份自动备份。
## 存档包含随机种子、RNG 状态、日期、资产、市场、NPC、合约、事件、农场、账本摘要。

const SAVE_VERSION := 1
const SAVE_DIR := "user://saves"
const SLOT_FILE := "slot_auto.json"
const BACKUP_COUNT := 3

var directory: String

func _init(save_directory: String = SAVE_DIR) -> void:
	directory = save_directory

func save_path(slot: String = SLOT_FILE) -> String:
	return directory.path_join(slot)

func build_payload(state: Dictionary, rng: RNGService) -> Dictionary:
	var payload := {
		"version": SAVE_VERSION,
		"saved_at_day": state.day,
		"state": state.duplicate(true),
	}
	payload["state"]["rng_snapshot"] = rng.snapshot()
	payload["state"].erase("cfg")  # 配置不随存档存，读档时重载
	return payload

func save(state: Dictionary, rng: RNGService, slot: String = SLOT_FILE) -> String:
	var payload := build_payload(state, rng)
	var p := save_path(slot)
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "无法写入存档：%s" % tmp
	f.store_string(JSON.stringify(payload, "\t", true, true))
	f.close()
	# 原子替换 + 备份
	if FileAccess.file_exists(p):
		for b in range(BACKUP_COUNT - 1, 0, -1):
			var src := "%s.bak%d" % [p, b]
			var dst := "%s.bak%d" % [p, b + 1]
			if FileAccess.file_exists(src):
				DirAccess.rename_absolute(src, dst)
		DirAccess.rename_absolute(p, "%s.bak1" % p)
	var err := DirAccess.rename_absolute(tmp, p)
	if err != OK:
		return "存档原子替换失败（err=%d）" % err
	return ""

func load(rng: RNGService, slot: String = SLOT_FILE) -> Dictionary:
	## 返回 {"ok": true, "state": ...} / {"ok": false, "error": ...}
	var p := save_path(slot)
	if not FileAccess.file_exists(p):
		return {"ok": false, "error": "存档不存在：%s" % p}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "存档无法读取"}
	var text := f.get_as_text()
	var data = JSON.parse_string(text)
	if not (data is Dictionary):
		return {"ok": false, "error": "存档 JSON 损坏"}
	if data.get("version", 0) != SAVE_VERSION:
		return {"ok": false, "error": "存档版本不兼容：%s" % str(data.get("version"))}
	var st: Dictionary = data.get("state", {})
	if not st.has("rng_snapshot"):
		return {"ok": false, "error": "存档缺少随机流快照"}
	rng.restore(st.rng_snapshot, int(st.get("seed", 1)))
	st.erase("rng_snapshot")
	st["cfg"] = GameState.load_config()
	for day_key in ["days"]:
		if not st.has(day_key):
			st[day_key] = st.cfg.get(day_key, 7)
	GameState.complete_loaded(st)
	return {"ok": true, "state": st}

func has_save(slot: String = SLOT_FILE) -> bool:
	return FileAccess.file_exists(save_path(slot))
