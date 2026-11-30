extends Control
## Inställningar — ljudkategorier, vibration, kontrolltyp.
## Sparar via SaveManager.

const MENU_SCENE := "res://scenes/menus/MainMenu.tscn"
const IAP_SHOP_SCENE := "res://scenes/menus/IAPShop.tscn"

## category key → display label
const VOL_ROWS: Array = [
	["music", "Music"],
	["jump", "Jump"],
	["roll", "Roll / Slide"],
	["lane", "Lane swipe"],
	["coin", "Battery"],
	["powerup", "Power-ups"],
	["death", "Death"],
	["ui", "UI click"],
	["ambient", "Underground amb."],
]

@onready var _sound_check: CheckButton = $Center/Panel/Scroll/VBox/SoundRow/Check
@onready var _vib_check: CheckButton = $Center/Panel/Scroll/VBox/VibRow/Check
@onready var _control_option: OptionButton = $Center/Panel/Scroll/VBox/ControlRow/Option
@onready var _vol_box: VBoxContainer = $Center/Panel/Scroll/VBox/VolumeBox
@onready var _shop_btn: Button = $Center/Panel/Scroll/VBox/ShopButton
@onready var _restore_btn: Button = $Center/Panel/Scroll/VBox/RestoreButton
@onready var _back_btn: Button = $Center/Panel/Scroll/VBox/BackButton
@onready var _status: Label = $Center/Panel/Scroll/VBox/StatusLabel

var _sliders: Dictionary = {} # category -> HSlider
var _value_labels: Dictionary = {} # category -> Label


func _ready() -> void:
	if _control_option:
		_control_option.clear()
		_control_option.add_item("Swipe", 0)
		_control_option.add_item("Buttons (soon)", 1)

	_build_volume_rows()
	_load_into_ui()

	if _sound_check:
		_sound_check.toggled.connect(_on_sound_toggled)
	if _vib_check:
		_vib_check.toggled.connect(_on_vib_toggled)
	if _control_option:
		_control_option.item_selected.connect(_on_control_selected)
	if _shop_btn:
		_shop_btn.pressed.connect(_on_shop)
	if _restore_btn:
		_restore_btn.pressed.connect(_on_restore)
	# Release: no IAP shop / restore (mock billing only).
	if (not OS.is_debug_build() or "--force-release-ui" in OS.get_cmdline_user_args()):
		if _shop_btn:
			_shop_btn.visible = false
		if _restore_btn:
			_restore_btn.visible = false
	_add_privacy_button()
	if _back_btn:
		_back_btn.pressed.connect(_on_back)
		_back_btn.grab_focus()

	Log.p("[Options] ready with volume sliders")


## "Privacy options" (UMP): only shown when AdManager says the form is required.
func _add_privacy_button() -> void:
	var am := get_node_or_null("/root/AdManager")
	if am == null or not am.has_method("is_privacy_options_required"):
		return
	if not bool(am.is_privacy_options_required()) or _back_btn == null:
		return
	var b := Button.new()
	b.name = "PrivacyButton"
	b.text = "Privacy options"
	b.custom_minimum_size = _back_btn.custom_minimum_size
	b.pressed.connect(func() -> void: am.show_privacy_options())
	var box := _back_btn.get_parent()
	box.add_child(b)
	box.move_child(b, _back_btn.get_index())


func _build_volume_rows() -> void:
	if _vol_box == null:
		return
	for c in _vol_box.get_children():
		c.queue_free()
	_sliders.clear()
	_value_labels.clear()

	var title := Label.new()
	title.text = "VOLUME LEVELS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.5, 0.9, 1.0))
	_vol_box.add_child(title)

	var hint := Label.new()
	hint.text = "Tune each SFX while testing — changes save instantly."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.65, 0.75, 0.85))
	_vol_box.add_child(hint)

	for row in VOL_ROWS:
		var cat: String = str(row[0])
		var label_txt: String = str(row[1])
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var lab := Label.new()
		lab.text = label_txt
		lab.custom_minimum_size = Vector2(140, 0)
		lab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		lab.add_theme_font_size_override("font_size", 16)
		h.add_child(lab)

		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.02
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size = Vector2(180, 28)
		h.add_child(slider)

		var val := Label.new()
		val.custom_minimum_size = Vector2(42, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.add_theme_font_size_override("font_size", 14)
		val.text = "0%"
		h.add_child(val)

		_vol_box.add_child(h)
		_sliders[cat] = slider
		_value_labels[cat] = val
		slider.value_changed.connect(_on_vol_changed.bind(cat))


func _load_into_ui() -> void:
	var sm := _save()
	if sm == null:
		return
	if _sound_check:
		_sound_check.set_pressed_no_signal(bool(sm.sound_enabled) if "sound_enabled" in sm else true)
	if _vib_check:
		_vib_check.set_pressed_no_signal(bool(sm.vibration_enabled) if "vibration_enabled" in sm else true)
	if _control_option:
		var ct: String = str(sm.get_control_type()) if sm.has_method("get_control_type") else "swipe"
		_control_option.select(1 if ct == "buttons" else 0)
	for cat in _sliders.keys():
		var v: float = 0.8
		if sm.has_method("get_audio_volume"):
			v = float(sm.get_audio_volume(cat))
		var slider: HSlider = _sliders[cat]
		slider.set_value_no_signal(v)
		_update_val_label(cat, v)
	if _status:
		_status.text = ""


func _update_val_label(cat: String, v: float) -> void:
	if _value_labels.has(cat):
		(_value_labels[cat] as Label).text = "%d%%" % int(round(v * 100.0))


func _on_vol_changed(value: float, cat: String) -> void:
	_update_val_label(cat, value)
	var sm := _save()
	if sm and sm.has_method("set_audio_volume"):
		sm.set_audio_volume(cat, value)
	# Preview the sound so user can hear the new level
	_preview_category(cat)
	if _status:
		_status.text = "%s → %d%%" % [cat.capitalize(), int(round(value * 100.0))]


func _preview_category(cat: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	match cat:
		"jump":
			if am.has_method("play_jump"):
				am.play_jump()
		"roll":
			if am.has_method("play_roll"):
				am.play_roll()
		"lane":
			if am.has_method("play_lane"):
				am.play_lane()
		"coin":
			if am.has_method("play_coin_combo"):
				am.play_coin_combo(randi() % 8)
			elif am.has_method("play_coin"):
				am.play_coin()
		"powerup":
			if am.has_method("play_powerup"):
				am.play_powerup()
		"death":
			# Don't fade music on preview — play raw key
			if am.has_method("play_sfx_by_name"):
				# Use internal play without music fade if possible
				pass
			if am.has_method("_play_sfx"):
				pass
			# Soft preview via near_miss instead of full death
			if am.has_method("play_near_miss"):
				am.play_near_miss()
		"ui":
			if am.has_method("play_ui_click"):
				am.play_ui_click()
		"music", "ambient":
			pass
		_:
			pass


func _ui_click() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_ui_click"):
		am.play_ui_click()


func _on_sound_toggled(pressed: bool) -> void:
	var sm := _save()
	if sm and sm.has_method("set_sound_enabled"):
		sm.set_sound_enabled(pressed)
	if pressed:
		_ui_click()
	if _status:
		_status.text = "Sound: %s" % ("on" if pressed else "off")


func _on_vib_toggled(pressed: bool) -> void:
	_ui_click()
	var sm := _save()
	if sm and sm.has_method("set_vibration_enabled"):
		sm.set_vibration_enabled(pressed)
	if pressed and sm and sm.has_method("try_vibrate"):
		sm.try_vibrate(50)
	if _status:
		_status.text = "Vibration: %s" % ("on" if pressed else "off")


func _on_control_selected(index: int) -> void:
	_ui_click()
	var sm := _save()
	var type: String = "buttons" if index == 1 else "swipe"
	if sm and sm.has_method("set_control_type"):
		sm.set_control_type(type)
	if _status:
		if type == "buttons":
			_status.text = "Buttons saved (UI coming later — swipe works until then)."
		else:
			_status.text = "Controls: Swipe"


func _on_shop() -> void:
	_ui_click()
	get_tree().change_scene_to_file(IAP_SHOP_SCENE)


func _on_restore() -> void:
	_ui_click()
	var iap := get_node_or_null("/root/IAPManager")
	if iap == null or not iap.has_method("restore_purchases"):
		if _status:
			_status.text = "IAPManager missing"
		return
	if not iap.restore_finished.is_connected(_on_restore_finished):
		iap.restore_finished.connect(_on_restore_finished, CONNECT_ONE_SHOT)
	if _status:
		_status.text = "Restoring purchases…"
	iap.restore_purchases()


func _on_restore_finished(restored_ids: Array) -> void:
	if _status:
		if restored_ids.is_empty():
			_status.text = "No purchases to restore."
		else:
			_status.text = "Restored: %s" % ", ".join(restored_ids)


func _on_back() -> void:
	_ui_click()
	get_tree().change_scene_to_file(MENU_SCENE)


func _save() -> Node:
	return get_node_or_null("/root/SaveManager")
