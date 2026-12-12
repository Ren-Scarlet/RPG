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
- 通用战斗 HUD 第一版：目标、任务、当前 Boss 机制、敌人列表、玩家生命/资源、状态效果、技能栏、战斗统计与技能键位设置。

## 战斗底层与当前测试内容

当前 main 接入单人战斗框架测试版，不是完整多人联机或最终职业成品。

### 唯一状态与职责入口

- CombatActor 是单个战斗单位的唯一状态源：HP、多个职业资源、状态效果、仇恨、受击与死亡。
- CombatController 是玩家战斗唯一入口，负责技能执行、GCD、技能队列、冷却、读条、目标选择调用与技能键位绑定。
- CombatTargetController 唯一维护当前目标、焦点目标与敌对目标列表。
- CombatJobController 唯一读取职业配置、资源定义、资源被动规则与自动攻击参数。
- CombatAutoAttackController 独立维护自动攻击开关、攻击距离、伤害与间隔。
- CombatStatisticsController 通过 CombatActor 事件维护本次战斗统计和日志；战斗单位加入场景时注册监听，不再每帧扫描全场。HUD 通过 statistics_changed 更新统计与日志，仅 DPS 数字按显示节奏刷新。
- CombatHUD 只读显示，不维护第二份 HP、资源、状态、目标、冷却、读条或统计数据；状态与敌人列表按事件增删控件，数值只更新现有控件，不再周期性销毁重建。
- CombatHUDResourcePanel 根据 CombatActor 资源定义动态生成资源展示；支持 bar、counter、pips 等通用显示类型，不包含职业名称或专属资源分支。
- BossTimelineController 是 Boss 机制倒计时与结算的唯一时间权威；BossMechanicController 只保存场地预警几何快照并按时间轴指令结算/取消，不自行计时。
- 玩家死亡后，技能、队列、读条、自动攻击和移动全部停止。

### 通用 HUD 布局与信息

HUD 按原型信息结构实现，而非复制原型中的武士资源显示：

1. 左上：当前目标名称、生命值与血条。
2. 左侧任务面板：任务名、星级/类别、目标条目、剩余时间；未配置限时的任务显示“不限时”。
3. 顶部中央：当前 Boss 读条/机制名称和进度，不展示未来时间轴列表。
4. 右侧：存活敌人列表、血量百分比与当前目标高亮；点击条目切换目标。
5. 左下：玩家名称、等级（角色数据未配置时默认 Lv 1）、HP 与职业资源区域。
6. 玩家状态栏：按 CombatActor 状态数据动态展示增益/减益名称、层数与剩余时间。
7. 底部：左侧玩家信息、中间状态效果与技能栏、右侧战斗记录分区排列；技能槽为正方形按键块，技能名称/资源消耗显示在下方，冷却只使用方块内遮罩与倒计时，不再显示技能槽底部冷却条；GCD 总进度仍单独显示。
8. 右下：DPS、总伤害、承受伤害和最近战斗日志。
9. 按键设置：ESC 打开；选择技能槽后按下新按键；按键冲突自动互换；恢复默认；设置保存在 user://combat_keybindings.cfg。WASD、方向键、ESC、F、T 为保留键；目标切换键可在设置中重绑，默认 Tab。

职业资源完全由职业配置提供。每个职业可以定义零个或多个资源，每项可配置 id、名称、上限、初始值、自然回复、图标、显示类型、颜色、顺序和可见性。HUD 资源面板当前支持 bar、counter、pips，未知显示类型回退为通用进度条。增加职业资源不需要修改通用 HUD。

### 战斗规则

- 目标选取：Tab 切换、鼠标左键点选、F 设置焦点目标；HUD 敌人列表也可点击切换。
- GCD 默认 2.5 秒；结束前 0.5 秒允许一个 GCD 技能进入队列。队列执行时重新验证技能、资源和目标。
- 能力技使用独立冷却，可在 GCD 期间穿插，但仍受动作锁约束。
- 读条锁定开始时的目标；玩家移动、目标死亡/失效或目标离开技能距离都会打断读条。
- 自动攻击独立于技能 GCD，需目标有效且进入职业配置的攻击距离；按 T 开关。
- 技能资源消耗支持默认 primary 资源与 resource_costs 多资源消耗字典；资源增益同样支持多资源配置。
- 状态效果支持限时、刷新、叠层、最强效果刷新、属性倍率、DoT、HoT 和主动移除。
- 仇恨按伤害来源累计。

### 测试角色与技能

当前测试职业模板为“冒险者”，测试资源“战意”仅是职业 JSON 的一条数据，不是 HUD 内置资源。技能位于 data/combat/actions.json，当前 1–7 键对应原型技能测试集。

### 当前明确未完成/未验证

- 当前仍是单人战斗框架，不代表多人队伍系统或 LAN 联机。
- 当前技能威力仍作为测试伤害数值，不是最终属性/武器伤害公式。
- 仇恨列表只会显示实际产生伤害仇恨的单位；没有完整多人职责系统。
- 当前任务数据只有文本目标；任务面板可显示配置的 objectives 与 time_limit_seconds，但任务目标自动推进/完成判定尚未建立。
- 目前无药水、独立闪避技能槽、完整连招判定/提示数据；HUD 不会放置只有外观、没有实际功能的假按钮。
- 当前机制库支持圆形、直线、扇形；分摊、击退、点名、连续场地变化尚未实现。
- 尚无最终职业技能动画、角色动作、Boss 美术与音效资源。
- 当前工作环境没有 Godot 4.7 可执行程序，未进行引擎导入、解析或游戏内实测。本次代码和场景只完成静态检查；必须由用户同步后运行 Godot 验证。

## 操作方式

- WASD / 方向键：移动；据点设施附近按 E 互动。
- 副本中点击“返回据点”：返回据点，并恢复进入副本前离开据点的位置。
- 从任务板返回据点：恢复进入任务板前的位置，不再重置到据点中心。
- Tab：切换敌对目标；鼠标左键：点选场景目标；F：设置焦点目标。
- 技能栏点击或按对应数字键：使用技能；T：开关自动攻击。
- ESC：打开技能按键设置；设置期间游戏暂停，选择技能后按新按键，冲突时自动互换。
- GCD 技能在公共冷却结束前 0.5 秒进入队列窗口；能力技独立冷却并受动作锁限制。
- 读条期间移动、目标死亡或目标离开施法距离会打断；施法目标在开始时锁定。

## 数据格式

- 角色：data/characters/characters.json，角色可配置 job_id。
- 职业：data/combat/jobs.json，resources 数组定义资源；每个资源配置 id、name、maximum、initial、regeneration、display。
- 技能：data/combat/actions.json，配置类型、热键、图标图集路径/区域、威力、距离、GCD/独立 CD、读条、动作锁、resource_cost/resource_costs、resource_gain/resource_gains、治疗与效果。技能图集位于 art/icons/skills/技能图集.svg。技能自身资源获得与职业被动资源获得按配置叠加，但同一次触发只由 CombatActor 一次性提交资源变更。
- 状态效果：技能效果可使用 stack_policy（refresh、stack、strongest）、max_stacks、duration、interval、potency、stat 和 modifier。
- Boss 时间轴：data/combat/training_boss_timeline.json，按阶段阈值配置事件时间、读条与机制参数。

## 代码职责

- scripts/core：游戏入口、运行时任务状态、通用 JSON 数组读取与统一 ID 去重入口（load_unique_array）；角色、任务、职业、技能数据均通过同一规则忽略缺失/重复 ID 条目。
- scripts/player/player_controller.gd：玩家通用移动与摄像机边界，读取 CombatActor 死亡状态。
- scripts/combat/combat_actor.gd：战斗单位 HP、多资源、状态效果与仇恨唯一状态源。
- scripts/combat/combat_controller.gd：玩家技能执行、GCD、队列、读条和键位绑定。
- scripts/combat/combat_target_controller.gd：目标选择与焦点目标。
- scripts/combat/combat_job_controller.gd：职业资源配置与被动触发。
- scripts/combat/combat_auto_attack_controller.gd：自动攻击条件、计时与结算。
- scripts/combat/combat_statistics_controller.gd：战斗伤害统计与战斗日志。
- scripts/combat/combat_hud.gd：通用 HUD 布局与只读状态呈现。
- scripts/combat/combat_hud_resource_panel.gd：数据驱动的多资源显示。
- scripts/combat/boss_timeline_controller.gd：Boss 阶段、时间轴事件、唯一读条计时与机制结算时机。
- scripts/combat/boss_mechanic_controller.gd：多实例场地预警几何快照与伤害判定，不持有独立倒计时。
- scripts/maps、scripts/hub、scripts/ui：地图、副本/据点与界面流程。
- data：角色、职业、技能、Boss 时间轴和任务配置。

## 开发约定

完整、强制的开发规则见最高优先级开发规范.md。核心要求：先审计、复用唯一职责实现；内容差异优先数据化；禁止重复、平行、双轨、套娃与无意义包装；每次完成后审计引用、更新交接日志并如实报告测试边界。
