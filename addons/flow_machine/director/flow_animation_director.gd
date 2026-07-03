@tool
@icon("res://addons/flow_machine/icons/director.svg")
extends Node
class_name FlowAnimationDirector

## Priority + context arbiter for animation requests.
##
## Many sources may ask for an animation each frame via [method request]. The director decides what
## actually plays, from each animation's priority and the active context tag:
##   - Higher priority interrupts lower.
##   - Equal priority at or below [member interchangeable_priority_threshold] swaps fluidly (idle <-> walk).
##   - Otherwise the request is rejected (priority lock).
##   - A request not valid in the current context is ignored silently.
##
## Backend-agnostic: assign an [AnimatedSprite2D] via [member animated_sprite_path] for the shipped
## backend, or set a custom [FlowAnimationBackend] through [method set_backend].

signal animation_started(animation_name: StringName)
signal animation_finished(animation_name: StringName)
signal animation_rejected(animation_name: StringName, reason: String)
signal animation_interrupted(previous_animation: StringName, new_animation: StringName)

## The animations this director arbitrates over.
@export var library: FlowAnimationLibrary

## Optional [AnimatedSprite2D] to drive. When set and no backend was provided in code, the director
## builds a [FlowAnimatedSprite2DBackend] for it on ready.
@export var animated_sprite_path: NodePath

## Equal-priority requests at or below this value swap fluidly instead of being rejected.
@export var interchangeable_priority_threshold: int = 2

var _backend: FlowAnimationBackend

var _current_animation: StringName = &""
var _current_requester: Variant = null
var _is_playing: bool = false
var _context_tag: StringName = &""


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_ensure_backend()
	if _backend == null:
		FlowLog.from(get_script(), "no animation backend configured")


## Builds the [AnimatedSprite2D] backend from [member animated_sprite_path] if none is set yet. Called
## on ready and lazily from [method request], so a request that arrives first still gets a backend.
func _ensure_backend() -> void:
	if _backend != null or animated_sprite_path.is_empty():
		return
	var sprite := get_node_or_null(animated_sprite_path) as AnimatedSprite2D
	if sprite:
		set_backend(FlowAnimatedSprite2DBackend.new(sprite))
	else:
		FlowLog.from(get_script(), "animated_sprite_path does not point to an AnimatedSprite2D")


# --- Public API ---

## Replaces the playback backend. Use this to drive something other than an [AnimatedSprite2D].
func set_backend(backend: FlowAnimationBackend) -> void:
	if _backend and _backend.finished.is_connected(_on_backend_finished):
		_backend.finished.disconnect(_on_backend_finished)
	_backend = backend
	if _backend and not _backend.finished.is_connected(_on_backend_finished):
		_backend.finished.connect(_on_backend_finished)


## Updates the active context tag used to validate requests (typically driven by a context machine).
func set_context(tag: StringName) -> void:
	_context_tag = tag


## Requests that [param animation_name] play. The optional [param requester] owns the animation
## (e.g. an action); if it exposes `on_animation_interrupted()` it is notified when interrupted.
func request(animation_name: StringName, requester: Variant = null) -> void:
	_ensure_backend()  # self-heal if a request arrives before _ready
	var requested := _entry(animation_name)
	if requested == null:
		_emit_rejection(animation_name, "Animation not found in library")
		return

	# Not valid in the current context: ignore silently (e.g. a ground move requested mid-air).
	if not requested.is_valid_in_context(_context_tag):
		return

	if _is_playing and _current_animation == animation_name:
		return

	if _is_playing:
		var current := _entry(_current_animation)
		if current != null:
			var current_prio := current.priority
			var requested_prio := requested.priority

			if requested_prio > current_prio:
				_interrupt(_current_animation, animation_name)
				_play(animation_name, requester)
				return
			elif requested_prio == current_prio and requested_prio <= interchangeable_priority_threshold:
				_stop_internal()
				_play(animation_name, requester)
				return
			else:
				_emit_rejection(animation_name, "Priority Locked")
				return

	_play(animation_name, requester)


## Forcibly stops playback and emits [signal animation_finished] so listeners can clean up.
func stop() -> void:
	if _is_playing:
		var finished_anim := _current_animation
		_stop_internal()
		animation_finished.emit(finished_anim)


func current_animation() -> StringName:
	return _current_animation


func is_playing() -> bool:
	return _is_playing


func current_context() -> StringName:
	return _context_tag


# --- Internals ---

func _entry(animation_name: StringName) -> FlowAnimationEntry:
	if library == null:
		return null
	return library.get_by_name(animation_name)


func _play(animation_name: StringName, requester: Variant) -> void:
	if _backend == null:
		_emit_rejection(animation_name, "No animation backend")
		return
	if not _backend.has(animation_name):
		_emit_rejection(animation_name, "Backend missing animation")
		return

	_current_animation = animation_name
	_current_requester = requester
	_is_playing = true
	_backend.play(animation_name)
	FlowLog.from(get_script(), "started: " + String(animation_name))
	animation_started.emit(animation_name)


func _stop_internal() -> void:
	if _backend:
		_backend.stop()
	_reset_state()


func _interrupt(old_anim: StringName, new_anim: StringName) -> void:
	animation_interrupted.emit(old_anim, new_anim)
	var requester = _current_requester
	if requester != null and requester.has_method("on_animation_interrupted"):
		requester.on_animation_interrupted()
	_stop_internal()


func _emit_rejection(animation_name: StringName, reason: String) -> void:
	FlowLog.from(get_script(), "rejected %s: %s" % [String(animation_name), reason])
	animation_rejected.emit(animation_name, reason)


func _on_backend_finished(_animation_name: StringName) -> void:
	var finished_anim := _current_animation
	_reset_state()
	FlowLog.from(get_script(), "finished natural: " + String(finished_anim))
	animation_finished.emit(finished_anim)


func _reset_state() -> void:
	_is_playing = false
	_current_animation = &""
	_current_requester = null
