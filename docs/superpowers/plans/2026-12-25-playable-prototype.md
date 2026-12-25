# 余烬围城原生可玩版本实现计划

> For agentic workers: use superpowers:subagent-driven-development for independent documentation and visual-world tasks; integrate and verify in the current session.

**Goal:** 交付可双击运行的 Godot 3D 单机原型，以及覆盖总设计稿所有表格的独立深入设计文档。

**Architecture:** 原生 Godot 场景表现，平面移动与碰撞，数据驱动经济和角色规则。`game_state.gd` 管理可序列化状态，`main.gd` 协调昼夜和战斗，`world_builder.gd` 创建可探索城镇，`hud.gd` 管理中文界面，规则由 `catalog.gd` 统一提供。

**Tech Stack:** Godot 4.5.1，GDScript，程序化低多边形 3D，美术素材无需联网依赖。

**Spec:** `docs/余烬围城_游戏设计文档_v0.3.md`。

## Global Constraints

- 单机；Windows 原生；不是全按钮网页游戏。
- 白天无僵尸，夜间清场后进入黎明。
- 每次新档 500 金币，主角 1 人，初始居民 0 人。
- 金币加一名已营救普通幸存者转为步枪手，总人口不变。
- 自动机枪装到城墙挂点，不占人口，射击实际扣弹。
- 手雷、爆破陷阱来自探索，商店不可购买。
- 同时交付可以试玩的工程与独立设计文档，所有缩减写入试玩说明。

## Files and interfaces

| File | Responsibility |
| --- | --- |
| `game/project.godot`, `game/main.tscn` | 启动配置与根场景 |
| `game/scripts/catalog.gd` | 稳定商品、武器、建筑、道具初值 |
| `game/scripts/game_state.gd` | 购买、转职、背包、入库、生产、存档 |
| `game/scripts/world_builder.gd` | 独立 3D 城镇与角色视觉，静态 `build(parent)->Dictionary` 返回 poi、walls、obstacles、core |
| `game/scripts/main.gd` | 移动、瞄准、射击、敌人、昼夜、陷阱与设备 |
| `game/scripts/hud.gd` | 状态栏、任务、地图、采购、驻防与建造面板 |
| `game/tests/test_rules.gd` | 实际经济、转职、道具与保存恢复测试 |
| `game/tests/smoke.gd` | 真实场景载入与自动昼夜闭环检查 |
| `docs/设计细则/` | 每张原始表格对应独立文档，含详细边界、公式、数值与验收 |
| `开始游戏.cmd`, `试玩说明.md` | 双击入口、操作与已实现范围 |

## Tasks

- [x] 1. 拆分 21 张原表并扩写，建立索引和原表映射；核对金额与职业转换。
- [x] 2. 下载并验证便携 Godot，建立规则与回归验证；34项修复回归在实现前确认失败。
- [x] 3. 实现状态与商品配置，运行规则测试：无钱不扣款、转职不增人口、探索专属物不可买、已杀敌不重复奖励、入库后才日耗、读档保持状态。
- [x] 4. 创建程序化城镇、墙体、核心、物资点与可识别的角色模型；主角实际移动且受实体阻挡。
- [x] 5. 接入中文 HUD 与随时采购，搜索、护送与物资入库；日夜切换、实际射击与敌人拆墙。
- [x] 6. 接入转职人员自主射击、墙载自动机枪、手雷、预埋爆破陷阱与升级建造。
- [x] 7. 完成 3 夜胜负、手动与黎明存档、双击启动入口，另提供可单独复制的原生 exe＋PCK。
- [x] 8. 完成 headless 规则、15项集成、34项回归、连续三夜与打包程序验证；实窗观察了昼间画面和搜索接收结果，采购和夜战由实际场景模拟验证，手感与人类难度留给试玩反馈。

## Implementation decisions

原型把白天缩短至 4 分钟，可主动入夜；夜袭分批生成，不要求等待完整 3 分钟才开始清场。地图压缩到约 120 米范围，保留城镇探索与实体空间。完整数值设计继续保留长期版本，试玩说明逐项区分。

## Progress ledger

当前目录没有 Git 仓库，直接在用户指定的新项目目录开发，不创建多余 worktree 或发布远程内容。

## 完成记录

- 设计：21份系统细则，最终扩写约2.9万汉字，唯一原表映射，附索引与实际实现对照。
- 实现：7地点、4枪械、2种协防职业、3类敌人、墙载自动机枪、生产与生活物资、手雷/陷阱、三夜与存档。
- 审查：首次发现出生卡怪及12项边界问题，集中修复后范围复核通过，见`qa/re-review.md`。
- 最终验证日志：`qa/final-rules.log`、`qa/final-regressions.log`、`qa/final-integration.log`、`qa/final-campaign.log`、`qa/packaged-startup.log`，均退出0。
- 交付入口：根目录`余烬围城.exe`，便携包`build/Emberhold.exe`及同目录`Emberhold.pck`。
- 实际试玩范围、简化与未制作内容公开列在根目录`试玩说明.md`及`docs/试玩实现对照.md`。
