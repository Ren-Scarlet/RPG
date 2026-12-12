# 幻想狩猎 RPG（Godot 4.7）

这是一个使用 Godot 4 和 GDScript 开发的 2D RPG 项目。战斗规则以《最终幻想14》为设计基准；画面仍为本项目自己的 2D 形式。

开发规范入口：[最高优先级开发规范](最高优先级开发规范.md)。每次开发前必须先阅读；禁止重复造轮子是最高优先级约束。

## 当前流程

开始菜单 → 角色选择 → 方形玩家据点 → 任务板接取委托 → 据点任务出发点 → 林地战斗测试副本。

## 当前已实现

- 开始菜单与角色选择。
- 据点与副本共用同一玩家场景、移动控制器与摄像机边界。
- 据点设施交互、任务板与 JSON 任务数据。
- 林地测试副本、障碍、任务提示与返回据点入口。

## 战斗底层与当前测试内容

当前 main 接入单人战斗框架测试版。本次完成了战斗生命周期和 Boss 机制调度的架构整理。它不是完整多人联机或最终职业成品。

### 唯一状态与职责入口

- CombatActor 是单个战斗单位的唯一状态源：HP、职业资源、状态效果、仇恨、受击与死亡。
- CombatController 是玩家战斗唯一入口，负责输入协调、技能执行、GCD、技能队列、读条与冷却流程。
- CombatTargetController 唯一维护当前目标、焦点目标与敌对目标列表。
- CombatJobController 唯一读取职业配置、资源规则和被动触发规则。
- CombatAutoAttackController 独立维护自动攻击开关、攻击距离、伤害与间隔；数值来自职业 JSON。
- CombatHUD 只读取战斗状态，不维护第二份 HP、资源、状态、目标或冷却。
- BossTimelineController 管理 Boss 阶段、事件顺序、读条与取消；BossMechanicController 维护可并行执行的场地机制实例。
- 玩家死亡后，技能、队列、读条、自动攻击和移动全部停止。

### 战斗规则

- 目标选取：Tab 切换、鼠标左键点选、F 设置焦点目标；无效/死亡目标会被清理。
- GCD 默认 2.5 秒；结束前 0.5 秒允许一个 GCD 技能进入队列。队列执行时重新验证技能、资源和目标。
- 能力技使用独立冷却，可在 GCD 期间穿插，但仍受动作锁约束。
- 读条锁定开始时的目标；玩家移动、目标死亡/失效或目标离开技能距离都会打断读条。读条开始时启动 GCD/能力技冷却；中断不返还冷却。
- 自动攻击独立于技能 GCD，需目标有效且进入职业配置的攻击距离；按 T 开关。
- 职业资源支持上限、初始值、自然回复、技能消耗/回复，以及 GCD 命中、能力技命中、自动攻击命中、受到伤害等被动触发。
- 状态效果支持限时、刷新、叠层、最强效果刷新、属性倍率、DoT、HoT 和主动移除；效果 ID 是单位状态的唯一键。
- 仇恨按伤害来源累计，使用弱引用避免仇恨记录持有已释放单位。

### 测试角色与技能

当前测试职业模板为“冒险者”，资源为“战意”，配置位于 data/combat/jobs.json。技能位于 data/combat/actions.json：

| 按键 | 技能 | 验证内容 |
|---|---|---|
| 1 | 基础斩击 | GCD、资源回复、伤害 |
| 2 | 战意爆发 | 能力技独立冷却、资源回复 |
| 3 | 蓄力斩 | 2 秒读条、资源消耗、中断 |
| 4 | 裂伤斩 | DoT 与最多 3 层叠加 |
| 5 | 战斗调息 | 自我治疗、伤害提升状态 |
| 6 | 破甲斩 | 目标易伤状态 |
| 7 | 战地急救 | HoT |

自动攻击默认开启，T 切换；攻击伤害、间隔和距离由职业 JSON 配置。

### Boss 测试

林地副本中的“试炼巨像”使用 data/combat/training_boss_timeline.json。Boss 在受到玩家首次伤害后启动内部时间轴；按 HP 阈值切换阶段。阶段切换与 Boss 死亡会取消当前读条和所有未结算机制。机制库支持圆形、直线、扇形，并可同时维护多个机制实例。

玩家只会看到当前 Boss 读条与阶段，不会看到未来时间轴清单。

## 操作方式

- WASD / 方向键：移动；据点设施附近按 E 互动。
- 副本中点击“返回据点”：返回据点。
- Tab：切换敌对目标；鼠标左键：点选目标；F：设置焦点目标。
- 1–7：使用测试技能；T：开关自动攻击。
- GCD 技能在公共冷却结束前 0.5 秒进入队列窗口；能力技独立冷却并受动作锁限制。
- 读条期间移动、目标死亡或目标离开施法距离会打断；施法目标在开始时锁定。

## 数据格式

- 角色：data/characters/characters.json，角色可配置 job_id。
- 职业：data/combat/jobs.json，配置资源、自动攻击参数与被动触发规则。
- 技能：data/combat/actions.json，配置类型、热键、威力、距离、GCD/独立 CD、读条、动作锁、资源消耗/回复、治疗与效果。
- 状态效果：技能效果可使用 stack_policy（refresh、stack、strongest）、max_stacks、duration、interval、potency、stat 和 modifier。
- Boss 时间轴：data/combat/training_boss_timeline.json，按阶段阈值配置事件时间、读条与机制参数。

## 当前明确未完成/未验证

- 当前队伍 HUD 是单人测试状态展示，不代表多人队伍系统；多人同步、真实队伍职责与 LAN 联机尚未实现。
- 当前威力仍作为测试伤害数值，不是最终属性/武器伤害公式。
- 仇恨列表目前只会显示实际产生伤害仇恨的单位；没有完整多人仇恨职责。
- 尚无最终职业技能动画、角色动作、Boss 美术与音效资源。
- 当前机制库为圆形、直线、扇形；分摊、击退、点名、连续场地变化等机制尚未实现。
- 当前工作环境没有 Godot 4.7 可执行程序，未进行引擎导入、解析或游戏内实测。本次只完成代码结构、引用、场景节点与 JSON 静态审计；必须由用户同步后运行 Godot 验证。

## 代码职责

- scripts/core：游戏入口、运行时任务状态、通用 JSON 数组读取。
- scripts/player/player_controller.gd：玩家通用移动与摄像机边界，读取 CombatActor 死亡状态。
- scripts/combat/combat_actor.gd：战斗单位 HP、资源、状态效果与仇恨唯一状态源。
- scripts/combat/combat_controller.gd：玩家技能执行、GCD、队列、读条和战斗生命周期协调入口。
- scripts/combat/combat_target_controller.gd：目标选择与焦点目标。
- scripts/combat/combat_job_controller.gd：职业配置、资源与被动触发。
- scripts/combat/combat_auto_attack_controller.gd：自动攻击条件、计时与结算。
- scripts/combat/combat_hud.gd：只读战斗 HUD。
- scripts/combat/boss_timeline_controller.gd：Boss 阶段、时间轴事件、读条生命周期。
- scripts/combat/boss_mechanic_controller.gd：多实例场地预警与判定。
- scripts/maps、scripts/hub、scripts/ui：地图、副本/据点与界面流程。
- data：角色、职业、技能、Boss 时间轴和任务配置。

## 开发约定

完整、强制的开发规则见最高优先级开发规范.md。核心要求：先审计、复用唯一职责实现；内容差异优先数据化；禁止重复、平行、双轨、套娃与无意义包装；每次完成后审计引用、更新交接日志并如实报告测试边界。
