extends Control
## Lista alla achievements och om de är upplåsta.

const MENU_SCENE := "res://scenes/menus/MainMenu.tscn"

@onready var _list: VBoxContainer = $Center/Panel/VBox/Scroll/List
@onready var _back_btn: Button = $Center/Panel/VBox/BackButton
@onready var _summary: Label = $Center/Panel/VBox/SummaryLabel


func _ready() -> void:
	if _back_btn:
		_back_btn.pressed.connect(_on_back)
		_back_btn.grab_focus()
	_rebuild()


func _rebuild() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()

	var am := _am()
	var unlocked_count := 0
	var total := 0
	var ids: PackedStringArray = PackedStringArray()
	if am and am.has_method("get_all_ids"):
		ids = am.get_all_ids()
	else:
		ids = PackedStringArray()

	for id in ids:
		total += 1
		var unlocked: bool = am.is_unlocked(id) if am and am.has_method("is_unlocked") else false
		if unlocked:
			unlocked_count += 1
		var def: Dictionary = am.get_def(id) if am and am.has_method("get_def") else {}
		var progress: int = am.get_progress(id) if am and am.has_method("get_progress") else 0
		var target: int = am.get_target(id) if am and am.has_method("get_target") else 1
		_list.add_child(_make_row(str(def.get("title", id)), str(def.get("description", "")), unlocked, progress, target))

	if _summary:
		_summary.text = "Unlocked: %d / %d" % [unlocked_count, total]


func _make_row(title: String, desc: String, unlocked: bool, progress: int, target: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var mark := Label.new()
	mark.custom_minimum_size = Vector2(36, 0)
	mark.text = "★" if unlocked else "○"
	mark.add_theme_font_size_override("font_size", 28)
	mark.add_theme_color_override("font_color", Color(1, 0.85, 0.3) if unlocked else Color(0.5, 0.55, 0.65))
	row.add_child(mark)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0) if unlocked else Color(0.75, 0.78, 0.85))
	info.add_child(t)

	var d := Label.new()
	d.text = desc
	d.add_theme_font_size_override("font_size", 14)
	d.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(d)

	var p := Label.new()
	if unlocked:
		p.text = "DONE"
		p.add_theme_color_override("font_color", Color(0.5, 0.95, 0.6))
	else:
		p.text = "Progress: %d / %d" % [mini(progress, target), target]
		p.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0))
	p.add_theme_font_size_override("font_size", 14)
	info.add_child(p)

	row.add_child(info)
	return row


func _on_back() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


func _am() -> Node:
	return get_node_or_null("/root/AchievementManager")
