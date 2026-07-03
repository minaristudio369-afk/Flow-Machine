@tool
@icon("res://addons/flow_machine/icons/condition.svg")
extends FlowCondition
class_name FlowMethodCondition

## Inspector-only condition: calls a no-argument boolean method on the actor.
##
## Covers most physics/state checks without writing code, just by naming the method (e.g.
## [code]is_on_floor[/code], [code]can_hang_on_bar[/code]). Tick [member negate] to invert.

## Name of the no-arg method to call on the actor.
@export var method_name: StringName = &""

## Inverts the result.
@export var negate: bool = false


func evaluate(actor: Object) -> bool:
	if actor == null or method_name == &"":
		return false
	if not actor.has_method(method_name):
		push_warning("FlowMethodCondition: actor has no method '%s'" % method_name)
		return false
	var result := bool(actor.call(method_name))
	return result != negate  # xor with negate
