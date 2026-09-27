extends Control
class_name UpgradeShop
## Enkel butik för uppgraderingar. Öppnas från LevelComplete / DeathScreen.
## Använder SaveManager + UpgradeCatalog.

signal closed
signal purchase_made(upgrade_id: String, new_level: int)

signal skins_pressed

@onready var _bank_label: Label = $Panel/VBox/BankLabel
@onready var _list: VBoxContainer = $Panel/VBox/Scroll/List
@onready var _close_btn: Button = $Panel/VBox/CloseButton
@onready var _skins_btn: Button = $Panel/VBox/SkinsButton
@onready var _status_label: Label = $Panel/VBox/StatusLabel

## Dynamiskt skapade rader: upgrade_id -> row root
var _rows: Dictionary = {}


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _close_btn:
		_close_btn.pressed.connect(hide_shop)
	if _skins_btn:
		_skins_btn.pressed.connect(func () -> void: skins_pressed.emit())
	_build_rows()
	hide_shop()


func show_shop() -> void:
	visible = true
	refresh()
	if _close_btn:
		_close_btn.grab_focus()
	Log.p("[UpgradeShop] öppnad")


func hide_shop() -> void:
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func refresh() -> void:
	var bank: int = _bank()
	if _bank_label:
		_bank_label.text = "Bank:  %d coins" % bank
	if _status_label:
		_status_label.text = ""

	for id in UpgradeCatalog.ORDER:
		_refresh_row(str(id), bank)


# ===========================================================================
# UI build
# ===========================================================================

func _build_rows() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	_rows.clear()

	for id in UpgradeCatalog.ORDER:
		var upgrade_id: String = str(id)
		var row := _make_row(upgrade_id)
		_list.add_child(row)
		_rows[upgrade_id] = row


func _make_row(upgrade_id: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = upgrade_id
	row.add_theme_constant_override("separation", 10)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var info := VBoxContainer.new()
	info.name = "Info"
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_stretch_ratio = 2.0

	var name_lbl := Label.new()
	name_lbl.name = "Name"
	name_lbl.text = UpgradeCatalog.get_display_name(upgrade_id)
	name_lbl.add_theme_font_size_override("font_size", 20)
	name_lbl.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))
	info.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.name = "Desc"
	desc_lbl.text = UpgradeCatalog.get_description(upgrade_id)
	desc_lbl.add_theme_font_size_override("font_size", 14)
	desc_lbl.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(desc_lbl)

	var level_lbl := Label.new()
	level_lbl.name = "Level"
	level_lbl.add_theme_font_size_override("font_size", 16)
	level_lbl.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
	info.add_child(level_lbl)

	row.add_child(info)

	var right := VBoxContainer.new()
	right.name = "Right"
	right.custom_minimum_size = Vector2(140, 0)

	var cost_lbl := Label.new()
	cost_lbl.name = "Cost"
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.add_theme_font_size_override("font_size", 16)
	cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	right.add_child(cost_lbl)

	var buy_btn := Button.new()
	buy_btn.name = "Buy"
	buy_btn.text = "Buy"
	buy_btn.custom_minimum_size = Vector2(0, 40)
	buy_btn.pressed.connect(_on_buy_pressed.bind(upgrade_id))
	right.add_child(buy_btn)

	row.add_child(right)
	return row


func _refresh_row(upgrade_id: String, bank: int) -> void:
	if not _rows.has(upgrade_id):
		return
	var row: Node = _rows[upgrade_id]
	var level: int = _level(upgrade_id)
	var max_lv: int = UpgradeCatalog.get_max_level(upgrade_id)
	var maxed: bool = UpgradeCatalog.is_maxed(upgrade_id, level)
	var cost: int = UpgradeCatalog.get_cost(upgrade_id, level)

	var level_lbl: Label = row.get_node_or_null("Info/Level") as Label
	if level_lbl:
		level_lbl.text = "Level %d / %d" % [level, max_lv]

	var cost_lbl: Label = row.get_node_or_null("Right/Cost") as Label
	var buy_btn: Button = row.get_node_or_null("Right/Buy") as Button

	if maxed:
		if cost_lbl:
			cost_lbl.text = "MAX"
		if buy_btn:
			buy_btn.disabled = true
			buy_btn.text = "Maxed"
	else:
		if cost_lbl:
			cost_lbl.text = "%d coins" % cost
		if buy_btn:
			buy_btn.disabled = bank < cost
			buy_btn.text = "Buy"


func _on_buy_pressed(upgrade_id: String) -> void:
	var sm := _save()
	if sm == null:
		return
	if not sm.has_method("try_purchase_upgrade"):
		return
	if sm.try_purchase_upgrade(upgrade_id):
		var lv: int = int(sm.get_upgrade_level(upgrade_id)) if sm.has_method("get_upgrade_level") else 0
		if _status_label:
			_status_label.text = "Bought %s → level %d" % [
				UpgradeCatalog.get_display_name(upgrade_id), lv
			]
		purchase_made.emit(upgrade_id, lv)
		refresh()
	else:
		if _status_label:
			var level: int = _level(upgrade_id)
			if UpgradeCatalog.is_maxed(upgrade_id, level):
				_status_label.text = "Already maxed!"
			else:
				_status_label.text = "Not enough coins."


func _level(upgrade_id: String) -> int:
	var sm := _save()
	if sm and sm.has_method("get_upgrade_level"):
		return int(sm.get_upgrade_level(upgrade_id))
	return 0


func _bank() -> int:
	var sm := _save()
	if sm and sm.has_method("get_total_coins"):
		return int(sm.get_total_coins())
	return 0


func _save() -> Node:
	return get_node_or_null("/root/SaveManager")
