extends Control

## Heads-up display: score, high score, pause button.

@onready var _score_label: Label = $TopBar/ScoreLabel
@onready var _high_label: Label = $TopBar/HighLabel
@onready var _pause_button: TextureButton = $TopBar/PauseButton

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.score_changed.connect(_on_score_changed)
	GameManager.high_score_changed.connect(_on_high_changed)
	_score_label.text = "0"
	_high_label.text = "最高: %d" % GameManager.high_score
	_pause_button.pressed.connect(_on_pause_pressed)

func _on_score_changed(new_score: int) -> void:
	_score_label.text = str(new_score)

func _on_high_changed(new_high: int) -> void:
	_high_label.text = "最高: %d" % new_high

func _on_pause_pressed() -> void:
	if GameManager.state == GameManager.GameState.PLAYING:
		GameManager.toggle_pause()
		get_viewport().set_input_as_handled()
