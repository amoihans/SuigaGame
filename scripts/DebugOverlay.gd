extends CanvasLayer

## Debug overlay: toggles collision-shape visibility, shows FPS, fruit count,
## spawner position, mouse position, and current game state.
##
## Attach to the Main scene. Press F3 to toggle the entire overlay (including
## the collision-shape drawing). Collision shapes use Godot's built-in debug
## renderer — they appear in the running game, not in the editor viewport.

const TOGGLE_KEY := KEY_F3

@onready var _panel: PanelContainer = $Panel
@onready var _label: Label = $Panel/Margin/Label

var _enabled: bool = true
var _toggle_latched: bool = false
var _update_acc: float = 0.0
const UPDATE_INTERVAL: float = 0.1  # 10 Hz is plenty for a debug readout

# Cached node references resolved lazily — keeps the overlay working even
# if some nodes are missing or Main has been reloaded.
var _world: Node
var _spawner: Node2D
var _fruits_root: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100  # draw on top of the game + UI canvas layers
	_resolve_refs()
	_apply_visibility()

func _process(delta: float) -> void:
	# F3 toggles — simple edge detection on the key state.
	if Input.is_key_pressed(TOGGLE_KEY):
		if not _toggle_latched:
			_toggle_latched = true
			_enabled = not _enabled
			_apply_visibility()
	else:
		_toggle_latched = false

	if not _enabled:
		return

	_update_acc += delta
	if _update_acc < UPDATE_INTERVAL:
		return
	_update_acc = 0.0
	_refresh_text()

func _apply_visibility() -> void:
	_panel.visible = _enabled
	# Engine-level hint that draws all PhysicsBody2D / Area2D shapes.
	get_tree().debug_collisions_hint = _enabled

func _resolve_refs() -> void:
	_world = get_tree().current_scene
	if _world:
		_spawner = _world.get_node_or_null("Spawner")
		_fruits_root = _world.get_node_or_null("FruitsRoot")

func _refresh_text() -> void:
	if _world == null or not is_instance_valid(_world):
		_resolve_refs()

	var fps: float = Engine.get_frames_per_second()
	var state_name: String = _state_name()
	var fruit_count: int = 0
	if _fruits_root:
		fruit_count = _fruits_root.get_child_count()

	var spawner_x: String = "n/a"
	if _spawner:
		spawner_x = "%.0f" % _spawner.global_position.x
	var mouse: Vector2 = get_viewport().get_mouse_position()

	_label.text = "F3 切换  |  FPS: %.0f\n状态: %s  分数: %d  最高: %d\n水果数: %d\n投放器X: %s  鼠标: (%.0f, %.0f)" % [
		fps, state_name, GameManager.score, GameManager.high_score, fruit_count, spawner_x, mouse.x, mouse.y,
	]

func _state_name() -> String:
	match GameManager.state:
		GameManager.GameState.MENU: return "MENU"
		GameManager.GameState.PLAYING: return "PLAYING"
		GameManager.GameState.PAUSED: return "PAUSED"
		GameManager.GameState.GAME_OVER: return "GAME_OVER"
	return "?"
