# P6 阶段验收报告 (P6_Report)

- **已实现模块**：`WorldManager.gd`、`ArmyManager.gd`（`ArmyDispatch` 出征封装与战后 `apply_battle_result()` 回写伤亡、剩余兵力、士气与胜负）、`StrategicMarchSystem.gd`（行军天数、粮草消耗、吕布赤兔马跨 3 城支持、抵达触发战斗）。
- **验证说明**：战略地图与战斗地图已彻底分离为 `WorldMap.tscn` 与 `BattleScene.tscn`，通过 `ArmyManager` 跨场景交换数据。
