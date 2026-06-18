# STUDY.md — 通过本项目学习 Godot 4

> 写给 Godot 新手。每一节都标注了**项目里具体用到的文件:行号**，
> 打开 IDE 双击跳转就能看到实际代码。
>
> 阅读顺序建议：先把游戏跑起来 → 跟着本文按章节顺序看代码 → 试文末的练习。

---

## 0. 先建立心智能模型

Godot 项目的所有可视/可执行内容都长在一棵**节点树**上：

```
App
└── Scene (e.g. Main.tscn)
    └── Node (位置、变换、子节点)
        └── Node
            └── ...
```

每个节点有一个**类型**（`Node2D`, `Sprite2D`, `RigidBody2D`, `Control`, `Button`…），
类型决定了它**能做什么**。脚本是给节点"加行为"的最常见方式。

> **关键认识**：你写的 `.gd` 文件**不是程序入口**，它**附在某个节点上**。程序的入口是 `project.godot` 里的 `run/main_scene` —— 通常是 `Main.tscn`。

---

## 1. Godot 4 关键概念

### 1.1 `@tool` 脚本：在编辑器里也跑

普通 `.gd` 只在游戏运行时执行。**带 `@tool` 注解**的脚本在编辑器里也跑 —— 可以用来做自定义 Inspector、做场景预览、生成资源。

本项目**没用** `@tool`（游戏逻辑不需要在编辑器跑），但你以后做插件或编辑器扩展会用到。

### 1.2 `_ready()` vs `_process()` vs `_physics_process()`

| 钩子 | 触发时机 | 典型用途 |
|---|---|---|
| `_ready()` | 节点**首次**进入树，子节点都已就绪 | 初始化、连信号 |
| `_process(delta)` | 每帧（按帧率） | 输入响应、UI 更新、相机跟随 |
| `_physics_process(delta)` | 固定 60 Hz | 物理相关逻辑（与 `RigidBody2D` 同步） |

> **新手常犯错误**：把物理判断写在 `_process()` 里，物体在不同帧率下表现不一致。物理相关用 `_physics_process()`。

**项目实例**：
- `Fruit._ready()` 加载 `FruitData`、创建 `CircleShape2D`、`connect` 信号 —— `scripts/Fruit.gd:26`
- `PlayArea._process()` 检测危险线计时 —— `scripts/PlayArea.gd:24`
- `Spawner._process()` 跟随鼠标 X 坐标 —— `scripts/Spawner.gd:35`

### 1.3 `@onready` 延迟初始化

```gdscript
@onready var _sprite: Sprite2D = $Sprite
```

等价于：
```gdscript
var _sprite: Sprite2D
func _ready() -> void:
    _sprite = $Sprite
```

**目的**：保证 `$Sprite`（一个子节点查找）只在节点确实进入了场景树时执行。`_ready()` 之前节点可能还没准备好。

> **新手常见坑**：在 `_ready()` **之前**用 `@onready` 变量。比如 `setup()` 方法在 `add_child` 之前被调用 —— 那时 `@onready` 还是 `null`！本项目 `MergeEffect.gd` 用 `var _cfg_radius` 而不是 `@onready var _flash` 解决。

### 1.4 `@export` 让变量出现在 Inspector

```gdscript
@export var speed: float = 200.0      # 出现在 Inspector，可被设计师改
@export_range(0.1, 10.0, 0.1) var danger_time: float = 2.0   # 带滑块范围
var _private: int = 0                  # 不 export，编辑器看不到
```

**项目实例**：
- `FruitData` 全字段都 `@export` —— `scripts/FruitData.gd:12-34`
- `PlayArea.danger_time` 用 `@export_range` —— `scripts/PlayArea.gd:12`

### 1.5 静态类型 — GDScript 4 的关键升级

GDScript 4 全面支持可选静态类型。`scripts/Fruit.gd` 里到处是类型注解：

```gdscript
func _check_merge_partner(other_node: Node) -> Fruit:
    var now: int = Time.get_ticks_msec()
    if now < _merge_cd_until_ms or now < other._merge_cd_until_ms:
        return null
    return other
```

**收益**：
- 编译时报错（不用等到运行时才崩）
- 编辑器能自动补全
- 性能更好（少做类型检查）

> **新手策略**：先把所有 `var x = 0` 改成 `var x: int = 0`，所有 `func foo(x):` 改成 `func foo(x: T):`。错了编译器会吼你 —— 这是学习类型最快的方式。

### 1.6 信号 (Signals) — Godot 的解耦核心

```gdscript
# 定义方 (scripts/GameManager.gd:8-12)
signal score_changed(new_score: int)
signal game_over(won: bool)

# 触发方
score = 100   # setter 内部 emit("score_changed", 100)

# 监听方
GameManager.score_changed.connect(_on_score_changed)
```

**对比方法调用**：
```gdscript
# 方法调用 —— 紧耦合，谁发出谁知道谁接收
game_manager.update_score_label(score)

# 信号 —— 解耦，发出方不知道也不在乎谁在听
GameManager.score_changed.connect(_on_score_changed)
```

**项目里的典型信号流**：
```
Fruit._request_merge() 
  → GameManager.add_score() → emit score_changed
  → HUD._on_score_changed() 自动更新 Label
  → GameManager.end_game() → emit game_over
  → GameWorld._on_game_over() 显示结算面板
```

`GameWorld` 同时监听 `Spawner.dropped`、`Container.danger_triggered`，这就是事件驱动 UI。

### 1.7 `class_name` — 全局类注册

```gdscript
class_name Fruit
extends RigidBody2D
```

`class_name` 让这个脚本**全局可引用**：
```gdscript
var f: Fruit = ...                  # 任何脚本都能用 Fruit 类型
preload("res://scenes/Fruit.tscn")  # 实例化
```

**但有坑**：不能与 Godot 内置类型同名 —— `Container`、`Control`、`Panel`、`Node`、`Sprite2D` 全部是保留字。本项目最初把类叫 `Container` 就踩过 —— 已重命名为 `PlayArea`。

完整保留字清单：打开 Godot → "Search Help" → 搜 `class_name` 列表。

### 1.8 `Resource` vs `Scene (PackedScene)` vs `Node`

| 类型 | 是什么 | 文件 | 用法 |
|---|---|---|---|
| `Resource` | 纯数据（没行为） | `.tres` 或 `.res` | 配置、关卡数据、SO 模式 |
| `PackedScene` | 一棵**节点树**的快照 | `.tscn` | 整个场景的模板 |
| `Node` | 树里一个活节点 | （运行时存在） | 通过 `.tscn` 实例化得到 |

**项目实例**：
- `FruitData extends Resource` —— `scripts/FruitData.gd:2`。是数据，没行为。
- `Fruit.tscn` 是 `PackedScene`，实例化出 `RigidBody2D`。
- `Fruit extends RigidBody2D` —— 是 Node，加了行为。

`PackedScene` 可以多层嵌套：`Main.tscn` 嵌 `PlayArea.tscn` 嵌 `StaticBody2D` + `CollisionShape2D`...

### 1.9 资源加载：`preload` vs `load`

```gdscript
const FRUIT_SCENE := preload("res://scenes/Fruit.tscn")   # 编译时加载
var some_scene = load("res://scenes/X.tscn")               # 运行时加载
```

- `preload` 在**编译期**就把资源拉进来，**字符串里写死路径**，所以编辑器能追踪依赖、改名会同步。
- `load` 在运行时按字符串查，灵活但慢一点。

**项目实例**：
- `GameWorld` 用 `preload` 固定 Fruit 和 MergeEffect 的路径 —— `scripts/GameWorld.gd:6-7`
- `GameManager._populate_fruit_table()` 用 `ResourceLoader.exists` + `load` 拼路径 —— `scripts/GameManager.gd:131-138`

### 1.10 `SubResource` vs `ExtResource`（.tscn 里）

```ini
[sub_resource type="CircleShape2D" id="CircleShape2D_body"]
radius = 22.0

[ext_resource type="Texture2D" path="res://icon.svg" id="1_icon"]

[node name="Sprite"]
shape = SubResource("CircleShape2D_body")
texture = ExtResource("1_icon")
```

| 区别 | SubResource | ExtResource |
|---|---|---|
| 存哪 | 嵌在 .tscn 文本里 | 独立 .svg / .png / .gd 文件 |
| 共享 | **同一 .tscn 实例化时共享** | 通常独立 |
| 修改 | 改了影响所有引用者 | 改了不影响别人 |

**致命陷阱**：见 §1.11。

### 1.11 ⚠️ 共享 SubResource 陷阱

`.tscn` 里的 `SubResource("CircleShape2D_body")` 是**单一对象**。每次 `instantiate()` 出的 `Fruit` 节点的 `CollisionShape2D.shape` 都**指向同一个** `CircleShape2D`。

```gdscript
# 错 ❌ —— 改了共享对象！
(_shape.shape as CircleShape2D).radius = _data.radius

# 对 ✅ —— 每次 new 一个新 shape 给自己用
var body_shape := CircleShape2D.new()
body_shape.radius = _data.radius
_shape.shape = body_shape
```

如果你在 `Fruit.gd` 用了第一行，会发生：
1. 生成樱桃 → 共享 shape.radius = 22
2. 生成草莓 → 共享 shape.radius = 32
3. **之前的樱桃碰撞也变成 32 了** → 看起来水果"漂浮"

**判断标准**：任何运行时改 `*.radius` / `*.size` / `*.points` 的 shape/path/polygon，先 `duplicate()` 或 `new()`。

完整讲解：见 `CLAUDE.md §Critical patterns #1`。

### 1.12 Groups（节点分组）

```gdscript
# 加进组
add_to_group(&"enemies")
# .tscn 里直接声明：node groups=["enemies"]

# 查找
for e in get_tree().get_nodes_in_group(&"enemies"):
    e.hp -= 1
```

**项目实例**：
- `Main.tscn` 的 `Camera2D` 在 `main_camera` 组 —— `scenes/Main.tscn:43`
- `ScreenShake` 找不到相机时遍历组 —— `scripts/ScreenShake.gd:61`

### 1.13 Autoload（全局单例）

在 `project.godot → [autoload]` 注册：

```ini
[autoload]
GameManager="*res://scripts/GameManager.gd"
```

加了 `*` 前缀的脚本**在所有场景之前**实例化为一个常驻节点。任何脚本都能直接 `GameManager.score` 调用。

**注意**：Autoload 节点的 `process_mode` 默认 `PAUSABLE`。如果你想它在暂停时仍工作（处理 ESC、计分、播放暂停音乐），**必须在 `_ready()` 里改成 `PROCESS_MODE_ALWAYS`**。

**项目实例**：
- `GameManager` 改 `process_mode = ALWAYS` —— `scripts/GameManager.gd:60`
- `ScreenShake` 改 `process_mode = ALWAYS` —— `scripts/ScreenShake.gd:20`

---

## 2. 项目架构 — 为什么这么设计

### 2.1 单一数据源：`GameManager.FRUIT_CHAIN`

`scripts/GameManager.gd:24-34` 是整个项目的"配置文件"。它不是一个 `.tres` 资源类，**而是一段硬编码的常量** —— 因为：

1. 这 11 行几乎不会变（改水果 = 改美术 + 改半径）
2. 用 `const` 数组在编译期就确定，编辑器能静态分析
3. 改一行 = 整个游戏链条跟着变（不用在多个 `.tres` 间同步）

如果以后想要"用户自定义水果"，那时再切到 `.tres` 也不迟。

### 2.2 数据驱动：`FruitData` 资源类

```gdscript
class_name FruitData
extends Resource

@export var id: StringName
@export var radius: float
@export var next_index: int
@export var texture: Texture2D
```

为什么不用字典？**因为类型安全**。访问 `data.radius` 比 `data["radius"]` 多一层校验，编辑器也能自动补全。

**为什么在 `GameManager` 里 `FruitData.new()` 而不是用 `.tres`？** —— 因为 `FruitData` 的字段是 `GameManager` 已知的，没必要让设计师手填 `.tres`。`texture` 字段虽然是 `@export`，但实际值由 `GameManager._populate_fruit_table()` 加载并赋值。**这让"美术改路径 = 改 GameManager 里的拼字符串逻辑"成为单一控制点**。

### 2.3 拆分 Autoload 的判断标准

本项目有两个 Autoload：`GameManager` 和 `ScreenShake`。什么时候该用 Autoload？

| 用 Autoload | 不用 Autoload |
|---|---|
| 跨多个场景存在 | 只在一个场景用 |
| 几乎所有节点都要访问 | 只被一两个节点用 |
| 生命周期 == 应用生命周期 | 跟场景切换共存亡 |

**反例**：如果 `DebugOverlay` 做成 Autoload，开发模式一开就常驻；做成普通节点，build 时直接不实例化就行了。**所以 `DebugOverlay` 是 Main.tscn 的子节点**。

### 2.4 父子节点 vs 信号 — 何时用哪个

- **父子节点**：紧耦合，"这个 UI 属于这个场景" → 用 `@onready var btn = $Path/To/Button`
- **信号**：跨组件，"这一处发生变化，其他多处要响应" → 用 `signal`

`GameWorld` 同时用了两者：
- 父子：`$FruitsRoot` `add_child(fruit)`，因为 `Fruit` 物理上是 `GameWorld` 的子
- 信号：监听 `GameManager.game_over`，因为 `GameManager` 是 Autoload 不是父节点

### 2.5 物理分层：layers + masks

每个 `PhysicsBody2D` / `Area2D` 有：
- `collision_layer`：我在哪些层
- `collision_mask`：我要跟哪些层发生关系

`project.godot` 第 70-72 行起名：
```
physics/2d_physics/layer_1="fruit"
physics/2d_physics/layer_2="wall"
physics/2d_physics/layer_3="danger_zone"
```

| 节点 | layer | mask | 原因 |
|---|---|---|---|
| Fruit (RigidBody2D) | 1 (fruit) | 3 (1+2) | 自己人之间撞 + 撞墙 |
| Wall (StaticBody2D) | 2 (wall) | 0 | 不主动检测 |
| DangerZone (Area2D) | 3 (danger) | 1 | 监听水果进入 |

**调试技巧**：F3 开碰撞可视化。如果某物该撞不撞，检查它的 `mask` 是不是缺了对方的 `layer`。

---

## 3. 走一遍核心流程：两个水果合并

> 这是本项目最复杂的部分。读完后你应该能自己实现一个"敌人死亡"或"子弹碰撞"功能。

### 3.1 信号注册（设计期）

`Fruit.gd:48-50`：
```gdscript
_trigger.area_entered.connect(_on_area_entered)
contact_monitor = true
max_contacts_reported = 8
body_entered.connect(_on_body_entered)
```

**为什么监听两个？** `Area2D` 触发精确（同心圆完全重合才触发），`RigidBody2D.body_entered` 是兜底（刚体一接触就触发，哪怕 trigger 圆没完全重合）。**双保险**。

### 3.2 守卫（Fruit.gd:67-82）

```gdscript
func _check_merge_partner(other_node: Node) -> Fruit:
    if _has_merged or _merging: return null
    if not (other_node is Fruit): return null
    var other: Fruit = other_node as Fruit
    if other == self or other.fruit_id != fruit_id: return null
    if other._has_merged or other._merging: return null
    var now: int = Time.get_ticks_msec()
    if now < _merge_cd_until_ms or now < other._merge_cd_until_ms: return null
    return other
```

6 个守卫，**前 5 个保证"我不会出错"，最后 1 个保证"刚生成的水果不立刻合成"**。

**最关键**的 `return other` 模式：返回 `Fruit` 而不是 `bool`。原因 —— 静态类型让 `_request_merge(other: Fruit)` 知道 `other` 一定不是 `null`。如果用 `_can_merge_with() -> bool` 模式，编译器会抱怨"传 `Node` 给需要 `Fruit` 的函数"。

### 3.3 互斥锁（Fruit.gd:91-92）

```gdscript
_merging = true
other._merging = true
```

**在最早**设置。**为什么？** —— 当 A 触发 B 的 `area_entered` 时，Godot 几乎同时也会触发 B 对 A 的 `area_entered`（**信号是双向的**）。如果没有这个锁，B 也会调 `_request_merge(A)`，**会合成两次**。互斥锁让第二个调用看到 `_merging=true` 直接 bail。

### 3.4 计分（Fruit.gd:97）

```gdscript
# Score the merge *before* any early return so even watermelon+watermelon
# (a win condition that ends the game) still pays out.
GameManager.add_score(_data.score_value)
```

**在 `if next_data == null: return` 之前**加分数。否则两个西瓜合并时直接 return，玩家赢了一局**但没分**。

这是新手最常忽略的边界情况。

### 3.5 生成下一级（Fruit.gd:118-122）

```gdscript
var world := get_tree().current_scene
if world and world.has_method("spawn_fruit_at"):
    world.spawn_fruit_at(next_data.id, midpoint)
    world.spawn_merge_effect(midpoint, next_data.radius)
```

`Fruit` 不直接 `add_child` 新水果 —— 它**委托给 `GameWorld`**。原因：
- `GameWorld` 是 `FruitsRoot` 的持有者，知道往哪 add
- `Fruit` 只关心"升级到 X 在位置 Y"，不关心父节点
- 单元测试时可以 mock `spawn_fruit_at` 不污染场景

### 3.6 清理（Fruit.gd:127-130）

```gdscript
func _finish_merge(other: Fruit) -> void:
    _has_merged = true
    other._has_merged = true
    queue_free()
    other.queue_free()
```

**`queue_free()` 不是 `free()`**！`queue_free()` 把节点标记为"下一帧删除"，而 `free()` 立即删。在物理回调里立刻 `free()` 容易崩（Godot 还在迭代该节点）。

---

## 4. 练习 — 改点东西来加深理解

按难度排序。建议都做一遍，**做完一个再看下一个的提示**。

### 🟢 简单（熟悉工具）

1. **改最高分存档路径**：`GameManager.SAVE_PATH` 改成 `"user://scores/wm_high.bin"`。**提示**：要确保父目录存在。
2. **加一个"再玩一次"按钮的快捷键**：`G`。**提示**：在 `project.godot → [input]` 加 action，在 `GameManager._input` 里处理。
3. **改危险线触发时间**：`PlayArea.danger_time` 默认 2.0。改成 0.5 体验"快死"模式，改 5.0 体验"宽松"模式。
4. **让 Spawner 鼠标离开窗口后回到中心**：`Spawner._update_x_from_input` 里加一个 fallback。

### 🟡 中等（理解数据流）

5. **加第 12 个水果** "大西瓜"：在 `FRUIT_CHAIN` 末尾加一行 `{"id": &"giant_melon", "name": "大西瓜", "radius": 210.0, "next": -1}`，再画一个 `giant_melon.svg` 跑 `python tools/convert_svg.py`。**注意**：SVG viewBox 仍是 `0 0 100 100`，半径是 GameManager 控制的。
6. **让 Spawner 显示**三**个下一颗**（很多同类游戏的特性）。**提示**：扩展 `Spawner.tscn` 加两个 `Sprite2D` 节点 + 两个 `Label`，在 `_pick_next` 改写。
7. **改合成动画**：让 `MergeEffect` 改成"先放大 1.5x 再缩小到 0"（"啵" 的感觉）。**提示**：改 `MergeEffect._animate_flash` 里的 `tween_property`。
8. **记录每种水果的合成次数**：在 `GameManager` 加 `Dictionary[StringName, int]`，合成时 `dict[id] = dict.get(id, 0) + 1`，HUD 显示"合成樱桃 X 次"。

### 🔴 困难（综合练习）

9. **撤销 / 回退道具**：在 HUD 加一个"撤销"按钮（消耗游戏内货币），按下时回到上一次稳定状态。**提示**：每次 `queue_free` 前把节点存到 `FruitsRoot.freeze` 后存到栈，撤销时恢复。
10. **AI 投放器**：自动找最佳落点（哪里不会立刻 game over）。**提示**：简单做法是"看哪一列最低就投哪一列"；复杂做法是"模拟投下后是否触发合成"。
11. **关卡模式**：限定水果投放池（关卡 1 只能投樱桃和草莓）。**提示**：改 `GameManager.pick_spawn_id`，或加一个 `current_pool: Array[StringName]`。

### 🌟 扩展（学完后）

12. **加入音效**：用 `AudioStreamPlayer` 节点，加 `.ogg` 资源。
13. **加入主题切换**：在 `[debug]` 加 4 个 `Color` 常量（背景、容器、危险线、字体），写一个 `ThemeManager` 资源类。
14. **接入手柄震动**：在 `ScreenShake` 加 `Input.start_joy_vibration`。

---

## 5. 进一步阅读

按推荐顺序：

1. **Godot 官方文档**：[docs.godotengine.org](https://docs.godotengine.org/) — 看 "Your first 2D game" 教程，1-2 小时
2. **GDScript 风格指南**：[Godot Style Guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html) — 5 分钟
3. **信号最佳实践**：[Godot Signals](https://docs.godotengine.org/en/stable/getting_started/scripting/gdscript/gdscript_basics.html#signals) — 10 分钟
4. **本项目 DESIGN.md**：再读一遍 §5 核心系统，现在有上下文了能看懂
5. **CLAUDE.md**：包含踩过的 8 个坑，每次新需求前扫一眼

---

## 6. 调试技巧速查

| 现象 | 工具 |
|---|---|
| 看碰撞体 | **F3** 开启 `debug_collisions_hint` |
| 看物理层冲突 | F3 面板会显示每层颜色 |
| 暂停时看状态 | F3 面板右上角 |
| 帧率掉 | F3 面板看 FPS |
| 节点找不到 | `print(get_tree().get_nodes_in_group(&"xxx"))` 查组 |
| 信号没触发 | 在 `connect` 后 `print("connected")`，在 `emit` 后 `print("emitted")` |
| 资源路径错 | `print(ResourceLoader.exists("res://..."))` 查存在性 |
| 物理卡死 | 关 gravity 或设 `freeze = true` 看是哪一侧卡 |
| 打字错误 | GDScript 是**强类型**的，编辑器会标红 —— **看右下角错误面板** |

---

## 7. 命名 / 文件组织约定

本项目里你会看到这些习惯，新代码请保持一致：

| 场景 | 约定 |
|---|---|
| 私有成员 | 下划线前缀：`_data`, `_can_merge_with()` |
| 信号 | 过去时态：`score_changed`, `game_over`, `fruit_spawned` |
| 导出给 Inspector | 用 `@export`，**不要**用 `public` |
| 常量 | 全大写下划线：`SAVE_PATH`, `SPAWN_POOL_SIZE` |
| 布尔读访问 | 用 getter 函数 `is_max_tier()`，不要 `data.is_max_tier_field` |
| `.gd` 顺序 | `class_name` → `extends` → 文档注释 → signal → enum → const → export → var → @onready → func |
| `.tscn` 节点命名 | 帕斯卡命名法：`Spawner`, `MergeEffect`，子节点用描述性名字：`LeftWall`, `DangerShape` |
| 缩进 | **Tab**（GDScript 标准），不是空格 |
| 一行最长 | 100 字符（软约束） |
