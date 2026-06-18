class_name PlayArea
extends Node2D

## The static walls of the play area + the danger line.
##
## Walls are [StaticBody2D] nodes (children). The danger line is an
## [Area2D] that monitors any [Fruit] inside it; if a fruit stays inside
## for more than [member danger_time] seconds, the game ends.

signal danger_triggered

@export_range(0.1, 10.0, 0.1) var danger_time: float = 2.0

@onready var _danger_zone: Area2D = $DangerZone

var _danger_remaining: float = -1.0  # -1 = not currently counting
var _game_over_emitted: bool = false

func _ready() -> void:
	_danger_zone.body_entered.connect(_on_body_entered_danger)
	_danger_zone.body_exited.connect(_on_body_exited_danger)
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _process(delta: float) -> void:
	if GameManager.state != GameManager.GameState.PLAYING:
		return
	if _danger_remaining < 0.0:
		return
	# Only count if at least one fruit is still inside.
	if _danger_zone.get_overlapping_bodies().is_empty():
		_danger_remaining = -1.0
		return
	_danger_remaining -= delta
	if _danger_remaining <= 0.0 and not _game_over_emitted:
		_game_over_emitted = true
		danger_triggered.emit()
		GameManager.end_game(false)

func reset() -> void:
	_danger_remaining = -1.0
	_game_over_emitted = false

func _on_body_entered_danger(body: Node) -> void:
	if not (body is Fruit):
		return
	if _danger_remaining < 0.0:
		_danger_remaining = danger_time

func _on_body_exited_danger(body: Node) -> void:
	# Reset only if no fruits remain overlapping.
	if _danger_zone.get_overlapping_bodies().is_empty():
		_danger_remaining = -1.0
