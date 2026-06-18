# 合成西瓜 / Suika Game Clone — 设计文档

> 目标：用 **Godot 4.4** 复刻《合成大西瓜》(Suika Game) 核心玩法，
> 资源使用 **SVG 源文件 + 构建脚本转 PNG** 的工程化方案，
> 美术采用 Q 版可爱风格，9:16 竖屏原生体验。

---

## 1. 玩法核心

| 维度 | 设计 |
| --- | --- |
| 玩法 | 物理掉落 + 同类合成；两枚相邻同种水果碰撞后合成下一级并累分 |
| 等级数 | 11 级（樱桃 → 草莓 → 葡萄 → 橘子 → 柿子 → 苹果 → 梨 → 桃子 → 菠萝 → 哈密瓜 → 西瓜） |
| 投放池 | 玩家只能投出最小 5 级（樱桃 / 草莓 / 葡萄 / 橘子 / 柿子），其他等级只能由合成产生 |
| 容器 | 顶部开口的圆角矩形，底部 + 左/右内壁为 StaticBody2D |
| 危险线 | 容器顶部向下约 200 px 的横线，水果在危险线上方持续停留 ≥ 2 秒 → Game Over |
| 分数 | 第 N 级水果合成时奖励 `N × 10` 分；合成西瓜额外 + 1000 分 |
| 最高分 | 持久化到 `user://high_score.save` |
| 物理 | Godot Physics 2D，重力 980；RigidBody2D 圆形碰撞；线性阻尼 0.5（提供黏滞感） |

---

## 2. 水果链 (FruitChain)

| 等级 | id | 名称 | 半径(px) | 颜色 (主) | 颜色 (辅) | 表情 |
| ---: | --- | --- | ---: | --- | --- | --- |
| 0 | cherry | 樱桃 | 22 | #E53935 | #2E7D32 | 圆形带叶 |
| 1 | strawberry | 草莓 | 32 | #EC407A | #43A047 | 锥形带籽 |
| 2 | grape | 葡萄 | 42 | #7B1FA2 | #6A1B9A | 串状 |
| 3 | orange | 橘子 | 54 | #FB8C00 | #FFB300 | 圆 + 叶片 |
| 4 | persimmon | 柿子 | 66 | #EF6C00 | #8D6E63 | 扁圆 + 蒂 |
| 5 | apple | 苹果 | 80 | #E53935 | #4CAF50 | 圆 + 凹陷 + 叶 |
| 6 | pear | 梨 | 96 | #C0CA33 | #558B2F | 葫芦形 |
| 7 | peach | 桃子 | 114 | #FFAB91 | #D81B60 | 桃形 + 沟 |
| 8 | pineapple | 菠萝 | 134 | #FFB300 | #558B2F | 椭圆 + 网格 + 叶冠 |
| 9 | melon | 哈密瓜 | 156 | #66BB6A | #F1F8E9 | 椭圆 + 纵向纹 |
| 10 | watermelon | 西瓜 | 180 | #2E7D32 | #E53935 | 圆 + 黑色条纹 |

> 半径序列遵循接近 ∛2 增长（面积翻倍），保证物理上“恰好能容纳两个上一层并允许一个同层”，与原作手感一致。

---

## 3. 工程结构

```
watermelon/
├── project.godot                # Godot 4.4 配置（含 Autoload）
├── icon.svg                     # 项目图标
├── DESIGN.md                    # 本文档
├── README.md                    # 使用说明
├── default_env.tres             # 默认环境
│
├── assets/
│   ├── source/                  # ① SVG 源文件（设计师唯一维护的目录）
│   │   ├── fruits/              #    11 个水果 SVG
│   │   ├── ui/                  #    container / background / danger_line / drop_indicator
│   │   └── effects/             #    particle / flash
│   └── textures/                # ② 构建产物（运行游戏实际加载）
│       ├── fruits/              #    11 个 PNG
│       └── ui/                  #    UI PNG
│
├── tools/
│   └── convert_svg.py           # SVG→PNG 批量转换脚本（cairosvg / Pillow 降级）
│
├── scripts/
│   ├── GameManager.gd           # Autoload：状态机 + 分数 + 最高分
│   ├── ScreenShake.gd           # Autoload：相机震动服务
│   ├── FruitData.gd             # Resource：单种水果的可配置数据
│   ├── Fruit.gd                 # RigidBody2D 实体 + 合成逻辑
│   ├── Spawner.gd               # 投放器：跟随输入、显示下一颗
│   ├── Container.gd             # 容器墙 + 危险线检测
│   ├── GameWorld.gd             # 主游戏场景脚本：绑定以上节点
│   ├── ui/
│   │   ├── HUD.gd               # 分数 + 下一颗预览
│   │   ├── PauseMenu.gd         # 暂停面板
│   │   └── GameOverScreen.gd    # 结算面板
│   └── effects/
│       ├── MergeEffect.gd       # 合成闪光 + 缩放 + 粒子
│       └── ParticleBurst.gd     # 单次粒子爆炸
│
├── resources/fruits/            # 11 个 FruitData.tres（数据驱动）
│
└── scenes/
    ├── Main.tscn                # 主游戏场景根
    ├── Fruit.tscn               # 单个水果可复用场景
    ├── Container.tscn           # 容器 + 墙 + 危险线
    ├── ui/{HUD,PauseMenu,GameOverScreen}.tscn
    └── effects/MergeEffect.tscn
```

### 数据驱动
- 每种水果是 `FruitData` Resource，包含 `id / display_name / radius / mass / texture / score_value / next_id`。
- `FruitData` 列表以常量 `FRUIT_CHAIN` 形式存在 `GameManager.gd`，运行期按 id 索引。
- 新增/调整水果 = 改 `assets/source` 中的 SVG + 改 `FRUIT_CHAIN` 数组中对应条目的半径/分数，零代码耦合。

---

## 4. SVG 资源管线

### 4.1 约定
- **唯一真相**：所有视觉资源在 `assets/source/**/*.svg`；`assets/textures` 是构建产物，可加入 `.gitignore`。
- **命名**：`assets/source/fruits/cherry.svg` → `assets/textures/fruits/cherry.png@2x.png`（导出多倍率）。
- **画布**：所有水果 SVG 使用 `viewBox="0 0 1 1"`，运行时用 `scale = 2 * radius_px` 渲染（GDScript 端）。
- **背景/容器**：`viewBox="0 0 540 960"`，与游戏窗口一致。

### 4.2 构建脚本 `tools/convert_svg.py`
- 依赖：`cairosvg`（首选）或 `Pillow + svglib`（降级）；均通过 `pip install -r tools/requirements.txt` 安装。
- 行为：
  1. 扫描 `assets/source/**/*.svg`。
  2. 对每张 SVG：解析 viewBox，按预设倍率（@1x/@2x/@3x）光栅化为 PNG。
  3. 写入 `assets/textures/...`，对已存在且 mtime 较新的 PNG 跳过。
  4. 输出报告（成功 / 失败 / 跳过数量）。
- 使用：
  ```bash
  python tools/convert_svg.py            # 全部转
  python tools/convert_svg.py --only fruits   # 仅某子目录
  python tools/convert_svg.py --clean   # 清空 textures 后再转
  ```
- 集成到 Godot：在 *Project → Project Settings → Editor → Build* 中可挂命令（可选），手动运行亦可。

### 4.3 为什么不在运行时解析 SVG
- Godot 4.4 的 `SVGTexture` 仍不完整且对渐变 / 滤镜兼容性差；
- 物理游戏对性能敏感，PNG 经 GPU 采样开销可忽略；
- SVG 仍为“唯一真相源”，方便设计师迭代 / 出图 / 多端分享。

---

## 5. 核心系统

### 5.1 状态机（`GameManager`）
- 状态：`MENU → PLAYING ⇄ PAUSED → GAME_OVER`。
- 信号：`game_started / game_paused(t) / game_over(won) / score_changed(v) / high_score_changed(v)`。
- 暂停时 `get_tree().paused = true`，让物理和动画整体冻结；UI 自身 `process_mode = ALWAYS` 以便响应。

### 5.2 投放器 `Spawner`
- 节点：Node2D + 子节点 Sprite2D（预览当前水果）+ Line2D（垂直指示线）。
- 输入：触屏 / 鼠标移动到 X 位置 → spawner.x 跟随；松开 / 鼠标点击 → 投出 RigidBody2D。
- 节流：相邻两次投放间隔 0.5s；Game Over 期间禁用。

### 5.3 水果实体 `Fruit`（RigidBody2D）
- 形状：`CircleShape2D`，半径取自 `FruitData.radius`。
- 物理参数：`mass = radius² × 0.01`（与面积线性），`linear_damp = 0.5`，`angular_damp = 0.8`。
- 合成检测：`area_entered`（Area2D 子节点）匹配同 `fruit_id` 水果：
  - 防双触发：合并触发后立即 `set_deferred("monitoring", false)`。
  - 在两水果中点生成下一级；删除两旧实体。
  - 触发 `MergeEffect` + `ScreenShake` + `GameManager.add_score()`。
- 冻结：暂停时通过 `process_mode = INHERIT` 自然冻结。

### 5.4 容器与危险线 `Container`
- 墙：四个 `StaticBody2D`（底 / 左 / 右 / 顶部装饰线碰撞）。
- 危险线：`Area2D` 覆盖顶部区域；监控进入并停留的水果。
- 计时器：每帧累加在危险线内的水果接触时长，达到 2.0s → `GameManager.end_game(false)`。
- Game Over 后所有 RigidBody2D 停止 `set_deferred("freeze", true)`，让画面静止在最后一刻。

### 5.5 合成特效 `MergeEffect`
- 节点：`Sprite2D`（白圆）+ `AnimationPlayer`。
- 动画：0.18s scale 0.4→1.4 + modulate.a 1→0；同时实例化 `ParticleBurst`。
- 西瓜合成（level 10 → 不再合成 → Game Over 但 victory）：放大版闪光 + 屏幕震动 0.6 强度。

### 5.6 屏幕震动 `ScreenShake`（Autoload）
- 公开 `request_shake(intensity: float, duration: float)`。
- 内部对当前 `Camera2D` 做随机偏移（每帧从衰减系数乘 intensity）。

### 5.7 输入
- `move_spawner` 动作：鼠标 X（自动）/ A、D、←/→。
- `drop_fruit` 动作：鼠标点击 / 触屏 / Space。
- `pause` 动作：ESC / P / 安卓返回键。
- `restart` 动作：R / 重新开始按钮。

### 5.8 持久化
- `user://high_score.save`：4 字节 int（`store_32`）；启动时读取，结束游戏时若超过则更新。

---

## 6. UI

- **HUD**（常驻）：顶部居中分数大字 + 小字最高分；右上角暂停按钮；顶部下方显示“下一颗”水果缩略图与垂直落点指示线。
- **PauseMenu**：半透明黑遮罩 + 继续 / 重新开始 / 返回标题按钮。
- **GameOverScreen**：滑入面板 + 分数 / 最高分 / “再来一局” / “返回标题”。
- 全部 UI 用 `Control` + `TextureRect`（图标）+ `Label`（文字）实现，主题用 Godot 4 的 `Theme` 资源统一字体和颜色。

---

## 7. 美术风格（Q 版可爱）

- 圆头造型 + 简化高光（一个白色椭圆 highlight）。
- 标配表情：黑色椭圆眼睛 + 粉色腮红 + 简单曲线嘴；所有水果共享同一套表情组件，只换颜色与形状。
- 容器：圆角矩形 + 浅木色描边 + 顶部抛光线。
- 背景：奶白色 `#FFF8E1` → 浅米色 `#FFECB3` 顶部到底部渐变 + 几个零散小爱心 / 圆点装饰。
- 全部以 SVG 路径实现，线宽 4–6，圆角 `stroke-linejoin="round"`。

---

## 8. 性能 & 质量

- 水果对象池：得分奖励 / 高频合成场景下不重复 instantiate，禁用时回池。
- 物理层：所有水果放 `physics_layer = 1`，碰撞矩阵仅“fruit ↔ fruit / fruit ↔ wall”。
- 调试：在 debug build 顶部画 FPS 与水果数量；release 隐藏。
- 单元测试（GUT 或 Godot Test）：`test_fruit_data.gd` 验证 11 级、合成后等级不越界、watermelon 不再合成。

---

## 9. 实施步骤（推荐顺序）

1. **骨架**：创建 `project.godot`、Autoload 占位、空白 `Main.tscn` 能运行。
2. **资源**：先画 11 个水果 SVG + 容器/背景/危险线，写 `convert_svg.py` 生成 PNG。
3. **数据**：`FruitData` 资源类 + 11 个 `.tres`。
4. **物理最小可玩**：投球 → 落地 → 合成（无 UI 无特效）。
5. **状态机 & 暂停 & 最高分**：`GameManager` + `ConfigFile` 存档。
6. **HUD & 输入**：分数 / 下一颗 / 暂停按钮。
7. **特效**：MergeEffect + ParticleBurst + ScreenShake。
8. **Game Over & 重开**：危险线计时 + 结算面板。
9. **打磨**：字体、音效（可选后续接入）、动画曲线、图标。

---

## 10. 验证 / 验收

- **启动**：双击 `project.godot` 打开 Godot 编辑器，F5 运行，竖屏窗口正常出现主菜单。
- **核心循环**：连续投两颗樱桃 → 合成草莓 → 分数 +10。
- **失败**：把容器堆到危险线以上 → 2 秒后弹出 Game Over 面板。
- **暂停**：按 ESC → 画面冻结，弹出菜单 → 继续后无缝恢复。
- **存档**：关闭重开后最高分仍存在。
- **资产**：删除 `textures/` 后运行 `python tools/convert_svg.py` 应能完整重建。

---

## 11. 后续可扩展（不在本次实现范围）

- 在线排行榜（HTTP）
- 撤销 / 重投道具
- 季节主题（万圣节 / 春节）SVG 皮肤包
- AI 自动合成提示
- 关卡模式（限定投放池）
