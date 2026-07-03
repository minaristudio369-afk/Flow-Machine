@tool
@icon("res://addons/flow_machine/icons/action.svg")
extends Resource
class_name FlowAction

## A discrete, self-contained character action (a "move": a kick, a flip, an attack).
##
## Each action owns which animation it plays ([member animation]), where it may run
## ([member context_tags]), and what it does to the actor via the lifecycle hooks below.
##
## Subclass it and override [method on_start] / [method on_end] / [method on_interrupted] /
## [method on_rejected]. The [FlowActionQueue] drives that lifecycle from the director's animation
## signals, so an action's physics stay in sync with its animation. The impulse helpers are optional.

signal started
signal ended
signal interrupted
signal rejected(reason: String)

## Stable identifier used to enqueue this action and to look it up in a [FlowActionRegistry].
@export var id: StringName = &""

## The animation this action requests from the director.
## Should be NON-looping: the queue ends the action on the director's natural-finish signal, which a
## looping animation never emits (call [method FlowActionQueue.abort_current] to recover if it does).
@export var animation: StringName = &""

## Context tags in which this action may run. Empty = any context.
@export var context_tags: Array[StringName] = []

## Optional default impulse (see [method apply_default_impulse]). Facing-aware on X.
@export var horizontal_impulse: float = 0.0
@export var vertical_impulse: float = 0.0

var _actor: Object


## Called by the queue right before the action runs, injecting the actor it acts on.
func setup(actor: Object) -> void:
	_actor = actor


## The duck-typed character this action acts on (see [FlowActor]).
func actor() -> Object:
	return _actor


## True when this action is allowed to run under [param context_tag].
func can_run_in(context_tag: StringName) -> bool:
	if context_tags.is_empty():
		return true
	return context_tag in context_tags


func _validate_property(property: Dictionary) -> void:
	FlowTagSet.apply_array_hint(property, "context_tags")


# --- Lifecycle hooks, override in subclasses ---

## Called when the action's animation actually starts. Typical place to apply forces.
func on_start() -> void:
	started.emit()


## Called when the action's animation finishes naturally.
func on_end() -> void:
	ended.emit()


## Called when the action's animation is interrupted by a higher-priority one.
func on_interrupted() -> void:
	interrupted.emit()


## Called when the action's animation request is rejected (e.g. priority lock).
func on_rejected(reason: String) -> void:
	rejected.emit(reason)


# --- Optional impulse helpers (use the FlowActor surface) ---

## Applies [member horizontal_impulse] / [member vertical_impulse] to the actor.
func apply_default_impulse() -> void:
	apply_impulse(horizontal_impulse, vertical_impulse)


## Applies an impulse to the actor. X eases toward the facing-aware target by [param blend] (0 = keep
## current X, 1 = snap); Y is set directly. Needs get_velocity/set_velocity on the actor.
func apply_impulse(h: float, v: float, facing_aware: bool = true, blend: float = 0.5) -> void:
	if _actor == null:
		return
	if not (_actor.has_method("get_velocity") and _actor.has_method("set_velocity")):
		return
	var dir := 1
	if facing_aware and _actor.has_method("get_facing"):
		dir = _actor.get_facing()
	var vel: Vector2 = _actor.get_velocity()
	vel.x = lerp(vel.x, h * float(dir), blend)
	vel.y = v
	_actor.set_velocity(vel)


## The impulse this action would apply for [param facing_direction], without touching the actor.
## Useful for trajectory prediction or preview UIs.
func get_simulated_impulse(facing_direction: int) -> Vector2:
	return Vector2(horizontal_impulse * facing_direction, vertical_impulse)
