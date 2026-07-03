@tool
@icon("res://addons/flow_machine/icons/log.svg")
extends RefCounted
class_name FlowLog

## Optional logger gated by the `flow/debug_enabled` project setting. Flow code never prints unless it
## is on, so a shipped game stays silent by default.
##
## [codeblock]
## FlowLog.from(get_script(), "animation started: %s" % name)
## [/codeblock]

const SETTING_DEBUG_ENABLED := "flow/debug_enabled"

# Tri-state cache: -1 unresolved, 0 off, 1 on. Avoids reading ProjectSettings on every call.
static var _enabled := -1


## Prints a timestamped, name-prefixed message. No-op unless logging is enabled.
static func from(script: Object, message: String) -> void:
	if not is_enabled():
		return
	print("[%s][%s] %s" % [str(Time.get_ticks_msec()), _script_name(script), message])


## Logs a standard init line. No-op unless logging is enabled.
static func init_for(script: Object) -> void:
	from(script, "initializing...")


## True when Flow logging is active. Resolves the project setting lazily on first call.
static func is_enabled() -> bool:
	if _enabled == -1:
		var value: bool = bool(ProjectSettings.get_setting(SETTING_DEBUG_ENABLED, false))
		_enabled = 1 if value else 0
	return _enabled == 1


## Forces logging on or off at runtime, bypassing the cached setting.
static func set_enabled(value: bool) -> void:
	_enabled = 1 if value else 0


static func _script_name(script: Object) -> String:
	if script and script.has_method("get_global_name"):
		var n: String = script.get_global_name()
		if n != "":
			return n
	return "Flow"
