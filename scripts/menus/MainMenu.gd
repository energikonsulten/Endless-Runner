extends Control
## Main menu — Play opens Casual / Hardcore mode select → Game3D.

const GAME_SCENE := "res://scenes/main/Game3D.tscn"
const _SafeArea := preload("res://scripts/ui/SafeAreaHelper.gd")
const GAME_2D_SCENE := "res://scenes/main/Game.tscn"
const SCOREBOARDS_SCENE := "res://scenes/menus/Scoreboards.tscn"
const OPTIONS_SCENE := "res://scenes/menus/Options.tscn"
const ACHIEVEMENTS_SCENE := "res://scenes/menus/AchievementsScreen.tscn"
const IAP_SHOP_SCENE := "res://scenes/menus/IAPShop.tscn"

@onready var _title: Label = $Center/Panel/VBox/TitleLabel
@onready var _bank_label: Label = $Center/Panel/VBox/BankLabel
@onready var _highscore_label: Label = $Center/Panel/VBox/HighscoreLabel
@onready var _play_btn: Button = $Center/Panel/VBox/PlayButton
@onready var _upgrades_btn: Button = $Center/Panel/VBox/UpgradesButton
@onready var _skins_btn: Button = $Center/Panel/VBox/SkinsButton
@onready var _shop_btn: Button = $Center/Panel/VBox/ShopButton
@onready var _scoreboards_btn: Button = $Center/Panel/VBox/ScoreboardsButton
@onready var _achievements_btn: Button = $Center/Panel/VBox/AchievementsButton
@onready var _settings_btn: Button = $Center/Panel/VBox/SettingsButton
@onready var _status_label: Label = $Center/Panel/VBox/StatusLabel
@onready var _upgrade_shop: Control = $UpgradeShop
@onready var _skin_select: Control = $SkinSelect
@onready var _mode_select: Control = $ModeSelect
@onready var _mode_casual_btn: Button = $ModeSelect/Panel/VBox/CasualButton
@onready var _mode_hardcore_btn: Button = $ModeSelect/Panel/VBox/HardcoreButton
@onready var _mode_back_btn: Button = $ModeSelect/Panel/VBox/BackButton
@onready var _mode_desc: Label = $ModeSelect/Panel/VBox/DescLabel


func _ready() -> void:
	# Living cyber city BG handles atmosphere; existing accent bar breathes
	var accent := get_node_or_null("Accent") as ColorRect
	if accent:
		accent.color = Color(0.2, 0.9, 1.0, 0.9)
		var tw := create_tween()
		tw.set_loops()
		tw.set_trans(Tween.TRANS_SINE)
		tw.set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(accent, "color:a", 0.55, 1.4)
		tw.tween_property(accent, "color:a", 0.95, 1.4)
	_style_premium_panel()
	_apply_safe_area()
	if _play_btn:
		_play_btn.pressed.connect(_on_play)
	if _upgrades_btn:
		_upgrades_btn.pressed.connect(_on_upgrades)
	if _skins_btn:
		_skins_btn.pressed.connect(_on_skins)
	if _shop_btn:
		_shop_btn.pressed.connect(_on_iap_shop)
	if _scoreboards_btn:
		_scoreboards_btn.pressed.connect(_on_scoreboards)
		_scoreboards_btn.disabled = false
		_scoreboards_btn.text = "Scoreboards"
	if _achievements_btn:
		_achievements_btn.pressed.connect(_on_achievements)
	if _settings_btn:
		_settings_btn.pressed.connect(_on_settings)
		_settings_btn.disabled = false
		_settings_btn.text = "Settings"

	if _mode_casual_btn:
		_mode_casual_btn.pressed.connect(_on_mode_casual)
	if _mode_hardcore_btn:
		_mode_hardcore_btn.pressed.connect(_on_mode_hardcore)
	if _mode_back_btn:
		_mode_back_btn.pressed.connect(_hide_mode_select)

	# UI click on all primary buttons
	for b in [
		_play_btn, _upgrades_btn, _skins_btn, _shop_btn, _scoreboards_btn,
		_achievements_btn, _settings_btn, _mode_casual_btn, _mode_hardcore_btn, _mode_back_btn
	]:
		if b and not b.pressed.is_connected(_ui_click):
			b.pressed.connect(_ui_click)
	_hide_mode_select()

	if _upgrade_shop:
		if _upgrade_shop.has_method("hide_shop"):
			_upgrade_shop.hide_shop()
		if _upgrade_shop.has_signal("skins_pressed"):
			_upgrade_shop.skins_pressed.connect(_on_skins)
		if _upgrade_shop.has_signal("closed"):
			_upgrade_shop.closed.connect(_refresh_stats)
	if _skin_select:
		if _skin_select.has_method("hide_select"):
			_skin_select.hide_select()
		if _skin_select.has_signal("closed"):
			_skin_select.closed.connect(_refresh_stats)
		if _skin_select.has_signal("skin_changed"):
			_skin_select.skin_changed.connect(func (_id: String) -> void: _refresh_stats())

	_refresh_stats()
	if _play_btn:
		_play_btn.grab_focus()
	var sm0 := _save()
	if sm0 and sm0.has_method("apply_settings"):
		sm0.apply_settings()

	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("set_screen"):
		an.set_screen("main_menu")

	print("[MainMenu] ready — living BG bank=", _bank(), " BEST=", _highscore_best())
	# Menu music bed (LoadingScreen may already have started it)
	var am_menu := get_node_or_null("/root/AudioManager")
	if am_menu and am_menu.has_method("play_menu_music"):
		am_menu.play_menu_music()
	# Warm Game3D + character assets in background so Casual/Hardcore starts faster
	call_deferred("_begin_game_warmup")
	# QA safety net: buttons exist; skip mode-select (Casual unless --hardcore)
	if _cli_wants_qa():
		var hardcore := _cli_wants_hardcore()
		print("[MainMenu] QA safety → ", "Hardcore" if hardcore else "Casual", " (skip mode-select)")
		_start_game(hardcore)


func _apply_safe_area() -> void:
	# Existing top accent + centered panel; background stays full-bleed (immersive).
	var extra := _SafeArea.insets(self)
	_SafeArea.pad_control(get_node_or_null("Accent") as Control, extra)
	_SafeArea.pad_control(get_node_or_null("Center") as Control, extra)


func _style_premium_panel() -> void:
	var panel := get_node_or_null("Center/Panel") as PanelContainer
	if panel:
		var sb := StyleBoxFlat.new()
		# Lighter glass — art shows through; outline keeps text readable
		sb.bg_color = Color(0.04, 0.05, 0.12, 0.50)
		sb.set_border_width_all(2)
		sb.border_color = Color(0.3, 0.95, 1.0, 0.7)
		sb.set_corner_radius_all(14)
		sb.content_margin_left = 28
		sb.content_margin_right = 28
		sb.content_margin_top = 22
		sb.content_margin_bottom = 22
		sb.shadow_color = Color(0.05, 0.6, 1.0, 0.28)
		sb.shadow_size = 14
		panel.add_theme_stylebox_override("panel", sb)
	var mode_panel := get_node_or_null("ModeSelect/Panel") as PanelContainer
	if mode_panel:
		var msb := StyleBoxFlat.new()
		msb.bg_color = Color(0.06, 0.04, 0.14, 0.68)
		msb.set_border_width_all(2)
		msb.border_color = Color(1.0, 0.25, 0.7, 0.6)
		msb.set_corner_radius_all(14)
		msb.content_margin_left = 20
		msb.content_margin_right = 20
		msb.content_margin_top = 18
		msb.content_margin_bottom = 18
		mode_panel.add_theme_stylebox_override("panel", msb)
	if _title:
		_title.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0, 1.0))
		_title.add_theme_color_override("font_outline_color", Color(0.08, 0.2, 0.4, 0.95))
		_title.add_theme_constant_override("outline_size", 8)
	# Readable text over lighter glass
	for lab in [_bank_label, _highscore_label, _status_label]:
		if lab:
			lab.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.1, 0.9))
			lab.add_theme_constant_override("outline_size", 4)
	if _play_btn:
		_style_button(_play_btn, Color(0.12, 0.55, 0.75), Color(0.25, 0.95, 1.0), 30)
	for b in [_upgrades_btn, _skins_btn, _shop_btn, _scoreboards_btn, _achievements_btn, _settings_btn]:
		if b:
			_style_button(b, Color(0.1, 0.12, 0.22), Color(0.35, 0.85, 1.0), 22)
	# Scene already labels ▶ CASUAL (cyan) vs ⚡ HARDCORE (red) — keep that split
	if _mode_casual_btn:
		_style_button(_mode_casual_btn, Color(0.05, 0.16, 0.26), Color(0.25, 0.95, 1.0), 28)
		_mode_casual_btn.add_theme_color_override("font_color", Color(0.45, 0.95, 1.0, 1.0))
		_mode_casual_btn.add_theme_color_override("font_hover_color", Color(0.75, 1.0, 1.0, 1.0))
	if _mode_hardcore_btn:
		_style_button(_mode_hardcore_btn, Color(0.16, 0.03, 0.06), Color(1.0, 0.28, 0.32), 28)
		_mode_hardcore_btn.add_theme_color_override("font_color", Color(1.0, 0.45, 0.5, 1.0))
		_mode_hardcore_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.65, 0.62, 1.0))
	if _mode_back_btn:
		_style_button(_mode_back_btn, Color(0.12, 0.1, 0.2), Color(1.0, 0.3, 0.75), 20)


func _style_button(btn: Button, bg: Color, accent: Color, font_size: int) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.set_border_width_all(2)
	normal.border_color = accent
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.15)
	hover.border_color = accent.lightened(0.2)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))


func _refresh_stats() -> void:
	if _bank_label:
		_bank_label.text = "BANK  %d" % _bank()
	if _highscore_label:
		var sm := _save()
		var hc := 0
		if sm and sm.has_method("get_highscore_hardcore"):
			hc = int(sm.get_highscore_hardcore())
		_highscore_label.text = "BEST  %d   ·   HC  %d" % [_highscore_best(), hc]
	if _status_label:
		_status_label.text = ""


func _ui_click() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_ui_click"):
		am.play_ui_click()


func _on_play() -> void:
	_show_mode_select()


func _show_mode_select() -> void:
	if _mode_select:
		_mode_select.visible = true
		if _mode_desc:
			var sm := _save()
			var hc := 0
			var best := _highscore_best()
			if sm and sm.has_method("get_highscore_hardcore"):
				hc = int(sm.get_highscore_hardcore())
			_mode_desc.text = "Neon city · dual floors · robot runner\n\nCASUAL  best %d\nBalanced speed · normal lives\n\nHARDCORE  best %d\nFaster · darker · rare lives" % [best, hc]
		if _mode_casual_btn:
			_mode_casual_btn.grab_focus()
	print("[MainMenu] mode select open")


func _hide_mode_select() -> void:
	if _mode_select:
		_mode_select.visible = false
	if _play_btn:
		_play_btn.grab_focus()


func _on_mode_casual() -> void:
	_start_game(false)


func _on_mode_hardcore() -> void:
	_start_game(true)


const _WARM_PATHS: PackedStringArray = [
	"res://scenes/main/Game3D.tscn",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Running_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Jump_Over_Obstacle_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Jump_and_Roll_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Knock_Down_1_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_RunFast_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Turn_Left_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Turn_Right_withSkin.glb",
]

var _warm_i: int = 0
var _game_packed: PackedScene = null


func _begin_game_warmup() -> void:
	_warm_i = 0
	set_process(true)
	# Kick first resource immediately
	_request_next_warm()


func _request_next_warm() -> void:
	while _warm_i < _WARM_PATHS.size():
		var path: String = _WARM_PATHS[_warm_i]
		_warm_i += 1
		if not ResourceLoader.exists(path):
			continue
		var err := ResourceLoader.load_threaded_request(path, "", true)
		if err != OK:
			# Fallback: may already be loading
			continue
		return
	set_process(false)


func _process(_delta: float) -> void:
	if _warm_i <= 0 and _WARM_PATHS.is_empty():
		return
	# Advance through warm queue when current finishes (or immediately if done)
	var prev_i: int = maxi(_warm_i - 1, 0)
	if prev_i < _WARM_PATHS.size():
		var path: String = _WARM_PATHS[prev_i]
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res: Resource = ResourceLoader.load_threaded_get(path)
			if path == GAME_SCENE and res is PackedScene:
				_game_packed = res as PackedScene
	if _warm_i >= _WARM_PATHS.size():
		set_process(false)
		print("[MainMenu] game warmup complete")
		return
	_request_next_warm()


func _start_game(hardcore: bool) -> void:
	var gm := get_node_or_null("/root/GameMode")
	if gm and gm.has_method("set_mode"):
		gm.set_mode("hardcore" if hardcore else "casual")
	var mode_name := "hardcore" if hardcore else "casual"
	print("[MainMenu] Play → Game3D (", mode_name, ")")
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event("menu_action", {"screen": "main_menu", "action": "play_3d", "game_mode": mode_name})
	if _status_label:
		_status_label.text = "Loading…"
	# Full-screen loading overlay while Game3D instantiates
	_show_menu_loading("LOADING %s…" % mode_name.to_upper())
	# One frame so overlay paints, then switch
	await get_tree().process_frame
	if _game_packed == null:
		var st := ResourceLoader.load_threaded_get_status(GAME_SCENE)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res: Resource = ResourceLoader.load_threaded_get(GAME_SCENE)
			if res is PackedScene:
				_game_packed = res as PackedScene
	if _game_packed == null and ResourceLoader.exists(GAME_SCENE):
		_game_packed = load(GAME_SCENE) as PackedScene
	if _game_packed:
		get_tree().change_scene_to_packed(_game_packed)
	else:
		get_tree().change_scene_to_file(GAME_SCENE)


func _show_menu_loading(msg: String) -> void:
	var existing := get_node_or_null("MenuLoading") as CanvasLayer
	if existing:
		existing.visible = true
		return
	var layer := CanvasLayer.new()
	layer.name = "MenuLoading"
	layer.layer = 100
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.08, 0.94)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)
	var lab := Label.new()
	lab.text = msg
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.add_theme_font_size_override("font_size", 30)
	lab.add_theme_color_override("font_color", Color(0.35, 0.95, 1.0))
	vbox.add_child(lab)
	var sub := Label.new()
	sub.text = "Please wait…"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
	vbox.add_child(sub)
	add_child(layer)


func _on_upgrades() -> void:
	if _skin_select and _skin_select.has_method("is_open") and _skin_select.is_open():
		_skin_select.hide_select()
	if _upgrade_shop and _upgrade_shop.has_method("show_shop"):
		_upgrade_shop.show_shop()


func _on_skins() -> void:
	if _upgrade_shop and _upgrade_shop.has_method("is_open") and _upgrade_shop.is_open():
		_upgrade_shop.hide_shop()
	if _skin_select and _skin_select.has_method("show_select"):
		_skin_select.show_select()


func _on_iap_shop() -> void:
	print("[MainMenu] IAP Butik")
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event("menu_action", {"screen": "main_menu", "action": "iap_shop"})
	get_tree().change_scene_to_file(IAP_SHOP_SCENE)


func _on_scoreboards() -> void:
	print("[MainMenu] Scoreboards")
	get_tree().change_scene_to_file(SCOREBOARDS_SCENE)


func _on_achievements() -> void:
	print("[MainMenu] Achievements")
	get_tree().change_scene_to_file(ACHIEVEMENTS_SCENE)


func _on_settings() -> void:
	print("[MainMenu] Options")
	get_tree().change_scene_to_file(OPTIONS_SCENE)


func _bank() -> int:
	var sm := _save()
	if sm and sm.has_method("get_total_coins"):
		return int(sm.get_total_coins())
	return 0


func _highscore_best() -> int:
	var sm := _save()
	if sm == null:
		return 0
	var a := int(sm.get_highscore_absolute()) if sm.has_method("get_highscore_absolute") else 0
	var s := int(sm.get_highscore_session()) if sm.has_method("get_highscore_session") else 0
	var r := int(sm.get_highscore_raw()) if sm.has_method("get_highscore_raw") else 0
	return maxi(a, maxi(s, r))


func _save() -> Node:
	return get_node_or_null("/root/SaveManager")


func _cli_wants_qa() -> bool:
	for arg in OS.get_cmdline_user_args():
		var a := str(arg).strip_edges().to_lower()
		if a == "--qa" or a == "--god":
			return true
	return false


func _cli_wants_hardcore() -> bool:
	for arg in OS.get_cmdline_user_args():
		var a := str(arg).strip_edges().to_lower()
		if a == "--hardcore":
			return true
	return false
