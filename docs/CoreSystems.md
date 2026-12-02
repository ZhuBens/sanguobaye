# 核心系统规范 (CoreSystems)

1. **核心单例层**：`EventBus`、`GameManager`、`SceneManager`、`TimeManager`、`SaveManager`、`ResourceManager`、`SettingsManager`、`InputManager`。
2. **双地图分离**：战略地图（`WorldMap.tscn`）与战斗地图（`BattleScene.tscn`）通过 `ArmyManager` 与 `BattleManager` 交换数据。
3. **跨平台输入**：统一 `InputManager` 抽象鼠标、触屏与键盘输入。
4. **渲染与性能**：采用 Godot 4 `gl_compatibility` 兼容性渲染方案，兼顾 Android 中低端机与 Windows 桌面端。
