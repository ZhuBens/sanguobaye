extends Node

## 全局设置管理器 (持久化至 user://settings.cfg，兼容 Android & Windows)

const SETTINGS_PATH := "user://settings.cfg"

signal settings_changed(key: String, value: Variant)

var master_volume: float = 0.8
var bgm_volume: float = 0.7
var sfx_volume: float = 0.85
var ui_scale: float = 1.0
var force_touch_mode: bool = false
var reduced_motion := false
var touch_confirmation := true
var mobile_haptics := true
var target_fps: int = 60

func _ready() -> void:
	load_settings()

func apply_settings() -> void:
	Engine.max_fps = target_fps
	if InputManager != null:
		InputManager.set_touch_mode(force_touch_mode or OS.has_feature("android") or OS.has_feature("ios"))

func save_settings(path := SETTINGS_PATH) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("display", "ui_scale", ui_scale)
	cfg.set_value("display", "target_fps", target_fps)
	cfg.set_value("display", "reduced_motion", reduced_motion)
	cfg.set_value("input", "force_touch_mode", force_touch_mode)
	cfg.set_value("input", "touch_confirmation", touch_confirmation)
	cfg.set_value("input", "mobile_haptics", mobile_haptics)
	return cfg.save(path) == OK

func load_settings(path := SETTINGS_PATH) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		apply_settings()
		return
	master_volume = float(cfg.get_value("audio", "master_volume", 0.8))
	bgm_volume = float(cfg.get_value("audio", "bgm_volume", 0.7))
	sfx_volume = float(cfg.get_value("audio", "sfx_volume", 0.85))
	ui_scale = float(cfg.get_value("display", "ui_scale", 1.0))
	target_fps = clampi(int(cfg.get_value("display", "target_fps", 60)), 30, 120)
	reduced_motion = bool(cfg.get_value("display", "reduced_motion", false))
	touch_confirmation = bool(cfg.get_value("input", "touch_confirmation", true))
	mobile_haptics = bool(cfg.get_value("input", "mobile_haptics", true))
	force_touch_mode = bool(cfg.get_value("input", "force_touch_mode", false))
	apply_settings()

func set_setting(key: String, value: Variant, persist := true) -> void:
	match key:
		"master_volume": master_volume = clampf(float(value), 0.0, 1.0)
		"bgm_volume": bgm_volume = clampf(float(value), 0.0, 1.0)
		"sfx_volume": sfx_volume = clampf(float(value), 0.0, 1.0)
		"ui_scale": ui_scale = clampf(float(value), 0.75, 1.5)
		"target_fps": target_fps = clampi(int(value), 30, 120)
		"force_touch_mode": force_touch_mode = bool(value)
		"reduced_motion": reduced_motion = bool(value)
		"touch_confirmation": touch_confirmation = bool(value)
		"mobile_haptics": mobile_haptics = bool(value)
	apply_settings()
	if persist:
		save_settings()
	settings_changed.emit(key, value)
