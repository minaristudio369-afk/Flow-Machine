@tool
@icon("res://addons/flow_machine/icons/condition.svg")
extends Resource
class_name FlowCondition

## Base class for transition guards used by [FlowTransition].
##
## A condition answers one yes/no question about the actor. Subclass it for custom logic, or use the
## shipped [FlowMethodCondition] (inspector-only) and [FlowCallableCondition] (code) for common cases.
##
## Conditions receive the machine's actor (see [FlowActor]).

## Returns true when the owning transition should fire. Override in subclasses.
func evaluate(_actor: Object) -> bool:
	return false
