# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Godot 4.4+ clone of 《合成大西瓜》(Suika Game). Fruit physics + 11-tier merge chain, SVG-sourced art. Full design lives in `DESIGN.md`; player-facing docs in `README.md`.

## Build & run

```bash
# Generate / regenerate PNG textures from SVG (run after editing any .svg in assets/source/).
# Backends tried in order: resvg-py (preferred, no system deps) → cairosvg → svglib.
pip install -r tools/requirements.txt
python tools/convert_svg.py                # full build
python tools/convert_svg.py --only fruits  # just fruit textures
python tools/convert_svg.py --clean        # wipe assets/textures first

# Open in Godot 4.4+ and press F5. No CLI / no headless run is wired up.
```

There is no formal test suite and no linter step — `python tools/convert_svg.py` is the only non-editor build action. The `F3` in-game toggle (see `scenes/DebugOverlay.tscn`) shows collision shapes plus a status panel.

## Architecture at a glance

### Data flow
- `GameManager` (Autoload) holds the `FRUIT_CHAIN` constant — 11 `Dictionary` entries `{id, name, radius, next}` in `scripts/GameManager.gd`. Single source of truth for tier order / sizes.
- On `_ready` it builds a `Dictionary[StringName, FruitData]` from those rows plus textures loaded at `res://assets/textures/fruits/<id>@2x.png`.
- Gameplay code never branches on a fruit's radius; it always looks up the next tier via `GameManager.get_next_fruit_data(data)`.

### Scene tree (`scenes/Main.tscn`)
```
Main (Node2D, GameWorld.gd)
├── Background, DangerLine (decoration)
├── Container (PlayArea.tscn)        ← walls + danger-zone Area2D
├── FruitsRoot                       ← all spawned/merged fruits live here
├── EffectsRoot                      ← all MergeEffect instances live here
├── Spawner (Spawner.tscn)           ← preview + drop indicator
├── UI (CanvasLayer)
│   ├── HUD / PauseMenu / GameOverScreen
└── DebugOverlay (CanvasLayer)       ← F3 toggle; sets debug_collisions_hint
└── Camera2D (in group "main_camera") ← ScreenShake autoload finds it by group
```

Autoloads (in `project.godot`): `GameManager` (state + score + persistence), `ScreenShake` (camera shake service).

### Merge flow (the hard part)
1. `Fruit` is a `RigidBody2D` with a child `Area2D` (merge trigger). Both signals (`area_entered`, `body_entered`) feed `_check_merge_partner()` which returns `Fruit | null`.
2. `_request_merge()` flips `_merging = true` on **both** fruits **before** anything else, so the reciprocal signal bails out (see "Type-narrowing pattern" below).
3. Score is awarded **before** the early return for the watermelon+watermelon win case — otherwise the player gets 0 points for a win.
4. The new fruit is spawned at the midpoint via `GameWorld.spawn_fruit_at()`; both old fruits then `queue_free()`.

### Collision layers
- Layer 1 = `fruit` (RigidBody2D + Area2D trigger)
- Layer 2 = `wall` (StaticBody2D walls)
- Layer 3 = `danger_zone` (Area2D at the top)
Fruits have `collision_mask = 3` (collide with fruit + wall). Defined in `project.godot → [layer_names]`.

## Critical patterns / traps

### 1. Never mutate SubResource shape properties at runtime
`Fruit.tscn` declares a `SubResource("CircleShape2D_body")`. Every `instantiate()` shares that one `CircleShape2D` object. Setting `_shape.shape.radius = X` on instance A mutates the same object used by all other instances — last-spawned wins. **Always do**:
```gdscript
var body_shape := CircleShape2D.new()
body_shape.radius = _data.radius
_shape.shape = body_shape   # assign new instance, don't mutate
```
`PlayArea.tscn`'s `RectangleShape2D` walls are safe because nothing mutates them at runtime.

### 2. `class_name` shadows Godot natives
`Container`, `Control`, `Panel`, `Button`, `Label`, `Timer`, `Node2D`, `Sprite2D`, `RigidBody2D`, `Area2D` — all are built-in. Using any as a `class_name` gives `Class "X" hides a native class`. We hit this with `Container` → renamed to `PlayArea`. Full list: open Godot's class browser, anything in `Object → Node → ...` is reserved.

### 3. `@onready` vars are not ready in `setup()`-style methods
If callers invoke a public `setup()` before `add_child()`, `@onready var x: T = $X` is still null. The pattern used in `MergeEffect.gd`: store config in plain `var _cfg_*` fields from `setup()`, apply them in `_ready()`. The actual play is `call_deferred("play")` so the caller's `add_child` can finish first.

### 4. GDScript Dictionary literals ≠ Python tuples
`{"id": &"cherry", "name": "樱桃", "radius": 22.0}` is correct. `{"id": &"cherry", "樱桃", 22.0}` is the bug that produced "Expected ':' after dictionary key" — every value after the first must be a `key: value` pair, not a bare value.

### 5. Static type narrowing pattern
`_can_merge_with(other_node: Node) -> bool` is **not** enough on its own: callers still pass `Node` to `_request_merge(other: Fruit)` and the static checker rejects it. Use the "search returning the typed result" pattern:
```gdscript
func _check_merge_partner(other_node: Node) -> Fruit:
    if not (other_node is Fruit): return null
    # ...more guards...
    return other_node as Fruit

# Caller:
var other := _check_merge_partner(area)
if other != null:
    _request_merge(other)   # now statically Fruit, no cast needed
```

### 6. Property setters must guard against recursion
`score` and `high_score` in `GameManager` are declared with `set(value):` blocks. Inside the `score` setter, `high_score = score` triggers the `high_score` setter. If both setters emit signals / call `_save_high_score()`, you can get double-saves or infinite recursion. Pattern: clamp + early-return on no-op, then assign the backing field directly (`score = clamped`) inside the setter, not `self.score = clamped`.

### 7. `process_mode` for autoloads and pause
Autoloads default to `PROCESS_MODE_PAUSABLE`. If the autoload needs to keep running while the game is paused (e.g. `GameManager` to handle ESC and toggle pause), set `process_mode = Node.PROCESS_MODE_ALWAYS` in `_ready`. UI overlays (PauseMenu, HUD) do the same so their buttons keep working. The `Spawner` toggles its own `process_mode` via `set_input_enabled()`.

### 8. Pause-during-effect trap
`GameWorld._on_game_over()` does `await get_tree().create_timer(0.5, true, false, true).timeout` — note the 4th arg `ignore_time_scale = true` and the explicit `process_always = true`. Without those, the Game Over panel never appears when the game ends because the tree is paused. See `SceneTree.create_timer` signature in Godot docs.

## File-system gotchas (Windows)

- Windows file locks on `.tscn` files mean `mv`/`rm` from the editor can fail with `Device or resource busy`. **Close Godot first**, then rename on disk.
- After renaming a file that other scenes reference, every `ext_resource` line in those scenes needs updating — there's no auto-redirect. (Hit this with `Container.tscn` → `PlayArea.tscn`.)
- Renamed files also need their `*.gd.uid` sibling deleted, or Godot will keep loading under the old UID.

## Project conventions

- 9:16 portrait (`540 × 960`) with `window/stretch/mode = "canvas_items"`.
- All fruit SVGs use `viewBox="0 0 100 100"`; UI SVGs use `viewBox="0 0 540 960"`; effects use `128x128` / `32x32`.
- The PNG sizes are chosen so `@2x` matches the runtime viewport — Godot loads `assets/textures/fruits/<id>@2x.png`.
- Chinese strings in UI labels (e.g. `"下一颗:"`, `"游戏结束"`) are intentional; this is a Chinese-language game.

## Where to look when…

| Symptom | Open |
|---|---|
| "Class X hides a native class" | The file declaring `class_name X`. Rename. |
| "Could not find type X in the current scope" | Did the file's `class_name` actually get rewritten? `Read` first, then `Edit`. |
| "Expected ':' after dictionary key" | A dict literal with bare values after a key:value pair. |
| Fruits all share one size | Mutating shared `SubResource` shape. See "Critical patterns #1". |
| Merge only fires one way | `_merging` flag not set on `other` before the reciprocal signal. |
| Pause overlay won't appear | Autoload / UI `process_mode` not set to `PROCESS_MODE_ALWAYS`. |
| Collision shapes wrong color | `[debug] shapes/collision/shape_color` in `project.godot`. |
| New collision shapes invisible | Press **F3** in-game to enable `debug_collisions_hint`. |
