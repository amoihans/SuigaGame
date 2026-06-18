extends Control

## In-game pause overlay.

@onready var _resume_button: Button = $Panel/VBoxContainer/ResumeButton
@onready var _restart_button: Button = $Panel/VBoxContainer/RestartButton
@onready var _menu_button: Button = $Panel/VBoxContainer/MenuButton

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_resume_button.pressed.connect(_on_resume)
	_restart_button.pressed.connect(_on_restart)
	_menu_button.pressed.connect(_on_menu)

func _on_resume() -> void:
	if GameManager.state == GameManager.GameState.PAUSED:
		GameManager.toggle_pause()

func _on_restart() -> void:
	if GameManager.state == GameManager.GameState.PAUSED:
		GameManager.toggle_pause()
	GameManager.start_game()

func _on_menu() -> void:
	# In a full project this would load a Main Menu scene. For now just restart.
	GameManager.start_game()
