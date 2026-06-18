class_name Spawner
extends Node2D

## The dropper at the top of the screen.
##
## Holds a preview [Sprite2D] of the next fruit to drop, plus a [Line2D]
## indicator showing the vertical drop path. Tracks the input X (mouse or
## keyboard) and emits [signal dropped] when the player confirms.

signal dropped(fruit_id: StringName)

const MIN_X: float = 80.0
const MAX_X: float = 460.0
const Y: float = 110.0
const DROP_COOLDOWN: float = 0.5

@export var input_enabled: bool = true

var _current_id: StringName = &"cherry"
var _next_id: StringName = &"cherry"
var _cooldown_left: float = 0.0

@onready var _preview: Sprite2D = $Preview
@onready var _indicator: Line2D = $Indicator
@onready var _next_preview: Sprite2D = $NextPreview
@onready var _next_label: Label = $NextLabel

func _ready() -> void:
	_pick_initial_ids()
	_refresh_visuals()
	_indicator.clear_points()
	_indicator.add_point(Vector2(0, 0))
	_indicator.add_point(Vector2(0, 600))

func _process(delta: float) -> void:
	if not input_enabled:
		return
	if _cooldown_left > 0.0:
		_cooldown_left -= delta
	_update_x_from_input()
	_refresh_indicator()

func try_drop() -> bool:
	if not input_enabled:
		return false
	if _cooldown_left > 0.0:
		return false
	if GameManager.state != GameManager.GameState.PLAYING:
		return false
	_cooldown_left = DROP_COOLDOWN
	dropped.emit(_current_id)
	# Roll to next.
	_current_id = _next_id
	_pick_next()
	_refresh_visuals()
	return true

func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled
	visible = enabled
	process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED

# --- internal --------------------------------------------------------------

func _pick_initial_ids() -> void:
	_current_id = GameManager.pick_spawn_id()
	_pick_next()

func _pick_next() -> void:
	_next_id = GameManager.pick_spawn_id()

func _refresh_visuals() -> void:
	var data: FruitData = GameManager.get_fruit_data(_current_id)
	if data and data.texture:
		_preview.texture = data.texture
		var s: float = (data.radius * 2.0) / float(data.texture.get_width())
		_preview.scale = Vector2.ONE * s
	var next_data: FruitData = GameManager.get_fruit_data(_next_id)
	if next_data and next_data.texture:
		_next_preview.texture = next_data.texture
		var s2: float = (next_data.radius * 2.0) / float(next_data.texture.get_width())
		_next_preview.scale = Vector2.ONE * s2
	if _next_label:
		_next_label.text = "下一颗: " + String(_next_id)

func _update_x_from_input() -> void:
	var new_x: float = global_position.x
	# Mouse: always follow the cursor while it's inside the viewport.
	var mouse_pos: Vector2 = get_global_mouse_position()
	var vp_size: Vector2 = get_viewport_rect().size
	if mouse_pos.x >= 0 and mouse_pos.x <= vp_size.x and mouse_pos.y >= 0 and mouse_pos.y <= vp_size.y:
		new_x = mouse_pos.x
	# Keyboard fallback (also useful when the cursor leaves the window).
	var dir: float = Input.get_axis("ui_left", "ui_right")
	if absf(dir) > 0.05:
		new_x += dir * 600.0 * get_process_delta_time()
	new_x = clampf(new_x, MIN_X, MAX_X)
	global_position = Vector2(new_x, Y)

func _refresh_indicator() -> void:
	# The Line2D is a child of this node, so it follows automatically; nothing to
	# do here. Method kept for symmetry with the input flow.
	pass
