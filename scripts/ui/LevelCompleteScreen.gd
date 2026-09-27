extends Control
class_name LevelCompleteScreen
## Pausskärm efter nivå 5 / 10 / 15.
## Redo att utökas med uppgraderingar (slot under knappen).

signal continue_pressed
signal shop_pressed
signal skins_pressed
signal menu_pressed
signal shown(completed_level: int, score: int, coins: int)
signal screen_hidden

@onready var _title: Label = $Panel/VBox/TitleLabel
@onready var _level_label: Label = $Panel/VBox/LevelLabel
@onready var _score_label: Label = $Panel/VBox/ScoreLabel
@onready var _coins_label: Label = $Panel/VBox/CoinsLabel
@onready var _hint_label: Label = $Panel/VBox/HintLabel
@onready var _continue_btn: Button = $Panel/VBox/ContinueButton
@onready var _shop_btn: Button = $Panel/VBox/ShopButton
@onready var _skins_btn: Button = $Panel/VBox/SkinsButton
@onready var _menu_btn: Button = $Panel/VBox/MenuButton


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS

	if _continue_btn:
		_continue_btn.pressed.connect(_on_continue)
	if _shop_btn:
		_shop_btn.pressed.connect(_on_shop)
	if _skins_btn:
		_skins_btn.pressed.connect(_on_skins)
	if _menu_btn:
		_menu_btn.pressed.connect(_on_menu)

	hide_screen()


## Visa resultat efter avklarad nivå (completed_level = 5, 10 eller 15).
func show_break(completed_level: int, score: int, coins: int, next_level: int = -1) -> void:
	var next: int = next_level if next_level > 0 else completed_level + 1

	if _title:
		_title.text = "LEVEL COMPLETE!"
	if _level_label:
		_level_label.text = "You cleared level %d" % completed_level
	if _score_label:
		_score_label.text = "Score:  %d" % score
	if _coins_label:
		_coins_label.text = "Coins:  %d" % coins
	if _hint_label:
		if completed_level >= 15:
			_hint_label.text = "Max speed from here — score chase!\n10 s speed ramp after Continue."
		else:
			_hint_label.text = "Next: level %d\n10 s speed ramp after Continue." % next

	visible = true
	if _continue_btn:
		_continue_btn.grab_focus()

	shown.emit(completed_level, score, coins)
	Log.p("[LevelCompleteScreen] break efter level ", completed_level)


func hide_screen() -> void:
	visible = false
	screen_hidden.emit()


func is_open() -> bool:
	return visible


func _on_continue() -> void:
	Log.p("[LevelCompleteScreen] Fortsätt")
	continue_pressed.emit()


func _on_shop() -> void:
	Log.p("[LevelCompleteScreen] Öppna shop")
	shop_pressed.emit()


func _on_skins() -> void:
	Log.p("[LevelCompleteScreen] Öppna skins")
	skins_pressed.emit()


func _on_menu() -> void:
	Log.p("[LevelCompleteScreen] Till meny")
	menu_pressed.emit()
