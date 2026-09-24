extends Control
class_name SkinSelect
## Välj / lås upp skins. Använder SaveManager + SkinCatalog.

signal closed
signal skin_changed(skin_id: String)

@onready var _bank_label: Label = $Panel/VBox/BankLabel
@onready var _list: VBoxContainer = $Panel/VBox/List
@onready var _status_label: Label = $Panel/VBox/StatusLabel
@onready var _close_btn: Button = $Panel/VBox/CloseButton

var _rows: Dictionary = {}


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _close_btn:
		_close_btn.pressed.connect(hide_select)
	_build_rows()
	hide_select()


func show_select() -> void:
	visible = true
	refresh()
	if _close_btn:
		_close_btn.grab_focus()
	print("[SkinSelect] öppnad")


func hide_select() -> void:
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func refresh() -> void:
	var bank: int = _bank()
	var equipped: String = _equipped()
	if _bank_label:
		_bank_label.text = "Bank:  %d coins" % bank
	if _status_label:
		_status_label.text = "Equipped: %s" % SkinCatalog.get_display_name(equipped)

	for id in SkinCatalog.ORDER:
		_refresh_row(str(id), bank, equipped)


func _build_rows() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	_rows.clear()
	for id in SkinCatalog.ORDER:
		var skin_id: String = str(id)
		var row := _make_row(skin_id)
		_list.add_child(row)
		_rows[skin_id] = row


func _make_row(skin_id: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = skin_id
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var swatch := ColorRect.new()
	swatch.name = "Swatch"
	swatch.custom_minimum_size = Vector2(48, 48)
	swatch.color = SkinCatalog.get_preview_color(skin_id)
	row.add_child(swatch)

	var info := VBoxContainer.new()
	info.name = "Info"
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var name_lbl := Label.new()
	name_lbl.name = "Name"
	name_lbl.text = SkinCatalog.get_display_name(skin_id)
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))
	info.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.name = "Desc"
	desc_lbl.text = SkinCatalog.get_description(skin_id)
	desc_lbl.add_theme_font_size_override("font_size", 14)
	desc_lbl.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	info.add_child(desc_lbl)

	var state_lbl := Label.new()
	state_lbl.name = "State"
	state_lbl.add_theme_font_size_override("font_size", 15)
	state_lbl.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
	info.add_child(state_lbl)

	row.add_child(info)

	var actions := VBoxContainer.new()
	actions.name = "Actions"
	actions.custom_minimum_size = Vector2(150, 0)

	var unlock_btn := Button.new()
	unlock_btn.name = "Unlock"
	unlock_btn.custom_minimum_size = Vector2(0, 36)
	unlock_btn.pressed.connect(_on_unlock.bind(skin_id))
	actions.add_child(unlock_btn)

	var equip_btn := Button.new()
	equip_btn.name = "Equip"
	equip_btn.custom_minimum_size = Vector2(0, 36)
	equip_btn.pressed.connect(_on_equip.bind(skin_id))
	actions.add_child(equip_btn)

	row.add_child(actions)
	return row


func _refresh_row(skin_id: String, bank: int, equipped: String) -> void:
	if not _rows.has(skin_id):
		return
	var row: Node = _rows[skin_id]
	var unlocked: bool = _is_unlocked(skin_id)
	var is_eq: bool = equipped == skin_id
	var cost: int = SkinCatalog.get_unlock_cost(skin_id)

	var state_lbl: Label = row.get_node_or_null("Info/State") as Label
	var unlock_btn: Button = row.get_node_or_null("Actions/Unlock") as Button
	var equip_btn: Button = row.get_node_or_null("Actions/Equip") as Button

	if is_eq:
		if state_lbl:
			state_lbl.text = "● EQUIPPED"
			state_lbl.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6))
	elif unlocked:
		if state_lbl:
			state_lbl.text = "Unlocked"
			state_lbl.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
	else:
		if state_lbl:
			state_lbl.text = "Locked — %d coins" % cost
			state_lbl.add_theme_color_override("font_color", Color(1.0, 0.7, 0.4))

	if unlock_btn:
		if unlocked or cost <= 0:
			unlock_btn.visible = false
		else:
			unlock_btn.visible = true
			unlock_btn.text = "Unlock (%d)" % cost
			unlock_btn.disabled = bank < cost

	if equip_btn:
		if not unlocked:
			equip_btn.visible = false
		elif is_eq:
			equip_btn.visible = true
			equip_btn.text = "Equipped"
			equip_btn.disabled = true
		else:
			equip_btn.visible = true
			equip_btn.text = "Equip"
			equip_btn.disabled = false


func _on_unlock(skin_id: String) -> void:
	var sm := _save()
	if sm == null or not sm.has_method("try_unlock_skin"):
		return
	if sm.try_unlock_skin(skin_id):
		if _status_label:
			_status_label.text = "Unlocked %s!" % SkinCatalog.get_display_name(skin_id)
		# Auto-equip ny skin
		if sm.has_method("try_equip_skin"):
			sm.try_equip_skin(skin_id)
		skin_changed.emit(skin_id)
		refresh()
	else:
		if _status_label:
			_status_label.text = "Could not unlock (not enough coins?)."


func _on_equip(skin_id: String) -> void:
	var sm := _save()
	if sm == null or not sm.has_method("try_equip_skin"):
		return
	if sm.try_equip_skin(skin_id):
		if _status_label:
			_status_label.text = "Equipped %s" % SkinCatalog.get_display_name(skin_id)
		skin_changed.emit(skin_id)
		refresh()
	else:
		if _status_label:
			_status_label.text = "Skin not unlocked."


func _is_unlocked(skin_id: String) -> bool:
	var sm := _save()
	if sm and sm.has_method("is_skin_unlocked"):
		return bool(sm.is_skin_unlocked(skin_id))
	return skin_id == "default"


func _equipped() -> String:
	var sm := _save()
	if sm and sm.has_method("get_equipped_skin"):
		return str(sm.get_equipped_skin())
	return "default"


func _bank() -> int:
	var sm := _save()
	if sm and sm.has_method("get_total_coins"):
		return int(sm.get_total_coins())
	return 0


func _save() -> Node:
	return get_node_or_null("/root/SaveManager")
