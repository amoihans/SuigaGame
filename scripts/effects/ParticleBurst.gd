class_name ParticleBurst
extends Node2D

## Standalone particle burst — useful for non-merge flourishes
## (e.g. watermelon "victory" sparkles). Defaults: 10 particles, 0.5s lifetime.

const PARTICLE_TEXTURE_PATH := "res://assets/textures/effects/particle@2x.png"

@export var count: int = 10
@export var lifetime: float = 0.5
@export var speed: float = 220.0

@onready var _particles: CPUParticles2D = $Particles

func _ready() -> void:
	_particles.texture = load(PARTICLE_TEXTURE_PATH)
	_particles.amount = count
	_particles.lifetime = lifetime
	_particles.initial_velocity_min = speed * 0.6
	_particles.initial_velocity_max = speed
	_particles.emitting = true
	await get_tree().create_timer(lifetime + 0.1).timeout
	queue_free()

func play(pos: Vector2) -> void:
	global_position = pos
