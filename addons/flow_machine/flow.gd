@tool
extends EditorPlugin

## Flow Machine: a context-aware character behaviour framework.
##
## One plugin toggle over four decoupled modules that coordinate only through [StringName] context
## tags, so you wire up just the nodes you need:
##   core/     : [FlowLog], [FlowActor], [FlowTagSet]
##   director/ : [FlowAnimationDirector]  (priority + context animation arbiter)
##   context/  : [FlowContextMachine]     (tag-based state machine)
##   actions/  : [FlowAction], [FlowActionQueue]  (actions and combo queue)
##
## Enabling the plugin only declares the optional project settings below.

const SETTING_DEBUG_ENABLED := "flow/debug_enabled"
const SETTING_TAG_SET := "flow/tag_set"


func _enter_tree() -> void:
	_ensure_setting(SETTING_DEBUG_ENABLED, false)
	_ensure_setting(SETTING_TAG_SET, "", {
		"name": SETTING_TAG_SET,
		"type": TYPE_STRING,
		"hint": PROPERTY_HINT_FILE,
		"hint_string": "*.tres,*.res",
	})


func _exit_tree() -> void:
	# Settings are left in place so the user's choices survive a disable/enable.
	pass


func _ensure_setting(name: String, default_value: Variant, property_info: Dictionary = {}) -> void:
	if not ProjectSettings.has_setting(name):
		ProjectSettings.set_setting(name, default_value)
	ProjectSettings.set_initial_value(name, default_value)
	ProjectSettings.add_property_info(property_info if not property_info.is_empty() else {
		"name": name,
		"type": typeof(default_value),
	})
