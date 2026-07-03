@tool
@icon("res://addons/flow_machine/icons/character.svg")
extends CharacterBody2D
class_name FlowCharacterBody2D

## Optional ready-made actor: a [CharacterBody2D] that already satisfies the [FlowActor] surface.
##
## Flow is duck-typed so this is never required; it just saves the boilerplate every 2D character
## repeats. Velocity and floor are native; this adds facing plus an optional sprite flip. Extend it for
## your player or enemy.
##
## Facing convention: 1 = right, -1 = left.

## Optional sprite flipped horizontally to match facing. Leave empty to flip it yourself.
@export var sprite: AnimatedSprite2D

var _facing := 1


func get_facing() -> int:
	return _facing


## Sets facing from the sign of [param direction] (0 is ignored) and flips [member sprite].
func set_facing(direction: int) -> void:
	if direction == 0:
		return
	_facing = signi(direction)
	if sprite:
		sprite.flip_h = _facing < 0


func flip_facing() -> void:
	set_facing(-_facing)
