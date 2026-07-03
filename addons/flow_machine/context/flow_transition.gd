@tool
@icon("res://addons/flow_machine/icons/transition.svg")
extends Resource
class_name FlowTransition

## A guarded edge in a [FlowContextMachine]: switch to [member to_tag] when [member condition] holds.
##
## Transitions live either on a [FlowContextState] (evaluated only while that state is active) or in
## the machine's any-state list (evaluated every tick regardless of state).

## The context tag to switch to when this transition fires.
@export var to_tag: StringName = &""

## The guard. A null condition never fires (use an always-true condition for an unconditional edge).
@export var condition: FlowCondition


func should_fire(actor: Object) -> bool:
	if condition == null:
		return false
	return condition.evaluate(actor)


func _validate_property(property: Dictionary) -> void:
	FlowTagSet.apply_scalar_hint(property, "to_tag")
