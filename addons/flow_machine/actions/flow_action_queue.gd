@tool
@icon("res://addons/flow_machine/icons/action_queue.svg")
extends Node
class_name FlowActionQueue

## Runs queued [FlowAction]s one at a time, gated by context and driven by animation.
##
## Each tick, if idle, it tries the front action: if the current context allows it (via an optional
## [FlowContextMachine]) it is dequeued and run by requesting its animation from an optional
## [FlowAnimationDirector], whose animation signals then drive the action's lifecycle.
##
## The director and context machine are optional, referenced by path and called duck-typed:
##   - No director  -> actions run instantly (on_start then on_end).
##   - No context machine -> every action runs in any context.

signal action_started(id: StringName)
signal action_finished(id: StringName)
signal action_rejected(id: StringName, reason: String)
signal queue_emptied

## Actions enqueuable by id.
@export var registry: FlowActionRegistry

## Optional [FlowAnimationDirector] (anything with request/current_animation + the animation signals).
@export var director_path: NodePath

## Optional [FlowContextMachine] (anything with current_tag) used to gate actions by context.
@export var context_machine_path: NodePath

## Node injected into actions as the actor. If empty, the queue's parent is used.
@export var actor_path: NodePath

## Process the queue automatically each frame.
@export var auto_update: bool = true

var _queue: Array[FlowAction] = []
var _director: Object
var _context: Object
var _actor: Object
var _current: FlowAction
var _executing: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_actor = get_node_or_null(actor_path) if not actor_path.is_empty() else get_parent()
	_director = get_node_or_null(director_path) if not director_path.is_empty() else null
	_context = get_node_or_null(context_machine_path) if not context_machine_path.is_empty() else null
	if _director:
		_connect_director()


func _process(_delta: float) -> void:
	if auto_update and not Engine.is_editor_hint():
		update()


# --- Public API ---

## Appends an action instance to the queue.
func enqueue(action: FlowAction) -> void:
	if action == null:
		return
	_queue.append(action)


## Looks up an action by id in the registry and enqueues it.
func enqueue_by_id(id: StringName) -> void:
	if registry == null:
		push_warning("FlowActionQueue: no registry assigned")
		return
	var action := registry.get_by_id(id)
	if action == null:
		push_warning("FlowActionQueue: unknown action id '%s'" % id)
		return
	enqueue(action)


## Empties the pending queue (does not interrupt the running action).
func clear() -> void:
	_queue.clear()


## Force-finishes the running action (treated as interrupted) and frees the queue to advance.
##
## Use it to cancel a move, or to recover from an action whose animation LOOPS: the lifecycle is driven
## by the director's natural-finish signal, which a looping animation never emits, so it would otherwise
## keep the queue busy forever.
func abort_current() -> void:
	if not _executing:
		return
	# Detach before stopping the director, so the animation_finished that stop() emits is ignored by
	# _on_anim_finished (its `if _current and ...` guard is already false).
	var aborted := _current
	_current = null
	_executing = false
	if _director and _director.has_method("stop"):
		_director.stop()
	if aborted:
		aborted.on_interrupted()
	if is_empty():
		queue_emptied.emit()


## Processes the queue: if idle and the front action's context is compatible, run it.
func update() -> void:
	if _executing or is_empty():
		return
	var action := _queue[0]
	if _is_context_compatible(action):
		_queue.pop_front()
		_execute(action)
	# else: leave it queued until the context becomes compatible.


func is_executing() -> bool:
	return _executing


func is_empty() -> bool:
	return _queue.is_empty()


func size() -> int:
	return _queue.size()


func current_action() -> FlowAction:
	return _current


# --- Execution ---

func _is_context_compatible(action: FlowAction) -> bool:
	if _context and _context.has_method("current_tag"):
		return action.can_run_in(_context.current_tag())
	return true


func _execute(action: FlowAction) -> void:
	_executing = true
	_current = action
	action.setup(_actor)

	if _director and _director.has_method("request"):
		_director.request(action.animation, action)
		# If the director silently ignored the request (wrong context for the entry), no signal fires;
		# detect that and bail so the queue doesn't stall.
		if _executing and _current == action and _director.has_method("current_animation") \
				and _director.current_animation() != action.animation:
			_reject_current("Not accepted by director")
	else:
		# No director: run instantly.
		action.on_start()
		action_started.emit(action.id)
		action.on_end()
		_finish()


func _finish() -> void:
	var finished_id := _current.id if _current else &""
	_executing = false
	_current = null
	if finished_id != &"":
		action_finished.emit(finished_id)
	if is_empty():
		queue_emptied.emit()


func _reject_current(reason: String) -> void:
	if _current == null:
		return
	var id := _current.id
	_current.on_rejected(reason)
	action_rejected.emit(id, reason)
	# Clear without emitting action_finished (it didn't run).
	_executing = false
	_current = null
	if is_empty():
		queue_emptied.emit()


# --- Director signal wiring ---

func _connect_director() -> void:
	if _director.has_signal("animation_started") and not _director.animation_started.is_connected(_on_anim_started):
		_director.animation_started.connect(_on_anim_started)
	if _director.has_signal("animation_finished") and not _director.animation_finished.is_connected(_on_anim_finished):
		_director.animation_finished.connect(_on_anim_finished)
	if _director.has_signal("animation_rejected") and not _director.animation_rejected.is_connected(_on_anim_rejected):
		_director.animation_rejected.connect(_on_anim_rejected)
	if _director.has_signal("animation_interrupted") and not _director.animation_interrupted.is_connected(_on_anim_interrupted):
		_director.animation_interrupted.connect(_on_anim_interrupted)


func _on_anim_started(anim_name: StringName) -> void:
	if _current and _current.animation == anim_name:
		_current.on_start()
		action_started.emit(_current.id)


func _on_anim_finished(anim_name: StringName) -> void:
	if _current and _current.animation == anim_name:
		_current.on_end()
		_finish()


func _on_anim_rejected(anim_name: StringName, reason: String) -> void:
	if _current and _current.animation == anim_name:
		_reject_current(reason)


func _on_anim_interrupted(prev: StringName, _next: StringName) -> void:
	# If prev is our animation we were interrupted; if ours is the one causing the interrupt, ignore.
	if _current and _current.animation == prev:
		_current.on_interrupted()
		_finish()
