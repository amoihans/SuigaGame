extends Node2D

## Main game scene controller. Owns the [Spawner], [PlayArea], and the
## fruit [Node2D] root; routes signals to the [GameManager].

const FRUIT_SCENE := preload("res://scenes/Fruit.tscn")
const MERGE_EFFECT_SCENE := preload("res://scenes/effects/MergeEffect.tscn")

@onready var _fruits_root: Node2D = $FruitsRoot
@onready var _effects_root: Node2D = $EffectsRoot
@onready var _spawner: Spawner = $Spawner
@onready var _container: PlayArea = $Container
@onready var _hud: Control = $UI/HUD
@onready var _pause_menu: Control = $UI/PauseMenu
@onready var _game_over: Control = $UI/GameOverScreen

func _ready() -> void:
	GameManager.game_started.connect(_on_game_started)
	GameManager.game_over.connect(_on_game_over)
	GameManager.game_paused.connect(_on_game_paused)
	_spawner.dropped.connect(_on_fruit_dropped)
	_container.danger_triggered.connect(_on_danger_triggered)
	# Auto-start the first round so the project boots into a playable state.
	GameManager.start_game()
	# Hide the pause / game-over overlays.
	_pause_menu.hide()
	_game_over.hide()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("drop_fruit"):
		if _spawner.try_drop():
			get_viewport().set_input_as_handled()

# --- public ----------------------------------------------------------------

func spawn_fruit_at(fruit_id: StringName, pos: Vector2) -> Fruit:
	var fruit: Fruit = FRUIT_SCENE.instantiate()
	fruit.fruit_id = fruit_id
	fruit.position = pos
	_fruits_root.add_child(fruit)
	return fruit

func spawn_merge_effect(pos: Vector2, radius: float, big: bool = false) -> void:
	if MERGE_EFFECT_SCENE == null:
		return
	var fx := MERGE_EFFECT_SCENE.instantiate()
	fx.position = pos
	fx.setup(radius, big)
	_effects_root.add_child(fx)

# --- handlers --------------------------------------------------------------

func _on_game_started() -> void:
	_clear_world()
	_container.reset()
	_spawner.set_input_enabled(true)
	_pause_menu.hide()
	_game_over.hide()

func _on_game_over(_won: bool) -> void:
	_spawner.set_input_enabled(false)
	# Brief delay so the player can see the offending fruit before the panel covers it.
	await get_tree().create_timer(0.5, true, false, true).timeout
	_game_over.show()
	_game_over.set_final(GameManager.score, GameManager.high_score)

func _on_game_paused(is_paused: bool) -> void:
	_spawner.set_input_enabled(not is_paused)
	_pause_menu.set_visible(is_paused)

func _on_fruit_dropped(fruit_id: StringName) -> void:
	spawn_fruit_at(fruit_id, _spawner.global_position)

func _on_danger_triggered() -> void:
	# The container already called end_game; nothing else to do here.
	pass

func _clear_world() -> void:
	for child in _fruits_root.get_children():
		child.queue_free()
	for child in _effects_root.get_children():
		child.queue_free()
