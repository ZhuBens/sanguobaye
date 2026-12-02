extends Node

## 全局资源与 JSON 数据缓存管理器

var _json_cache: Dictionary = {}
var _res_cache: Dictionary = {}

func load_json_data(res_path: String, use_cache: bool = true) -> Variant:
	if use_cache and _json_cache.has(res_path):
		return _json_cache[res_path]
	if not FileAccess.file_exists(res_path):
		push_warning("ResourceManager: JSON file not found: %s" % res_path)
		return null
	var text := FileAccess.get_file_as_string(res_path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("ResourceManager: Invalid JSON in %s" % res_path)
		return null
	if use_cache:
		_json_cache[res_path] = parsed
	return parsed

func load_resource(res_path: String, use_cache: bool = true) -> Resource:
	if use_cache and _res_cache.has(res_path):
		return _res_cache[res_path]
	if not ResourceLoader.exists(res_path):
		push_warning("ResourceManager: Resource not found: %s" % res_path)
		return null
	var res := ResourceLoader.load(res_path)
	if res != null and use_cache:
		_res_cache[res_path] = res
	return res

func preload_core_data() -> bool:
	var ok := true
	for p in [
		"res://data/cities/cities.json",
		"res://data/generals/generals.json",
		"res://data/units/goods.json",
		"res://data/skills/skills.json"
	]:
		if load_json_data(p) == null:
			ok = false
	return ok

func clear_cache() -> void:
	_json_cache.clear()
	_res_cache.clear()
