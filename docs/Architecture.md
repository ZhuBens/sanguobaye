# 架构设计 (Architecture)

## 1. 分层架构
1. **核心单例层 (`scripts/core/`)**：
   - `EventBus`、`ResourceManager`、`SettingsManager`、`SaveManager`、`TimeManager`、`InputManager`、`SceneManager`、`GameManager`、`ArmyManager`。
   - 所有跨系统通信通过 `EventBus` 信号或 `InputManager` 语义信号解耦，业务逻辑不直接依赖具体输入设备或渲染节点。
2. **C11 规则内核与 GDExtension 桥接 (`bin/libbaye_core.dylib`, `gdextension/`)**：
   - 原生规则引擎负责高密度数值计算、剧本加载、AI 决策与状态机推进，通过 `BayeBridge` 暴露给 GDScript。
3. **双地图分离**：
   - `scenes/strategic_map/WorldMap.tscn` 负责城池、势力、军团与外交。
   - `scenes/battle/BattleScene.tscn` 负责 2D Isometric 地形、分层寻路（`AStarGrid2D` + 局部避障）、阵型、战斗结算与士气。

## 2. 跨平台策略
- **渲染**：统一采用 `gl_compatibility`，兼容 Windows 桌面端与 Android 中低端设备。
- **路径**：存档与配置均使用 `user://saves/` 与 `user://settings.cfg`，兼容 Android 沙盒目录与 Windows `AppData`。
- **输入**：`InputManager` 自动识别 `OS.has_feature("android") / ("ios")`，将键鼠与触控统一映射为语义动作。
