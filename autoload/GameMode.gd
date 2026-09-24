extends Node
## Autoload: selected run mode between MainMenu and Game3D.

const MODE_CASUAL := "casual"
const MODE_HARDCORE := "hardcore"

signal mode_changed(mode: String)

var current_mode: String = MODE_CASUAL


func set_mode(mode: String) -> void:
	if mode != MODE_CASUAL and mode != MODE_HARDCORE:
		mode = MODE_CASUAL
	current_mode = mode
	mode_changed.emit(current_mode)
	print("[GameMode] ", current_mode)


func is_hardcore() -> bool:
	return current_mode == MODE_HARDCORE


func is_casual() -> bool:
	return not is_hardcore()
