# 核心模块接口说明 (API)

## 1. SaveManager
- `save_slot(slot: int, state_data: Dictionary = {}) -> Dictionary`：写入带版本号与 SHA-256 校验码的 JSON 存档（使用 `.tmp` 原子替换并保留 `.bak` 备份）。
- `load_slot(slot: int) -> Dictionary`：读取并校验存档；若主存档损坏则回退 `.bak` 并自动执行 `migrate_envelope()`。
- `migrate_envelope(env: Dictionary) -> Dictionary`：将 `v1` 扁平存档升级至 `v2` 信封格式。

## 2. ResourceManager
- `load_json_data(res_path: String, use_cache: bool = true) -> Variant`
- `load_resource(res_path: String, use_cache: bool = true) -> Resource`
- `preload_core_data() -> bool`
- `clear_cache() -> void`

## 3. SettingsManager
- `set_setting(key: String, value: Variant) -> void`（支持 `master_volume`, `bgm_volume`, `sfx_volume`, `ui_scale`, `target_fps`, `force_touch_mode`）
- `save_settings() -> bool` / `load_settings() -> void`

## 4. InputManager
- 信号：`action_select_single(screen_pos)`, `action_box_select(rect)`, `action_command_at(screen_pos)`, `action_camera_pan(delta)`, `action_camera_zoom(delta, pivot)`, `action_cast_skill(skill_idx)`, `action_toggle_pause()`
- `set_touch_mode(enabled: bool) -> void`

## 5. SceneManager
- `goto_scene(key: String) -> void`（`boot`, `loading`, `test`, `menu`, `world`, `battle`）
- `goto_with_loading(target_key: String) -> void`
