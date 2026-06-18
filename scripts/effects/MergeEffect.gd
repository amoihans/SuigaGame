class_name MergeEffect
extends Node2D

## Visual flourish when two fruits merge.
##
## Combines a quick scale-and-fade flash with a particle burst, then frees
## itself. Triggered by [code]GameWorld.spawn_merge_effect()[/code].
##
## Callers must invoke [method setup] BEFORE [code]add_child[/code] — Godot
## runs [method _ready] only once the node enters the tree, so configuration
## must be stored in instance vars and applied in [method _ready].

signal finished

const FLASH_TEXTURE_PATH := "res://assets/textures/effects/flash@2x.png"
const PARTICLE_TEXTURE_PATH := "res://assets/textures/effects/particle@2x.png"

const FLASH_DURATION: float = 0.22
const PARTICLE_LIFETIME: float = 0.6
const PARTICLE_COUNT: int = 14

# Configuration set via setup() before the node enters the tree.
var _cfg_radius: float = 64.0
var _cfg_big: bool = false

@onready var _flash: Sprite2D = $Flash
@onready var _particles: CPUParticles2D = $Particles


## Configure the effect: bigger fruits need a bigger flash.
## MUST be called before [code]add_child[/code] (i.e. before [method _ready]).
func setup(radius: float, big: bool = false) -> void:
	_cfg_radius = radius
	_cfg_big = big


func _ready() -> void:
	_flash.texture = load(FLASH_TEXTURE_PATH)
	_particles.texture = load(PARTICLE_TEXTURE_PATH)

	# Compute and apply the visual scale based on the stored configuration.
	var tex_size: float = float(_flash.texture.get_width())
	var scale_target: float = (_cfg_radius * 2.0) / tex_size
	if _cfg_big:
		scale_target *= 1.6
	_flash.scale = Vector2.ZERO  # start hidden, tween grows it
	_flash.modulate.a = 1.0
	_flash.rotation = 0.0
	_flash.visible = true

	_particles.emission_sphere_radius = _cfg_radius * 0.4
	_particles.amount = PARTICLE_COUNT * (2 if _cfg_big else 1)

	# Defer one frame so callers that queue_free on us immediately don't
	# accidentally cancel the effect.
	call_deferred("play")


func play() -> void:
	if not is_inside_tree():
		return
	_animate_flash()
	_particles.emitting = true
	# Free once the longer of the two effects is done.
	await get_tree().create_timer(maxf(FLASH_DURATION, PARTICLE_LIFETIME) + 0.1).timeout
	finished.emit()
	queue_free()


func _animate_flash() -> void:
	var tex_size: float = float(_flash.texture.get_width())
	var final_scale: float = (_cfg_radius * 2.0) / tex_size
	if _cfg_big:
		final_scale *= 1.6

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_flash, "scale", Vector2.ONE * final_scale, FLASH_DURATION)
	tween.tween_property(_flash, "modulate:a", 0.0, FLASH_DURATION)
	tween.set_parallel(false)
	tween.chain().tween_callback(_hide_flash)


func _hide_flash() -> void:
	if is_instance_valid(_flash):
		_flash.visible = false
