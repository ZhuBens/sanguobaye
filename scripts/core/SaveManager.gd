extends Node

## 多槽位 JSON 存档系统 (含版本号、SHA-256 校验、备份保护与 v1->v2 迁移)

const SAVE_DIR := "user://saves"
const SCHEMA_VERSION := 2
const MAX_SLOTS := 3
const MANUAL_CAMPAIGN_SLOTS := 5

func _ensure_save_dir() -> Error:
	return DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))

func get_slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, clampi(slot, 0, MAX_SLOTS - 1)]

func _compute_checksum(payload_json: String) -> String:
	return payload_json.sha256_text()

func save_slot(slot: int, state_data: Dictionary = {}) -> Dictionary:
	var dir_err := _ensure_save_dir()
	if dir_err != OK:
		return {"ok": false, "error": "Failed to create save directory: %d" % dir_err}

	var payload := state_data.duplicate(true)
	if GameManager != null and GameManager.bridge != null:
		payload["year"] = GameManager.bridge.get_year()
		payload["month"] = GameManager.bridge.get_month()
		payload["selected_city"] = GameManager.selected_city
		payload["selected_actor"] = GameManager.selected_actor
	payload["saved_at"] = Time.get_datetime_string_from_system(true)

	var body_str := JSON.stringify(payload)
	var envelope := {
		"schema_version": SCHEMA_VERSION,
		"checksum": _compute_checksum(body_str),
		"payload": payload
	}

	var target_path := get_slot_path(slot)
	var tmp_path := target_path + ".tmp"
	var bak_path := target_path + ".bak"

	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Cannot open temp save file"}
	f.store_string(JSON.stringify(envelope, "\t"))
	f.close()

	var abs_dir := DirAccess.open(ProjectSettings.globalize_path(SAVE_DIR))
	if abs_dir == null:
		return {"ok": false, "error": "Cannot access save directory"}

	var fname := target_path.get_file()
	if abs_dir.file_exists(fname):
		abs_dir.copy(fname, bak_path.get_file())
	var rename_err := abs_dir.rename(tmp_path.get_file(), fname)
	if rename_err != OK:
		return {"ok": false, "error": "Atomic rename failed: %d" % rename_err}

	return {"ok": true, "path": target_path, "checksum": envelope["checksum"]}

func load_slot(slot: int) -> Dictionary:
	var path := get_slot_path(slot)
	if not FileAccess.file_exists(path):
		var bak := path + ".bak"
		if FileAccess.file_exists(bak):
			path = bak
		else:
			return {"ok": false, "error": "Save slot %d does not exist" % slot}

	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Corrupted JSON in slot %d" % slot}

	var env := parsed as Dictionary
	var migrated := migrate_envelope(env)
	var payload_val: Variant = migrated.get("payload", null)
	if typeof(payload_val) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Missing payload in slot %d" % slot}

	var expected_hash := String(migrated.get("checksum", ""))
	var actual_hash := _compute_checksum(JSON.stringify(payload_val))
	if expected_hash != "" and expected_hash != actual_hash:
		return {"ok": false, "error": "Checksum mismatch in slot %d" % slot}

	return {"ok": true, "schema_version": migrated["schema_version"], "payload": payload_val}

func migrate_envelope(env: Dictionary) -> Dictionary:
	var ver := int(env.get("schema_version", 1))
	if ver < 2:
		# Migrate flat v1 save dict into v2 envelope with checksum
		var payload := env.duplicate(true)
		payload.erase("schema_version")
		if not payload.has("morale_default"):
			payload["morale_default"] = 80
		return {
			"schema_version": SCHEMA_VERSION,
			"checksum": _compute_checksum(JSON.stringify(payload)),
			"payload": payload
		}
	return env

# Campaign checkpoints use their own single slot. The existing metadata slots
# are kept available to older screens and tools.
var campaign_path := "user://campaign/current.json"

func _campaign_temp(extension: String) -> String:
	return campaign_path + ".%s.%d" % [extension, OS.get_process_id()]

func record_campaign(bridge: Node, metadata: Dictionary) -> bool:
	var folder := ProjectSettings.globalize_path(campaign_path.get_base_dir())
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	var native_path := ProjectSettings.globalize_path(_campaign_temp("bin"))
	if not bridge.save_campaign(native_path):
		DirAccess.remove_absolute(native_path)
		return false
	var bytes := FileAccess.get_file_as_bytes(native_path)
	DirAccess.remove_absolute(native_path)
	if bytes.is_empty():
		return false

	var payload := metadata.duplicate()
	payload["native"] = Marshalls.raw_to_base64(bytes)
	var serialized := JSON.stringify(payload)
	var envelope := {"version": 1, "checksum": _compute_checksum(serialized), "payload": serialized}
	var temporary := ProjectSettings.globalize_path(_campaign_temp("json"))
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(envelope))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		DirAccess.remove_absolute(temporary)
		return false

	var target := ProjectSettings.globalize_path(campaign_path)
	if not _read_campaign(campaign_path).is_empty():
		var backup_temp := ProjectSettings.globalize_path(_campaign_temp("backup"))
		if DirAccess.copy_absolute(target, backup_temp) != OK or DirAccess.rename_absolute(backup_temp, target + ".bak") != OK:
			DirAccess.remove_absolute(backup_temp)
			DirAccess.remove_absolute(temporary)
			return false
	var result := DirAccess.rename_absolute(temporary, target)
	if result != OK:
		DirAccess.remove_absolute(temporary)
	return result == OK

func _read_campaign(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed := JSON.new()
	if parsed.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var value: Variant = parsed.data
	if not value is Dictionary or value.get("version", 0) != 1:
		return {}
	var serialized: Variant = value.get("payload", "")
	if not serialized is String or value.get("checksum", "") != _compute_checksum(serialized):
		return {}
	var payload: Variant = JSON.parse_string(serialized)
	if not payload is Dictionary or not payload.get("native", null) is String:
		return {}
	return payload

func campaign_exists() -> bool:
	return FileAccess.file_exists(campaign_path) or FileAccess.file_exists(campaign_path + ".bak")

func campaign_preview() -> Dictionary:
	var info := _read_campaign(campaign_path)
	if info.is_empty():
		info = _read_campaign(campaign_path + ".bak")
	info.erase("native")
	return info

func restore_campaign(bridge: Node) -> Dictionary:
	for path in [campaign_path, campaign_path + ".bak"]:
		var payload := _read_campaign(path)
		if payload.is_empty():
			continue
		var bytes := Marshalls.base64_to_raw(payload.get("native", ""))
		if bytes.is_empty():
			continue
		var native_path := ProjectSettings.globalize_path(_campaign_temp("bin"))
		var out := FileAccess.open(native_path, FileAccess.WRITE)
		if out == null:
			continue
		out.store_buffer(bytes)
		out.flush()
		var error := out.get_error()
		out.close()
		var loaded: bool = error == OK and bridge.load_campaign(native_path)
		DirAccess.remove_absolute(native_path)
		if loaded:
			payload.erase("native")
			payload["used_backup"] = path != campaign_path
			return payload
	return {}

func _slot_campaign_path(slot_idx: int) -> String:
	if slot_idx <= 0:
		return campaign_path
	return "%s/slot_%d.json" % [campaign_path.get_base_dir(), clampi(slot_idx, 1, MANUAL_CAMPAIGN_SLOTS)]

func record_campaign_slot(slot_idx: int, bridge: Node, metadata: Dictionary, custom_label: String = "") -> bool:
	var prev_path: String = campaign_path
	var target: String = _slot_campaign_path(slot_idx)
	var meta: Dictionary = metadata.duplicate(true)
	meta["saved_at"] = Time.get_datetime_string_from_system(false)
	var clean_label: String = custom_label.strip_edges()
	if clean_label.is_empty():
		if slot_idx <= 0:
			clean_label = "自动存档"
		else:
			clean_label = "手动存档 #%d" % slot_idx
	meta["slot_label"] = clean_label
	campaign_path = target
	var ok: bool = record_campaign(bridge, meta)
	campaign_path = prev_path
	return ok

func list_campaign_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for idx in range(MANUAL_CAMPAIGN_SLOTS + 1):
		var path: String = _slot_campaign_path(idx)
		var info: Dictionary = _read_campaign(path)
		if info.is_empty():
			info = _read_campaign(path + ".bak")
		info.erase("native")
		var default_label: String = "自动存档" if idx == 0 else ("空槽位 #%d" % idx)
		slots.append({
			"slot": idx,
			"is_auto": idx == 0,
			"exists": not info.is_empty(),
			"label": str(info.get("slot_label", default_label)),
			"faction": str(info.get("faction", "")),
			"year": int(info.get("year", 0)),
			"month": int(info.get("month", 0)),
			"cities": int(info.get("cities_count", 0)),
			"saved_at": str(info.get("saved_at", ""))
		})
	return slots

func restore_campaign_slot(slot_idx: int, bridge: Node) -> Dictionary:
	var prev_path: String = campaign_path
	campaign_path = _slot_campaign_path(slot_idx)
	var data: Dictionary = restore_campaign(bridge)
	campaign_path = prev_path
	return data

func delete_campaign_slot(slot_idx: int) -> bool:
	if slot_idx <= 0:
		return false
	var path: String = _slot_campaign_path(slot_idx)
	var abs_p: String = ProjectSettings.globalize_path(path)
	var ok: bool = true
	if FileAccess.file_exists(path):
		ok = DirAccess.remove_absolute(abs_p) == OK
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(abs_p + ".bak")
	return ok
