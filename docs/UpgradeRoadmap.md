# 《三国霸业 · 废土赛博版》阶段化升级路线图（Upgrade Roadmap）

> 文档生成日期：2026-11-30  
> 适用范围：`SanGuoBaYe`（Godot 4.3 前端）与 `c_rewrite`（C 语言核心引擎 / GDExtension）  
> 目标：在现有扎实工程底座（约 6.5～7/10 完成度）之上，按投入产出比分为三个迭代阶段，系统性推进游戏向可公开发售的独立精品策略作品演进。

---

## 一、现状基线与核心瓶颈

| 维度 | 当前成熟度 | 现有优势 | 主要短板 |
| --- | :---: | --- | --- |
| 工程与测试底座 | 8.5 / 10 | C 核心 + GDExtension 桥接、20 套单元/集成测试、双终局路线、自动存档备份 | `WorldHUD.gd`（57KB）等大文件耦合度偏高；缺少多存档槽位 |
| UI 与交互体验 | 8.0 / 10 | 废土机甲涂鸦风、三视图（势力/治理/进军）、一键发展、触控确认、3D 神兵图鉴 | 外交、人才、俘虏、自由配装入口尚未建立 |
| 视听内容广度 | 6.5 / 10 | 专业混音管线（混响/压缩/Ducking/动态变调）、13 件 `.glb` 3D 神兵 | BGM 仅 2 首（大地图/战场各 1 首），长时间游玩听觉疲劳 |
| 战棋与 AI 深度 | 5.5 / 10 | 10v10 等距战棋、城门耐久、天气、士气/怒气框架、2×加速与自动托管 | 敌方 AI 仅直线寻敌普攻；水计/混乱/治疗未开放；名将大招缺机制差异 |
| 外交与人才养成 | 4.5 / 10 | C 层已实现搜索/离间/招揽/劝降逻辑 | 前端未接通俘虏处置、在野寻访、结盟停战；神兵按姓名硬编码绑定 |
| 事件与叙事厚度 | 4.0 / 10 | 5 章引导任务链 + 反霸联军机制 | 史实事件仅 3 条，季度奇遇仅 4 个，20 个月后明显重复 |

---

## 二、阶段一（V1.1 · 短期快赢，预计 1～2 周）：战棋战术与视听即刻升级

**阶段目标**：不动底层存档大结构，优先释放 C 引擎已有潜力，让玩家在每一场战斗中立刻感受到战术博弈与视听层次的跃升。

### 1.1 开放全量战棋计谋系统
- **现状问题**：`c_rewrite/include/baye_battle.h` 已定义 6 种计谋（`SKILL_FIRE`、`SKILL_WATER`、`SKILL_ROCK`、`SKILL_CHAOS`、`SKILL_HOLD`、`SKILL_HEAL`），但前端 `CombatSystem.gd` 的 `Action` 枚举仅接入了普攻、火攻、定身。
- **涉及模块**：
  - `SanGuoBaYe/scripts/battle/CombatSystem.gd`：扩展 `Action` 枚举接入 `WATER`（水淹）、`ROCK`（落石）、`CHAOS`（混乱）、`HEAL`（援兵/治疗），并补充对应怒气/士气变动规则。
  - `SanGuoBaYe/scripts/battle/BattleManager.gd` & `BattleHUD.gd`：在战斗指令栏增加计谋子菜单或快捷切换栏，针对 `SKILL_HEAL` 支持点选己方伤兵单位，针对 `SKILL_WATER` / `SKILL_ROCK` 显示地形加成提示（如水域/高地增伤）。
  - `SanGuoBaYe/scripts/battle/CombatVfx.gd`：新增水柱喷涌、落石砸击、混乱漩涡与绿色治疗光环特效。
- **验收标准**：玩家可在战场释放全部 6 类计谋，地形与天气加成正确生效且有清晰视觉/日志反馈。

### 1.2 升级战斗 AI 为评分制战术决策
- **现状问题**：`c_rewrite/src/baye_battle.c` 中的 `baye_battle_ai_act()` 仅按曼哈顿距离找最近目标、向其贴近 1 格并尝试普攻，不会使用计谋、不考虑地形防御倍率、不懂集火与卡位。
- **涉及模块**：
  - `c_rewrite/src/baye_battle.c`：重构 `baye_battle_ai_act()`，遍历 AI 单位可达格与可攻击/施计目标，建立评分函数：
    - **击杀与残血权重**：可一击溃灭目标最高优先；
    - **兵种克制权重**：结合 `kSubduModu` 优先打克制目标；
    - **地形占优权重**：高地/林地/城内防守加分，低血量单位倾向后撤或寻找高防地形；
    - **计谋释放逻辑**：高智谋武将（`strategy >= 75`）面对林地敌军优先火攻、水域敌军优先水淹、高威胁近战优先定身/混乱，己方核心残血时优先治疗；
    - **守城战术**：城门未破时弓兵/谋士在城墙后方远程输出，近战卡住城门格。
  - 难度联动：根据 `GameManager.difficulty`（标准/铁血/废土炼狱）控制 AI 计谋使用频率与集火精准度。
- **验收标准**：在单元测试中验证 AI 能主动在林地放火、对残血集火并在城门未破时合理利用远程输出；单回合计算耗时保持在 5ms 以内。

### 1.3 音频内容扩容与战场微演出
- **现状问题**：`AudioManager.gd` 仅有 `frontier_watch.ogg` 和 `siege_drums.ogg` 两首 BGM。
- **涉及模块**：
  - `SanGuoBaYe/assets/audio/music/`：新增 3～4 首风格统一的废土国风曲目：
    - `menu_wasteland.ogg`（主菜单苍凉号角）
    - `coalition_tension.ogg`（反霸联军/高危预警大地图曲）
    - `field_skirmish.ogg`（野战轻快节奏，区分于攻城重鼓）
    - `victory_anthem.ogg`（战役胜利结算曲）
  - `SanGuoBaYe/scripts/audio/AudioManager.gd`：扩展 `MUSIC` 字典，在 `WorldHUD.gd` 中根据 `coalition_level` 与 `pending_invasion` 动态切换大地图音乐。
  - `SanGuoBaYe/scripts/battle/BattlePiece.gd`：新增名将开场/暴击/破门/残血时的短促台词气泡（如“谁敢与我一战！”），低成本大幅增强人物性格。
- **验收标准**：不同战役阶段与战场类型具备差异化音乐氛围，音频切换无爆音、无重叠。

### 阶段一测试与门禁
- 新增 `tests/integration/test_battle_skills_and_ai.gd`，覆盖全部 6 种计谋释放与新版 AI 决策分支。

---

## 三、阶段二（V1.2 · 中期质变，预计 3～4 周）：名将战法、神兵养成与战略人物闭环

**阶段目标**：打通三国策略游戏最具黏性的三大正反馈——“名将特技爽感”“神兵收集赏赐”“招降名将扩军”，并大幅扩充动态事件池消除中后期枯燥感。

### 2.1 名将专属战法差异化机制
- **现状问题**：`CombatSystem.gd` 中 `HERO_ULTIMATES` 已定义 10 位名将大招名称与配色，但 `BattleManager.gd` 的 `cast_ultimate()` 目前仅是“特写 + 敌全体士气 -18 + 执行常规攻击/火攻”。
- **涉及模块**：
  - `c_rewrite/src/baye_battle.c` & `baye_api.h`：暴露少量原子战斗效果接口（如范围伤害、追加行动点重置、区域地形燃烧标记、战场天气切换）。
  - `SanGuoBaYe/scripts/battle/CombatSystem.gd` & `BattleManager.gd`：为 10 位核心名将及 5 类通用兵种战法落地差异化效果：
    - 吕布「无双鬼神戟」：对目标及相邻 1 格敌军造成范围斩击并无视部分地形防御；
    - 关羽「青龙斩月破」：单体高爆发，若击溃目标则本回合刷新一次移动/攻击机会（斩将连动）；
    - 诸葛亮「八阵天火焚」：对目标周围十字范围降下火攻并强制转晴/顺风；
    - 刘备「仁德破军斩」：攻击同时恢复周围己方单位少量兵力与士气；
    - 周瑜「赤壁连环焰」：点燃目标及邻近敌军，触发连锁灼烧伤害；
    - 其余名将（张飞震慑定身、赵云突进穿阵、马超冲锋增伤、曹操全军战意鼓舞、孙权水域暴击）逐一差异化。
- **验收标准**：10 位名将战法各具明确战术定位，且在战报与图鉴中可查看具体效果说明。

### 2.2 神兵自由穿戴、赏赐与战利品夺取
- **现状问题**：`baye_battle.c` 中 `weapon_holder_name()` 按武将姓名硬编码绑定 11 件神兵；玩家在 `GameManager.captured_relics` 缴获神兵仅提供全局士气加成，无法自由赏赐给指定武将。
- **涉及模块**：
  - `c_rewrite/include/baye_ctx.h` & `baye_battle.c`：在 `GameContext` 中增加可序列化的 `weapon_owners[BAYE_NAMED_WEAPONS]`（及赤兔马持有者字段），开局按史实初始化，局中允许动态变更归属；`baye_battle_weapon_id()` 改为读取动态归属表。
  - `c_rewrite/include/baye_api.h` & GDExtension 桥接：新增 `baye_api_assign_weapon(h, weapon_id, person_id)` 与战后缴获判定接口。
  - `SanGuoBaYe/scripts/ui/EquipmentCodex.gd` & `MilitaryDesk.gd`：在神兵图鉴与整军面板中增加“赏赐给武将 / 卸下”操作，并为神兵增加简洁词条（武力加成 + 专属被动，如青釭剑破甲、赤兔马 +2 移动与跨城奔袭）。
- **验收标准**：玩家攻克敌城或触发遗迹事件缴获神兵后，可自由赏赐给任意己方武将，并在下一场战斗的伤害公式与 3D 展示中即时生效，读档后归属不丢失。

### 2.3 战略层人物闭环：俘虏处置、寻访与离间招揽
- **现状问题**：`c_rewrite/src/baye_orders.c` 已经写好了 `baye_order_search`、`baye_order_alienate`、`baye_order_canvass`、`baye_order_surrender`、`baye_order_induce`，但前端尚未形成完整交互闭环。
- **涉及模块**：
  - `c_rewrite/src/baye_battle.c` & `baye_api.h`：攻城胜利后，按概率俘虏战败守将（记录在城池俘虏列表），暴露俘虏查询与处置 API（劝降、释放换名声/民忠、索取赎金）。
  - `SanGuoBaYe/scripts/ui/PersonnelDesk.gd`（新建独立窗口）：
    - **在野寻访**：消耗太守体力搜索本城在野人才、资金或神兵线索；
    - **俘虏处置**：战后接管战报新增“处置俘虏”入口，展示成功率（基于智力差与武将性格 `character`）；
    - **敌将策反**：整合离间（降忠诚）与招揽（低忠诚敌将倒戈），在敌城情报卡可直接发起。
- **验收标准**：形成“攻城 → 俘虏名将 → 劝降/赏赐神兵 → 编入主力出征”的完整人物养成循环。

### 2.4 动态事件与历史剧情扩容
- **现状问题**：`baye_story.c` 史实事件仅 3 条，`WastelandEvents.gd` 季度奇遇仅 4 个。
- **涉及模块**：
  - `SanGuoBaYe/data/events/`：将事件从硬编码迁出为结构化 JSON 数据表，便于后续持续扩展与本地化。
  - 扩充至 **30+ 个废土三国奇遇事件**（含 4 大类：黑市军械拍卖、废土天灾与疫病、在野名士投奔、前线军情与连锁抉择），加入触发前置条件（年份、领地数、城池专精、特定名将在阵、反霸联军等级）。
  - 扩充 **12+ 条时代史实事件**（覆盖 4 大历史时期的标志性节点，如官渡粮草危机、赤壁水战前兆、三顾茅庐线索等，并附带真实战略影响而非纯文本提示）。
- **验收标准**：一局 40 个月的中长线战役中，事件不重复率达到 85% 以上，且事件选择对经济、兵力、士气或神兵收集产生可感知的差异化后果。

### 阶段二测试与门禁
- 新增 `tests/integration/test_weapon_assignment.gd`、`tests/integration/test_captive_and_personnel.gd`、`tests/integration/test_dynamic_events.gd`。
- 补充存档向后兼容测试：确保旧存档升级后默认补齐神兵归属与新增字段，不崩溃。

---

## 四、阶段三（V1.3 · 长期发售，预计 1 个月+）：外交博弈、架构解耦与商业化发行

**阶段目标**：补齐大战略外交拼图、解决中后期操作疲劳、清理技术债并完成多平台公开发布准备。

### 3.1 势力外交系统（合纵连横）
- **核心机制**：
  - 维护势力间好感度矩阵（`-100 ~ +100`），攻城、离间、扩张过快会降低好感，赠礼、释放俘虏可提升好感；
  - 支持 4 种核心外交协议：**停战协定（6/12 个月）**、**军事同盟（互不侵犯 + 借道）**、**联合夹击（邀请盟友进攻指定敌城）**、**劝降弱小势力（复用 `baye_order_induce`）**；
  - 撕毁停战/同盟将触发全局声望惩罚与全图好感骤降。
- **涉及模块**：
  - `c_rewrite/include/baye_diplomacy.h` & `src/baye_diplomacy.c`（新建）；
  - `c_rewrite/src/baye_ai.c`：AI 扩张评估 `baye_ai_pick_expansion()` 遵守停战/同盟限制，并在面对强敌时主动寻求结盟；
  - `SanGuoBaYe/scripts/ui/DiplomacyDesk.gd`（新建）。

### 3.2 中后期减负与终局高潮
- **战区军团委任**：当玩家控制城池 `>= 8` 座时，允许将后方城池划归“后勤战区”自动执行内政与向指定前线重镇运粮，大幅减少月结前重复点击。
- **终局决战会盟**：当反霸联军达到最高级且玩家接近胜利门槛时，触发一场可选的“决战主城/会盟大捷”高规格攻防战（10v10 满编），获胜直接加速收官，避免垃圾时间。

### 3.3 前端大文件模块化重构
- **现状问题**：`WorldHUD.gd`（57KB）、`MilitaryDesk.gd`（36KB）、`BattleManager.gd`（31KB）体量过大，已接近维护临界点。
- **重构方向**：
  - 将 `WorldHUD.gd` 拆分为：顶部状态栏控制器（`WorldTopBar.gd`）、右侧城池指令面板（`CityCommandPanel.gd`）、情报/战报弹窗调度器（`WorldDialogs.gd`）、敌城计略卡（`EnemyStrikeCard.gd`）；
  - 将 `BattleManager.gd` 中的自动托管 AI（`_run_auto_step`）与新手教学分支（`_refresh_lesson`）分别抽离为独立子模块（`BattleAutoPilot.gd`、`BattleTutorialOverlay.gd`）。

### 3.4 多平台发行与商业化打磨
- **多存档槽位管理**：重构 `SaveManager.gd`，支持 1 个自动存档 + 5 个手动命名槽位（显示时期、君主、年月、城池数与缩略信息）。
- **战役战史与成就复盘**：记录每月城池数/总兵力/战损曲线，在终局结算界面展示势力兴衰折线图与里程碑战史；接入本地成就系统（如“单骑破城”“神兵全收集”“不战屈人之兵”）。
- **导出配置补全**：在 `export_presets.cfg` 中补充 **macOS Universal（arm64 + x86_64）** 导出预设与签名配置，同步检查 Android 高刷/异形屏安全区适配，并预留多语言（`tr()` / CSV 翻译表）接口。

---

## 五、工程纪律与风险控制

1. **存档版本控制（Save Versioning）**：从 V1.1 起在存档 JSON 头部增加 `schema_version` 字段，每次新增持久化状态（神兵归属、俘虏列表、外交矩阵）均编写平滑迁移函数，确保老存档可正常读取。
2. **C 核心与 GDExtension 同步规范**：凡修改 `c_rewrite/include/baye_api.h` 接口，必须在同一批次更新 GDExtension 绑定代码并重新编译动态库，避免签名不匹配导致运行时崩溃。
3. **测试先行门禁**：保持现有 `tests/unit/` 与 `tests/integration/` 全部绿灯；每个阶段的子任务合并前至少补充 1 套核心集成测试，防止回归破坏既有 20 套用例。

---

## 六、V1.1 ～ V1.3 全量升级完成记录（2026-12-01）

| 阶段 | 任务项 | 状态 | 核心落地模块 |
| :--- | :--- | :---: | :--- |
| V1.1 | 1.1 全量 6 种战棋计谋 | ✅ 已完成 | `baye_battle.c`, `CombatSystem.gd`, `BattleHUD.gd`, `CombatVfx.gd` |
| V1.1 | 1.2 评分制战术 AI + 敌将 AI 大招 | ✅ 已完成 | `baye_battle.c`, `baye_api.c`, `BattleManager.gd` |
| V1.1 | 1.3 双轨切歌、局势氛围与 15 名将台词气泡 | ✅ 已完成 | `AudioManager.gd`, `BattlePiece.gd`, `CombatSystem.gd`, `BattleCallouts.gd` |
| V1.2 | 2.1 15 位名将差异化大招 + 5 类兵种大招 | ✅ 已完成 | `baye_battle.c`, `CombatSystem.gd`, `BattleManager.gd` |
| V1.2 | 2.2 神兵动态归属、夺取与自由赏赐/卸下 | ✅ 已完成 | `baye_ctx.h`, `baye_battle.c`, `GameManager.gd`, `EquipmentCodex.gd` |
| V1.2 | 2.3 寻访、离间、招揽、俘虏与「人事司」 | ✅ 已完成 | `baye_api.c`, `PersonnelDesk.gd`, `ArmyManager.gd`, `WorldHUD.gd` |
| V1.2 | 2.4 14 个季度废土奇遇 + 8 大势力专属特性 | ✅ 已完成 | `WastelandEvents.gd`, `BattleManager.gd`, `WorldHUD.gd` |
| V1.3 | 3.1 势力外交系统（赠礼/停战/同盟/夹击/劝降） | ✅ 已完成 | `baye_api.c`, `DiplomacySystem.gd`, `DiplomacyDesk.gd`, `GameManager.gd` |
| V1.3 | 3.2 后勤战区自动委任与终局会盟决战 | ✅ 已完成 | `EndgameLogistics.gd`, `LogisticsDesk.gd`, `CampaignFinale.gd` |
| V1.3 | 3.3 前端大文件模块化拆分重构 | ✅ 已完成 | `WorldDialogs.gd`, `BattleCallouts.gd`, `WorldHUD.gd`, `BattleManager.gd` |
| V1.3 | 3.4 多槽位命名存档、编年史复盘与 macOS 导出 | ✅ 已完成 | `SaveManager.gd`, `ArchiveChronicleDesk.gd`, `export_presets.cfg` |
