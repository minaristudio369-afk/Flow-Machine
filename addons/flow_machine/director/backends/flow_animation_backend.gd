@tool
@icon("res://addons/flow_machine/icons/backend.svg")
extends RefCounted
class_name FlowAnimationBackend

## Abstract playback backend for the [FlowAnimationDirector].
##
## The director only decides *which* animation should play; playing it is delegated here, so the same
## arbitration works with [AnimatedSprite2D] (shipped), an [AnimationPlayer], or anything else.
##
## Implementations MUST emit [signal finished] when a non-looping animation completes naturally.

## Emitted when the currently playing animation finishes on its own (not via [method stop]).
signal finished(animation_name: StringName)


## Starts playing [param animation_name]. Returns true if playback began.
func play(_animation_name: StringName) -> bool:
	return false


## Stops any current playback. Must NOT emit [signal finished].
func stop() -> void:
	pass


## True when the backend can play [param animation_name].
func has(_animation_name: StringName) -> bool:
	return false
