@tool
@icon("res://addons/flow_machine/icons/context_state.svg")
extends Resource
class_name FlowContextState

## One state ("context") in a [FlowContextMachine], identified by a [StringName] tag.
##
## Subclass it and override [method enter] / [method exit] / [method update] to write the state's
## movement and behaviour; reach the character with [method actor]. Configure [member tag] and
## [member transitions] in the Inspector.
##
## A state instance belongs to a single machine (it may hold per-state working vars), so do not share
## one state resource between two machines.

## The context tag this state represents (e.g. &"grounded"). Shared with animation entries and actions.
@export var tag: StringName = &""

## Transitions evaluated only while this state is active. The first whose guard holds wins.
@export var transitions: Array[FlowTransition] = []

var _machine: FlowContextMachine
var _actor: Object


## Called once by the machine at start, before any enter/update. Not a virtual to override.
func setup(machine: FlowContextMachine, actor: Object) -> void:
	_machine = machine
	_actor = actor


func _validate_property(property: Dictionary) -> void:
	FlowTagSet.apply_scalar_hint(property, "tag")


## The duck-typed character this state controls (see [FlowActor]).
func actor() -> Object:
	return _actor


## The owning machine.
func machine() -> FlowContextMachine:
	return _machine


# --- Override these in subclasses ---

## Called when this state becomes active.
func enter() -> void:
	pass


## Called when this state stops being active.
func exit() -> void:
	pass


## Called every machine tick while this state is active.
func update(_delta: float) -> void:
	pass
