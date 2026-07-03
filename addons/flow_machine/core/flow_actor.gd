@tool
@icon("res://addons/flow_machine/icons/actor.svg")
extends RefCounted
class_name FlowActor

## The duck-typed contract the context and action modules use instead of a concrete character.
##
## Any object exposing the methods below works, so you never have to extend this class; it serves as
## documentation and an optional base. [FlowCharacterBody2D] is a ready-made 2D implementation.
##
## Facing convention: 1 = right, -1 = left.

func get_velocity() -> Vector2:
	return Vector2.ZERO


func set_velocity(_velocity: Vector2) -> void:
	pass


func is_on_floor() -> bool:
	return false


func get_facing() -> int:
	return 1


func set_facing(_direction: int) -> void:
	pass


func flip_facing() -> void:
	set_facing(-get_facing())


## True when [param candidate] exposes the full FlowActor surface.
static func is_actor(candidate: Object) -> bool:
	return candidate != null \
		and candidate.has_method("get_velocity") \
		and candidate.has_method("set_velocity") \
		and candidate.has_method("is_on_floor") \
		and candidate.has_method("get_facing") \
		and candidate.has_method("set_facing")
