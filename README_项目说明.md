# 幻想狩猎 RPG（Godot 4.7）

这是一个使用 Godot 4 和 GDScript 开发的 2D 动作 RPG 项目。

## 当前流程

开始菜单 → 角色选择 → 方形玩家据点 → 任务板接取委托 → 据点任务出发点 → 测试副本。

## 当前已实现

- 开始菜单与角色选择。
- 一个测试角色；据点和副本共用同一玩家场景、移动控制器与摄像机边界设置。
- 据点与测试副本共用 scenes/maps/BasicGround.tscn：纯色方形地面与四周碰撞边界。
- 据点保留四个设施标记：铁匠铺、任务板、商店、任务出发点。
- 靠近设施按 E 互动；铁匠铺与商店目前明确提示暂未开放。
- 任务板按 ☆1 至 ☆7 星级分类，任务数据读取自 data/tasks/tasks.json。
- 接取任务后由 RunState 保存当前委托；出发点根据任务数据中的 map_scene 进入副本。
- 林地测试副本保留少量碰撞障碍、任务提示与返回据点入口。

## 操作方式

- WASD 或方向键：移动。
- 靠近据点设施：按 E 互动。
- 副本内点击「返回据点」：返回据点地图。

## 数据格式

角色数据：data/characters/characters.json，顶层为数组，每项至少包含 id 和 name。

任务数据：data/tasks/tasks.json，顶层为数组，每项包含 id、rank、title、category、description、objective、map_scene、recommended_level。

增加任务数据并提供对应地图场景后，任务板与任务出发点会读取数据，不需要复制任务流程。

## 代码职责

- scripts/core/：游戏入口、运行时状态、通用 JSON 数组读取。
- scripts/ui/：开始菜单与角色选择。
- scripts/hub/：据点流程、设施标记与任务板。
- scripts/player/：玩家通用移动与摄像机边界。
- scripts/maps/：共用基础地面与副本流程。
- data/：角色与任务 JSON 数据。

## 开发约定

- 一个脚本只负责一个清晰职责。
- 先检查并复用已有系统，不建立重复或平行实现。
- 不为尚未要求的功能提前制造系统。
- 每个阶段完成后更新交接日志。
