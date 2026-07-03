@tool
@icon("res://addons/flow_machine/icons/action_registry.svg")
extends Resource
class_name FlowActionRegistry

## A lookup of [FlowAction] resources by their [member FlowAction.id].
## Configure the list in the Inspector, save as a `.tres`, and assign it to a [FlowActionQueue].

@export var actions: Array[FlowAction] = []

var _by_id: Dictionary = {}
var _dirty: bool = true
var _cached_count: int = -1  # actions.size() at last rebuild; detects code-time add/remove


func _init() -> void:
	changed.connect(_mark_dirty)


func get_by_id(id: StringName) -> FlowAction:
	if _needs_rebuild():
		_rebuild()
	return _by_id.get(id, null)


func has(id: StringName) -> bool:
	return get_by_id(id) != null


## Call after mutating [member actions] from code without emitting [signal Resource.changed]
## (e.g. actions.append(...)) to force the id lookup to rebuild.
func invalidate() -> void:
	_dirty = true


func _mark_dirty() -> void:
	_dirty = true


func _needs_rebuild() -> bool:
	return _dirty or actions.size() != _cached_count


func _rebuild() -> void:
	_by_id.clear()
	for action in actions:
		if action and action.id != &"":
			_by_id[action.id] = action
	_dirty = false
	_cached_count = actions.size()
