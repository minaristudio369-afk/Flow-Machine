@tool
@icon("res://addons/flow_machine/icons/context_machine.svg")
extends Node
class_name FlowContextMachine

## A tag-driven state machine for character "contexts" (grounded, airborne, hanging, ...).
##
## Each tick it evaluates transitions (any-state list first, then the current state's own list),
## switches on the first guard that holds, then updates the active [FlowContextState].
##
## State identity is a [StringName] tag, the same vocabulary used by the director and actions. On every
## state change the machine optionally pushes the new tag to a director via `set_context` (called
## duck-typed by path), which is how the modules coordinate without depending on each other.

signal state_entered(tag: StringName)
signal state_exited(tag: StringName)
signal state_changed(from_tag: StringName, to_tag: StringName)

enum TickMode {
	PHYSICS,  ## Tick in _physics_process (default; right for movement/physics states).
	IDLE,     ## Tick in _process.
	MANUAL,   ## Never ticks itself; call update(delta) from your own code.
}

## The states this machine manages. Each must have a unique [member FlowContextState.tag].
@export var states: Array[FlowContextState] = []

## Transitions evaluated every tick regardless of the active state, before the state's own transitions.
## Expresses "decide the state from physics each frame" as an ordered list (first matching guard wins).
@export var any_state_transitions: Array[FlowTransition] = []

## The tag of the state to start in. Defaults to the first state if empty.
@export var initial_tag: StringName = &""

## Node treated as the actor passed to states and conditions. If empty, the machine's parent is used.
@export var actor_path: NodePath

## Optional node with a `set_context(tag)` method (e.g. a [FlowAnimationDirector]) to keep in sync.
@export var director_path: NodePath

## When/whether the machine ticks itself.
@export var tick_mode: TickMode = TickMode.PHYSICS

## Start automatically on ready. Set false when you configure states from code, then call [method start].
@export var auto_start: bool = true

var _states_by_tag: Dictionary = {}
var _current: FlowContextState
var _actor: Object
var _director: Object
var _started: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if auto_start:
		start()


func _physics_process(delta: float) -> void:
	if _started and tick_mode == TickMode.PHYSICS:
		update(delta)


func _process(delta: float) -> void:
	if _started and tick_mode == TickMode.IDLE:
		update(delta)


## Editor-only validation: surfaces tag typos and broken transitions as scene-tree warnings.
func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if states.is_empty():
		warnings.append("No states assigned.")
		return warnings

	var known := {}
	for state in states:
		if state == null:
			warnings.append("There is an empty (null) entry in 'states'.")
			continue
		if state.tag == &"":
			warnings.append("A state has an empty tag.")
		elif known.has(state.tag):
			warnings.append("Duplicate state tag: '%s'." % state.tag)
		else:
			known[state.tag] = true

	for state in states:
		if state == null:
			continue
		for t in state.transitions:
			if t and t.to_tag != &"" and not known.has(t.to_tag):
				warnings.append("State '%s' has a transition to unknown tag '%s'." % [state.tag, t.to_tag])
	for t in any_state_transitions:
		if t and t.to_tag != &"" and not known.has(t.to_tag):
			warnings.append("An any-state transition targets unknown tag '%s'." % t.to_tag)

	if initial_tag != &"" and not known.has(initial_tag):
		warnings.append("initial_tag '%s' is not among the states." % initial_tag)

	# Flag any state tag missing from the project vocabulary (likely a typo).
	var tag_set := FlowTagSet.get_project_tag_set()
	if tag_set:
		for tag in known:
			if not tag_set.has_tag(tag):
				warnings.append("State tag '%s' is not in the project FlowTagSet." % tag)

	return warnings


# --- Public API ---

## Resolves references, indexes states, and enters the initial state. Safe to call once.
func start() -> void:
	if _started:
		return

	_actor = get_node_or_null(actor_path) if not actor_path.is_empty() else get_parent()
	_director = get_node_or_null(director_path) if not director_path.is_empty() else null

	_states_by_tag.clear()
	for state in states:
		if state == null or state.tag == &"":
			push_warning("FlowContextMachine: skipping a null or untagged state")
			continue
		_states_by_tag[state.tag] = state
		state.setup(self, _actor)

	if _states_by_tag.is_empty():
		push_warning("FlowContextMachine: no valid states configured")
		return

	var first_tag := initial_tag
	if first_tag == &"" or not _states_by_tag.has(first_tag):
		first_tag = states[0].tag

	_started = true
	change_state(first_tag)


## Advances the machine by one tick: evaluate transitions, then update the active state.
func update(delta: float) -> void:
	if not _started:
		return
	_evaluate_transitions()
	if _current:
		_current.update(delta)


## Switches to [param tag] immediately (exit old, enter new), emitting signals and syncing the director.
func change_state(tag: StringName) -> void:
	if not _states_by_tag.has(tag):
		push_warning("FlowContextMachine: unknown state tag '%s'" % tag)
		return

	var from_tag := _current.tag if _current else &""
	if _current:
		_current.exit()
		state_exited.emit(from_tag)
		FlowLog.from(get_script(), "exit %s" % from_tag)

	_current = _states_by_tag[tag]

	# Sync the director's context before enter()/signals, so the new tag is already in effect.
	if _director and _director.has_method("set_context"):
		_director.set_context(tag)

	FlowLog.from(get_script(), "enter %s" % tag)
	_current.enter()
	state_entered.emit(tag)
	state_changed.emit(from_tag, tag)


func current_tag() -> StringName:
	return _current.tag if _current else &""


func current_state() -> FlowContextState:
	return _current


func is_in(tag: StringName) -> bool:
	return _current != null and _current.tag == tag


func has_started() -> bool:
	return _started


# --- Internals ---

func _evaluate_transitions() -> void:
	if _current == null:
		return
	var here := _current.tag

	for t in any_state_transitions:
		if t and t.to_tag != here and t.should_fire(_actor):
			change_state(t.to_tag)
			return

	for t in _current.transitions:
		if t and t.to_tag != here and t.should_fire(_actor):
			change_state(t.to_tag)
			return
