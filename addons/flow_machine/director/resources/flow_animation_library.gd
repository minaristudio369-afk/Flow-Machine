@tool
@icon("res://addons/flow_machine/icons/animation_library.svg")
extends Resource
class_name FlowAnimationLibrary

## A collection of [FlowAnimationEntry] resources the [FlowAnimationDirector] arbitrates over.
## Configure it in the Inspector, save as a `.tres`, and assign it to a director.

@export var entries: Array[FlowAnimationEntry] = []

var _by_name: Dictionary = {}  # name -> entry, rebuilt lazily
var _cache_dirty: bool = true
var _cached_count: int = -1  # entries.size() at last rebuild; detects code-time add/remove


func _init() -> void:
	changed.connect(_mark_dirty)


func get_by_name(entry_name: StringName) -> FlowAnimationEntry:
	if _needs_rebuild():
		_rebuild_cache()
	return _by_name.get(entry_name, null)


func has(entry_name: StringName) -> bool:
	return get_by_name(entry_name) != null


## Call after mutating [member entries] from code without emitting [signal Resource.changed]
## (e.g. entries.append(...)) to force the name lookup to rebuild.
func invalidate() -> void:
	_cache_dirty = true


func _mark_dirty() -> void:
	_cache_dirty = true


func _needs_rebuild() -> bool:
	return _cache_dirty or entries.size() != _cached_count


func _rebuild_cache() -> void:
	_by_name.clear()
	for entry in entries:
		if entry and entry.name != &"":
			_by_name[entry.name] = entry
	_cache_dirty = false
	_cached_count = entries.size()
