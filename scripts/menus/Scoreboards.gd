extends Control
## Visar tre highscores: Raw / Session / Absolute (brief).

const MENU_SCENE := "res://scenes/menus/MainMenu.tscn"

@onready var _raw_value: Label = $Center/Panel/VBox/RawRow/Value
@onready var _session_value: Label = $Center/Panel/VBox/SessionRow/Value
@onready var _absolute_value: Label = $Center/Panel/VBox/AbsoluteRow/Value
@onready var _back_btn: Button = $Center/Panel/VBox/BackButton
@onready var _hint: Label = $Center/Panel/VBox/HintLabel


func _ready() -> void:
	if _back_btn:
		_back_btn.pressed.connect(_on_back)
		_back_btn.grab_focus()
	_refresh()
	Log.p("[Scoreboards] visad")


func _refresh() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	var raw := 0
	var session := 0
	var absolute := 0
	if sm:
		if sm.has_method("get_highscore_raw"):
			raw = int(sm.get_highscore_raw())
		if sm.has_method("get_highscore_session"):
			session = int(sm.get_highscore_session())
		if sm.has_method("get_highscore_absolute"):
			absolute = int(sm.get_highscore_absolute())

	if _raw_value:
		_raw_value.text = str(raw)
	if _session_value:
		_session_value.text = str(session)
	if _absolute_value:
		_absolute_value.text = str(absolute)


func _on_back() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
