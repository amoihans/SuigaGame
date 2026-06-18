extends Node

## Global game state, scoring, persistence.
##
## Registered as Autoload [code]GameManager[/code] in project.godot.
## See [code]DESIGN.md[/code] §5.1 for the state machine contract.

signal game_started
signal game_paused(is_paused: bool)
signal game_over(won: bool)
signal score_changed(new_score: int)
signal high_score_changed(new_high_score: int)

enum GameState { MENU, PLAYING, PAUSED, GAME_OVER }

const SAVE_PATH := "user://high_score.save"

# Player can only spawn the smallest tiers. Tunable; the merge chain
# remains 11 tiers regardless.
const SPAWN_POOL_SIZE: int = 5

# Master table for the 11-tier merge chain. Each entry's [code]next[/code]
# field is the *index* in this array of the next tier (-1 for the max tier).
const FRUIT_CHAIN: Array[Dictionary] = [
	{"id": &"cherry",     "name": "樱桃",    "radius": 22.0,  "next": 1},
	{"id": &"strawberry", "name": "草莓",    "radius": 32.0,  "next": 2},
	{"id": &"grape",      "name": "葡萄",    "radius": 42.0,  "next": 3},
	{"id": &"orange",     "name": "橘子",    "radius": 54.0,  "next": 4},
	{"id": &"persimmon",  "name": "柿子",    "radius": 66.0,  "next": 5},
	{"id": &"apple",      "name": "苹果",    "radius": 80.0,  "next": 6},
	{"id": &"pear",       "name": "梨",      "radius": 96.0,  "next": 7},
	{"id": &"peach",      "name": "桃子",    "radius": 114.0, "next": 8},
	{"id": &"pineapple",  "name": "菠萝",    "radius": 134.0, "next": 9},
	{"id": &"melon",      "name": "哈密瓜",  "radius": 156.0, "next": 10},
	{"id": &"watermelon", "name": "西瓜",    "radius": 180.0, "next": -1},
]

var state: GameState = GameState.MENU

var score: int = 0:
	set(value):
		# Clamp to non-negative in case some legacy save held a bad value.
		var clamped: int = maxi(0, value)
		if clamped == score:
			return
		score = clamped
		score_changed.emit(score)
		if score > high_score:
			high_score = score

var high_score: int = 0:
	set(value):
		var clamped: int = maxi(0, value)
		if clamped == high_score:
			return
		high_score = clamped
		high_score_changed.emit(high_score)
		# Persist asynchronously to keep input snappy; Godot's FileAccess is
		# already non-blocking for small writes so this is mostly stylistic.
		_save_high_score()

# Cached FruitData resources, populated lazily on _ready.
var _fruit_table: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_populate_fruit_table()
	_load_high_score()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and state == GameState.PLAYING:
		toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("restart") and state == GameState.GAME_OVER:
		start_game()
		get_viewport().set_input_as_handled()


# --- public API ------------------------------------------------------------

func start_game() -> void:
	score = 0
	state = GameState.PLAYING
	game_started.emit()


func toggle_pause() -> void:
	if state != GameState.PLAYING and state != GameState.PAUSED:
		return
	var now_paused: bool = state != GameState.PAUSED
	state = GameState.PAUSED if now_paused else GameState.PLAYING
	get_tree().paused = now_paused
	game_paused.emit(now_paused)


func end_game(won: bool) -> void:
	if state == GameState.GAME_OVER:
		return
	state = GameState.GAME_OVER
	game_over.emit(won)


func add_score(points: int) -> void:
	if state != GameState.PLAYING:
		return
	score += points


## Returns a random fruit id from the spawn pool (smallest tiers).
func pick_spawn_id() -> StringName:
	var idx: int = randi() % SPAWN_POOL_SIZE
	return FRUIT_CHAIN[idx]["id"]


## Returns the FruitData resource for the given id, or [code]null[/code] if missing.
func get_fruit_data(fruit_id: StringName) -> FruitData:
	return _fruit_table.get(fruit_id, null)


## Returns the FruitData for the next tier after [param data],
## or [code]null[/code] if [param data] is at the max tier.
func get_next_fruit_data(data: FruitData) -> FruitData:
	if data == null or data.is_max_tier():
		return null
	var next_index: int = data.next_index
	if next_index < 0 or next_index >= FRUIT_CHAIN.size():
		return null
	var next_def: Dictionary = FRUIT_CHAIN[next_index]
	return _fruit_table.get(next_def["id"], null)


# --- internal --------------------------------------------------------------

func _populate_fruit_table() -> void:
	for i in FRUIT_CHAIN.size():
		var def: Dictionary = FRUIT_CHAIN[i]
		var data := FruitData.new()
		data.id = def["id"]
		data.display_name = def["name"]
		data.radius = def["radius"]
		data.next_index = def["next"]
		data.score_value = (i + 1) * 10
		# Texture path: res://assets/textures/fruits/<id>@2x.png (preferred for 540x960 viewport).
		var tex_path: String = "res://assets/textures/fruits/%s@2x.png" % String(def["id"])
		if ResourceLoader.exists(tex_path):
			data.texture = load(tex_path)
		else:
			push_warning("Missing fruit texture: %s" % tex_path)
		_fruit_table[def["id"]] = data


func _load_high_score() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("Could not read high score from %s" % SAVE_PATH)
		return
	# Direct field assignment to avoid triggering the setter's save side-effect
	# on every game launch.
	high_score = maxi(0, file.get_32())


func _save_high_score() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write high score to %s" % SAVE_PATH)
		return
	file.store_32(high_score)
