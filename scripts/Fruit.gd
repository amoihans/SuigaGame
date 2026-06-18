class_name Fruit
extends RigidBody2D

## A single fruit in the world: physics + merge detection.
##
## On contact with another fruit of the same [member fruit_id]:
## 1. Asks the [GameManager] for the next-tier [FruitData].
## 2. Awards score (before any early return so watermelon+watermelon pays out).
## 3. Spawns a [MergeEffect] and shakes the camera.
## 4. Spawns the new-tier fruit at the midpoint, then queues both old fruits.

signal about_to_merge(fruit: Fruit)

@export var fruit_id: StringName = &"cherry"

var _data: FruitData
var _has_merged: bool = false
var _merging: bool = false
var _merge_cd_until_ms: int = 0  # ignore contacts within this many ms after spawn

@onready var _sprite: Sprite2D = $Sprite
@onready var _shape: CollisionShape2D = $CollisionShape2D
@onready var _trigger: Area2D = $MergeTrigger
@onready var _trigger_shape: CollisionShape2D = $MergeTrigger/TriggerShape

func _ready() -> void:
	_data = GameManager.get_fruit_data(fruit_id)
	assert(_data != null, "Unknown fruit_id: %s" % fruit_id)

	# IMPORTANT: assign a *new* CircleShape2D to this instance rather than
	# mutating the shared SubResource from Fruit.tscn — otherwise every Fruit
	# would share one shape and the last-spawned fruit's radius would override
	# all earlier fruits.
	var body_shape := CircleShape2D.new()
	body_shape.radius = _data.radius
	_shape.shape = body_shape

	var trigger_shape := CircleShape2D.new()
	trigger_shape.radius = _data.radius * 0.92
	_trigger_shape.shape = trigger_shape

	# Visual scale is independent (Sprite2D doesn't share subresources).
	if _data.texture:
		_sprite.texture = _data.texture
		_sprite.scale = Vector2.ONE * (_data.radius * 2.0) / float(_data.texture.get_width())

	mass = _data.get_mass()
	# Suika-style tuning: lots of damping so the pile settles instead of jittering.
	linear_damp = 0.6
	angular_damp = 1.2
	gravity_scale = 1.0

	# Listen for both Area2D overlap (precise) and RigidBody2D contact (fallback).
	_trigger.area_entered.connect(_on_area_entered)
	contact_monitor = true
	max_contacts_reported = 8
	body_entered.connect(_on_body_entered)

	# Brief grace period so newly-spawned fruits don't immediately merge on
	# touching the spawner or a stacked fruit.
	_merge_cd_until_ms = Time.get_ticks_msec() + 250

func _on_area_entered(area: Area2D) -> void:
	var other := _check_merge_partner(area)
	if other != null:
		_request_merge(other)

func _on_body_entered(body: Node) -> void:
	# Fallback path for cases where the trigger area didn't quite touch.
	var other := _check_merge_partner(body)
	if other != null:
		_request_merge(other)

## Returns the other fruit if a merge is allowed, otherwise [code]null[/code].
## The returned [Fruit] is guaranteed to be non-null and merge-safe when used
## as the argument to [method _request_merge].
func _check_merge_partner(other_node: Node) -> Fruit:
	if _has_merged or _merging:
		return null
	if not (other_node is Fruit):
		return null
	var other: Fruit = other_node as Fruit
	if other == self or other.fruit_id != fruit_id:
		return null
	if other._has_merged or other._merging:
		return null
	var now: int = Time.get_ticks_msec()
	if now < _merge_cd_until_ms or now < other._merge_cd_until_ms:
		return null
	return other

func _request_merge(other: Fruit) -> void:
	# Set the merging flag on both fruits FIRST so the reciprocal signal
	# (the other fruit's _on_body_entered) bails out immediately.
	_merging = true
	other._merging = true
	about_to_merge.emit(self)

	var midpoint: Vector2 = (global_position + other.global_position) * 0.5
	var next_data: FruitData = GameManager.get_next_fruit_data(_data)

	# Score the merge *before* any early return so even watermelon+watermelon
	# (a win condition that ends the game) still pays out.
	GameManager.add_score(_data.score_value)

	if next_data == null:
		# Already at max tier (watermelon). Treat as a win flourish and remove
		# both. The player has achieved the goal.
		_apply_win_flash(global_position)
		_apply_win_flash(other.global_position)
		_finish_merge(other)
		GameManager.end_game(true)
		return

	# Reward watermelon creation as a flourish.
	if next_data.id == &"watermelon":
		GameManager.add_score(1000)
		ScreenShake.request_shake(0.6, 0.4)
	elif _data.radius >= 100.0:
		ScreenShake.request_shake(0.35, 0.18)
	else:
		ScreenShake.request_shake(0.18, 0.12)

	# Spawn the new fruit at the midpoint with the new tier.
	var world := get_tree().current_scene
	if world and world.has_method("spawn_fruit_at"):
		world.spawn_fruit_at(next_data.id, midpoint)
		world.spawn_merge_effect(midpoint, next_data.radius)

	_finish_merge(other)

func _finish_merge(other: Fruit) -> void:
	_has_merged = true
	other._has_merged = true
	queue_free()
	other.queue_free()

func _apply_win_flash(pos: Vector2) -> void:
	var world := get_tree().current_scene
	if world and world.has_method("spawn_merge_effect"):
		world.spawn_merge_effect(pos, 200.0, true)

func get_data() -> FruitData:
	return _data
