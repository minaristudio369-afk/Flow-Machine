@tool
@icon("res://addons/flow_machine/icons/condition.svg")
extends FlowCondition
class_name FlowCallableCondition

## Code-driven condition: evaluates a [Callable] that receives the actor and returns a bool.
##
## Use for composite guards that don't fit a single method name. Callables can't be set from the
## Inspector, so build this in code:
## [codeblock]
## var c := FlowCallableCondition.create(func(actor): return actor.velocity.y > 0.0)
## [/codeblock]

var callable: Callable = Callable()


## Convenience constructor.
static func create(c: Callable) -> FlowCallableCondition:
	var cond := FlowCallableCondition.new()
	cond.callable = c
	return cond


func evaluate(actor: Object) -> bool:
	if callable.is_valid():
		return bool(callable.call(actor))
	return false
