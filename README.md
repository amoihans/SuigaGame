# 合成西瓜 (Watermelon) — Godot 4 Clone

复刻《合成大西瓜》(Suika Game) 的 Godot 4.4 实现，Q 版可爱美术 + SVG 源文件驱动。

> 详细设计请见 [`DESIGN.md`](./DESIGN.md)。

## 项目结构

```
watermelon/
├── project.godot            # Godot 项目配置
├── DESIGN.md                # 完整设计文档
├── assets/
│   ├── source/              # SVG 源文件（设计师唯一维护）
│   └── textures/            # PNG（构建产物，git 忽略）
├── tools/convert_svg.py     # SVG → PNG 转换脚本
├── scripts/                 # GDScript 模块
├── resources/fruits/        # 11 个 FruitData.tres
└── scenes/                  # .tscn 场景文件
```

## 快速开始

1. **生成贴图**（首次或修改 SVG 后）：
   ```bash
   pip install -r tools/requirements.txt
   python tools/convert_svg.py
   ```
2. **打开 Godot 编辑器** → 导入 `project.godot` → F5 运行。

## 常用脚本

```bash
python tools/convert_svg.py               # 全量转
python tools/convert_svg.py --only fruits # 仅水果
python tools/convert_svg.py --clean       # 清空 textures
```

## 操作

| 设备 | 移动投放器 | 投放 | 暂停 | 重开 |
| --- | --- | --- | --- | --- |
| 鼠标 / 触屏 | 移动光标 | 单击 / 点击 | — | — |
| 键盘 | A/D 或 ←/→ | Space | ESC / P | R |

## 技术选型

- **Godot 4.4** Forward+ 渲染
- **Godot Physics 2D** RigidBody2D
- **Autoload 单例**：`GameManager`（状态机+分数）、`ScreenShake`（相机震动）
- **数据驱动**：`FruitData` 资源 + `.tres`，新增水果零代码耦合
- **资源管线**：SVG 源 → Python 脚本 → PNG（`@1x`/`@2x`/`@3x`）
