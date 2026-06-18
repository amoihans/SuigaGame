extends Node

## Camera-shake service. Registered as Autoload [code]ScreenShake[/code].
##
## Usage:
## [codeblock]
## ScreenShake.request_shake(0.4, 0.2)  # intensity 0..1, duration seconds
## [/codeblock]
##
## Internally randomizes [code]Camera2D.offset[/code] each frame for the
## duration of the shake, then settles back. Works against any active
## Camera2D in the scene tree.

var _active_camera: Camera2D
var _intensity: float = 0.0
var _duration: float = 0.0
var _elapsed: float = 0.0
var _original_offset: Vector2 = Vector2.ZERO

func _process(delta: float) -> void:
	if _elapsed >= _duration:
		if _active_camera:
			_active_camera.offset = _original_offset
		return

	_elapsed += delta
	if not _is_camera_valid():
		_resolve_camera()
		if not _active_camera:
			return

	# Decay over time
	var t: float = clampf(1.0 - _elapsed / _duration, 0.0, 1.0)
	var shake := Vector2(
		randf_range(-_intensity, _intensity),
		randf_range(-_intensity, _intensity),
	) * t * 24.0
	_active_camera.offset = _original_offset + shake

func request_shake(intensity: float, duration: float) -> void:
	if intensity <= 0.0 or duration <= 0.0:
		return
	if not _is_camera_valid():
		_resolve_camera()
	if not _active_camera:
		return
	# If a stronger shake comes in mid-shake, take the max so the camera does
	# not suddenly calm down on a big merge.
	_intensity = maxf(_intensity, intensity)
	_duration = maxf(_duration, _elapsed + duration)
	if _elapsed > _duration:
		_elapsed = 0.0

func _resolve_camera() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	_active_camera = null
	_original_offset = Vector2.ZERO
	# Find the first enabled Camera2D in the active scene.
	for cam in get_tree().get_nodes_in_group(&"main_camera"):
		if cam is Camera2D and cam.enabled and is_instance_valid(cam):
			_active_camera = cam
			_original_offset = cam.offset
			return
	# Fallback: any Camera2D in current scene.
	for node in get_tree().current_scene.find_children("*", "Camera2D", true, false):
		if node is Camera2D and node.enabled:
			_active_camera = node
			_original_offset = node.offset
			return

func _is_camera_valid() -> bool:
	return _active_camera != null and is_instance_valid(_active_camera) and _active_camera.enabled
