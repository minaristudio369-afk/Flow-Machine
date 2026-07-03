@tool
@icon("res://addons/flow_machine/icons/backend.svg")
extends FlowAnimationBackend
class_name FlowAnimatedSprite2DBackend

## [FlowAnimationBackend] that drives an [AnimatedSprite2D]: plays the animation and forwards the
## sprite's natural completion as [signal finished]. A non-looping animation is required for it to fire.

var _sprite: AnimatedSprite2D


func _init(sprite: AnimatedSprite2D) -> void:
	_sprite = sprite
	if _sprite and not _sprite.animation_finished.is_connected(_on_sprite_animation_finished):
		_sprite.animation_finished.connect(_on_sprite_animation_finished)


func play(animation_name: StringName) -> bool:
	if not has(animation_name):
		return false
	_sprite.play(animation_name)
	return true


func stop() -> void:
	if _sprite:
		# leaves the sprite on its current frame; does not emit animation_finished.
		_sprite.stop()


func has(animation_name: StringName) -> bool:
	return _sprite != null \
		and _sprite.sprite_frames != null \
		and _sprite.sprite_frames.has_animation(animation_name)


func _on_sprite_animation_finished() -> void:
	if _sprite:
		finished.emit(_sprite.animation)
