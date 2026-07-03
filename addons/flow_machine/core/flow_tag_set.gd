@tool
@icon("res://addons/flow_machine/icons/tag_set.svg")
extends Resource
class_name FlowTagSet

## The project's shared vocabulary of context tags (grounded, airborne, hanging, ...).
##
## Point the `flow/tag_set` project setting at this resource and every tag field across Flow becomes a
## dropdown of these tags. It still lets you type a new one, so it only removes retyping and silent typos.

const SETTING_TAG_SET := "flow/tag_set"

@export var tags: Array[StringName] = []


func has_tag(tag: StringName) -> bool:
	return tag in tags


## Comma-separated tags for enum-suggestion hint strings.
func as_hint_string() -> String:
	var parts := PackedStringArray()
	for t in tags:
		if String(t) != "":
			parts.append(String(t))
	return ",".join(parts)


# --- Project resolution and inspector helpers ---

## Loads the tag set named by the `flow/tag_set` setting, or null if unset or invalid.
static func get_project_tag_set() -> FlowTagSet:
	var path := String(ProjectSettings.get_setting(SETTING_TAG_SET, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var res := load(path)
	return res if res is FlowTagSet else null


static func project_hint_string() -> String:
	var ts := get_project_tag_set()
	return ts.as_hint_string() if ts else ""


## Turns a scalar StringName property into a tag dropdown. Call from _validate_property.
static func apply_scalar_hint(property: Dictionary, field: String) -> void:
	if property.name != field:
		return
	var hint := project_hint_string()
	if hint == "":
		return
	property.hint = PROPERTY_HINT_ENUM_SUGGESTION
	property.hint_string = hint


## Turns an Array[StringName] property into per-element tag dropdowns. Call from _validate_property.
static func apply_array_hint(property: Dictionary, field: String) -> void:
	if property.name != field:
		return
	var hint := project_hint_string()
	if hint == "":
		return
	property.hint = PROPERTY_HINT_TYPE_STRING
	property.hint_string = "%d/%d:%s" % [TYPE_STRING_NAME, PROPERTY_HINT_ENUM_SUGGESTION, hint]
