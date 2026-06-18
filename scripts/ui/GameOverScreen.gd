extends Control

## End-of-round panel.

@onready var _score_label: Label = $Panel/VBoxContainer/ScoreLabel
@onready var _high_label: Label = $Panel/VBoxContainer/HighLabel
@onready var _new_record_label: Label = $Panel/VBoxContainer/NewRecordLabel
@onready var _restart_button: Button = $Panel/VBoxContainer/RestartButton
@onready var _menu_button: Button = $Panel/VBoxContainer/MenuButton

var _shown_high: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_restart_button.pressed.connect(_on_restart)
	_menu_button.pressed.connect(_on_menu)
	_new_record_label.visible = false

func set_final(score: int, high: int) -> void:
	_score_label.text = "分数: %d" % score
	_high_label.text = "最高分: %d" % high
	_shown_high = high
	_new_record_label.visible = (score == high and score > 0)
	# Slide-in animation (optional, runs even if visible = true)
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.25)

func _on_restart() -> void:
	GameManager.start_game()

func _on_menu() -> void:
	GameManager.start_game()
