@tool
@icon("res://addons/flow_machine/icons/animation_entry.svg")
extends Resource
class_name FlowAnimationEntry

## One animation known to the [FlowAnimationDirector], with the metadata it arbitrates on. Create these
## in the Inspector and collect them in a [FlowAnimationLibrary].

## Must match an animation available in the director's backend (e.g. a [SpriteFrames] animation name).
@export var name: StringName = &""

## Higher priority interrupts lower. Equal priority at or below the director's interchangeable
## threshold swaps fluidly (idle <-> walk).
@export var priority: int = 0

## Contexts this animation is valid in, shared by convention with the context machine
## (e.g. &"grounded", &"airborne"). Empty = valid everywhere.
@export var context_tags: Array[StringName] = []


## True when this entry is allowed under [param context_tag] (empty [member context_tags] means everywhere).
func is_valid_in_context(context_tag: StringName) -> bool:
	if context_tags.is_empty():
		return true
	return context_tag in context_tags


func _validate_property(property: Dictionary) -> void:
	FlowTagSet.apply_array_hint(property, "context_tags")
