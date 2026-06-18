class_name FruitData
extends Resource

## Data-driven definition of a single fruit tier.
##
## All visual & physics properties live here so the rest of the game
## (Fruit, Spawner, GameManager) only ever references [code]fruit_id[/code]
## and looks up the matching [FruitData] resource.

## Stable identifier used for lookups and signal payloads.
## Must match the resource filename in [code]resources/fruits/[/code].
@export var id: StringName

## Display name shown in debug UI (Chinese / English / both).
@export var display_name: String = ""

## Physical radius in pixels. Drives the [CircleShape2D] and visual scale.
@export_range(4, 256, 1) var radius: float = 32.0

## Density used to compute mass (mass = π·r²·density). Higher → heavier.
@export_range(0.001, 1.0, 0.001) var density: float = 0.012

## Score awarded when two of this tier merge into the next.
@export var score_value: int = 10

## Index of the next tier in the [code]FRUIT_CHAIN[/code] array.
## Use [code]NAME_ID_INVALID[/code] (or -1) for the final tier (watermelon).
@export var next_index: int = -1

## Texture rendered for this fruit. Loaded from [code]res://assets/textures/[/code].
@export var texture: Texture2D

## Optional mass override. If > 0, [member mass] is used directly and density is ignored.
@export_range(0.0, 1000.0, 0.1) var mass_override: float = 0.0

func get_mass() -> float:
	if mass_override > 0.0:
		return mass_override
	return PI * radius * radius * density

func is_max_tier() -> bool:
	return next_index < 0
