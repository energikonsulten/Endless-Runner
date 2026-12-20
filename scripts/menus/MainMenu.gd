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
		_shop_btn.visible = not (not OS.is_debug_build() or "--force-release-ui" in OS.get_cmdline_user_args())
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

	_setup_daily_panel()
	_refresh_stats()
	if _play_btn:
		_play_btn.grab_focus()
	var sm0 := _save()
	if sm0 and sm0.has_method("apply_settings"):
		sm0.apply_settings()

	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("set_screen"):
		an.set_screen("main_menu")

	Log.p("[MainMenu] ready — living BG bank=", _bank(), " BEST=", _highscore_best())
	# Menu music bed (LoadingScreen may already have started it)
	var am_menu := get_node_or_null("/root/AudioManager")
	if am_menu and am_menu.has_method("play_menu_music"):
		am_menu.play_menu_music()
	# Warm Game3D + character assets in background so Casual/Hardcore starts faster
	call_deferred("_begin_game_warmup")
	# QA safety net: buttons exist; skip mode-select (Casual unless --hardcore)
	if OS.is_debug_build() and not _cli_wants_qa() and "--store-shots" in OS.get_cmdline_user_args():
		_store_shot_menu()
	if _cli_wants_qa():
		var hardcore := _cli_wants_hardcore()
		Log.p("[MainMenu] QA safety → ", "Hardcore" if hardcore else "Casual", " (skip mode-select)")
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
	Log.p("[MainMenu] mode select open")


func _hide_mode_select() -> void:
	if _mode_select:
		_mode_select.visible = false
	if _play_btn:
		_play_btn.grab_focus()


func _on_mode_casual() -> void:
	_start_game(false)


func _on_mode_hardcore() -> void:
	_start_game(true)


var _game_packed: PackedScene = null

## 0.3.0-b: compact Daily & Missions panel inside MainMenu
var _daily_panel: PanelContainer = null
var _daily_badge: Label = null
var _daily_tab_btn: Button = null
var _daily_reward_lbl: Label = null
var _daily_claim_btn: Button = null
var _daily_list: VBoxContainer = null
var _daily_footer: Label = null
var _daily_tab: String = "daily"


## Fas 53: no threaded requests here. LoadingScreen already loaded Game3D on the main
## thread and parked it in AssetWarmup.kept; _start_game falls back to a plain load().
func _begin_game_warmup() -> void:
	if AssetWarmup.skip_preload():
		return  # Plan B: nothing is cached, Play loads Game3D directly
	var kept: Variant = AssetWarmup.kept.get(GAME_SCENE)
	if kept is PackedScene:
		_game_packed = kept as PackedScene
	Log.p("[MainMenu] game warmup complete")

func _start_game(hardcore: bool) -> void:
	var gm := get_node_or_null("/root/GameMode")
	if gm and gm.has_method("set_mode"):
		gm.set_mode("hardcore" if hardcore else "casual")
	var mode_name := "hardcore" if hardcore else "casual"
	Log.p("[MainMenu] Play → Game3D (", mode_name, ")")
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event("menu_action", {"screen": "main_menu", "action": "play_3d", "game_mode": mode_name})
	if _status_label:
		_status_label.text = "Loading…"
	# Full-screen loading overlay while Game3D instantiates
	if AssetWarmup.skip_preload():
		_show_menu_loading("Laddar...")
	else:
		_show_menu_loading("LOADING %s…" % mode_name.to_upper())
	# One frame so overlay paints, then switch
	await get_tree().process_frame
	if AssetWarmup.skip_preload():
		await get_tree().process_frame  # Plan B: make sure "Laddar..." is on screen before the blocking load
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
	Log.p("[MainMenu] IAP Butik")
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event("menu_action", {"screen": "main_menu", "action": "iap_shop"})
	get_tree().change_scene_to_file(IAP_SHOP_SCENE)


func _on_scoreboards() -> void:
	Log.p("[MainMenu] Scoreboards")
	get_tree().change_scene_to_file(SCOREBOARDS_SCENE)


func _on_achievements() -> void:
	Log.p("[MainMenu] Achievements")
	get_tree().change_scene_to_file(ACHIEVEMENTS_SCENE)


func _on_settings() -> void:
	Log.p("[MainMenu] Options")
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


## Debug-only store screenshot of the menu, then quit.
func _store_shot_menu() -> void:
	await get_tree().create_timer(5.0).timeout
	var sc := get_node_or_null("/root/ScreenshotCapture")
	if sc and sc.has_method("capture"):
		await sc.capture("store_menu")
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()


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


# ===========================================================================
# 0.3.0-b: Compact "Dagligt & Uppdrag" panel (never blocks Play button)
# ===========================================================================

func _daily_mgr() -> Node:
	return get_node_or_null("/root/DailyMissionsManager")


func _setup_daily_panel() -> void:
	var dm := _daily_mgr()
	if dm == null or not dm.has_method("is_feature_enabled") or not bool(dm.is_feature_enabled()):
		return
	if dm.has_method("check_checkpoint"):
		dm.check_checkpoint("main_menu")
	var vbox := get_node_or_null("Center/Panel/VBox") as VBoxContainer
	if vbox == null:
		return
	# Compact vertical spacing so Play + buttons + Daily panel all fit comfortably inside 720x1280.
	vbox.add_theme_constant_override("separation", 8)
	if _play_btn:
		_play_btn.custom_minimum_size = Vector2(0, 64)
	for b in [_upgrades_btn, _skins_btn, _shop_btn, _scoreboards_btn, _achievements_btn, _settings_btn]:
		if b:
			b.custom_minimum_size = Vector2(0, 40)

	var card := PanelContainer.new()
	card.name = "DailyMissionsPanel"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.16, 0.92)
	sb.border_color = Color(0.2, 0.85, 1.0, 0.48)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", sb)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	# Header row: title + subtle claimable badge + tab switch
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "DAGLIGT & UPPDRAG"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.45, 0.94, 1.0))
	hdr.add_child(title)

	_daily_badge = Label.new()
	_daily_badge.add_theme_font_size_override("font_size", 16)
	_daily_badge.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25))
	hdr.add_child(_daily_badge)

	_daily_tab_btn = Button.new()
	_daily_tab_btn.custom_minimum_size = Vector2(132, 44)
	_daily_tab_btn.add_theme_font_size_override("font_size", 16)
	_daily_tab_btn.pressed.connect(_on_daily_tab_toggle)
	hdr.add_child(_daily_tab_btn)
	cv.add_child(hdr)

	# Daily reward row
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 12)
	_daily_reward_lbl = Label.new()
	_daily_reward_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_daily_reward_lbl.add_theme_font_size_override("font_size", 18)
	_daily_reward_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_daily_reward_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	drow.add_child(_daily_reward_lbl)

	_daily_claim_btn = Button.new()
	_daily_claim_btn.custom_minimum_size = Vector2(124, 48)
	_daily_claim_btn.add_theme_font_size_override("font_size", 18)
	_daily_claim_btn.pressed.connect(_on_daily_reward_claim)
	drow.add_child(_daily_claim_btn)
	cv.add_child(drow)

	# Scrollable missions/lifetime list
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 156)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_daily_list = VBoxContainer.new()
	_daily_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_daily_list.add_theme_constant_override("separation", 8)
	sc.add_child(_daily_list)
	cv.add_child(sc)

	# Honest midnight expiry footer
	_daily_footer = Label.new()
	_daily_footer.add_theme_font_size_override("font_size", 15)
	_daily_footer.add_theme_color_override("font_color", Color(0.72, 0.84, 0.95, 0.95))
	_daily_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_daily_footer.text = "Dagliga uppdrag hämtas före midnatt"
	cv.add_child(_daily_footer)

	vbox.add_child(card)
	_daily_panel = card
	if dm.has_signal("state_changed") and not dm.state_changed.is_connected(_refresh_daily_panel):
		dm.state_changed.connect(_refresh_daily_panel)
	_refresh_daily_panel()


func _exit_tree() -> void:
	var dm := _daily_mgr()
	if dm and dm.has_signal("state_changed") and dm.state_changed.is_connected(_refresh_daily_panel):
		dm.state_changed.disconnect(_refresh_daily_panel)


func _on_daily_tab_toggle() -> void:
	_ui_click()
	_daily_tab = "lifetime" if _daily_tab == "daily" else "daily"
	_refresh_daily_panel()


func _on_daily_reward_claim() -> void:
	_ui_click()
	var dm := _daily_mgr()
	if dm and dm.has_method("claim_daily_reward"):
		dm.claim_daily_reward()
		_refresh_stats()


func _on_daily_mission_claim(mission_id: String) -> void:
	_ui_click()
	var dm := _daily_mgr()
	if dm and dm.has_method("claim_daily_mission"):
		dm.claim_daily_mission(mission_id)
		_refresh_stats()


func _on_lifetime_claim(milestone_id: String, threshold: int) -> void:
	_ui_click()
	var dm := _daily_mgr()
	if dm and dm.has_method("claim_lifetime_milestone"):
		dm.claim_lifetime_milestone(milestone_id, threshold)
		_refresh_stats()


func _refresh_daily_panel() -> void:
	if _daily_panel == null or not is_instance_valid(_daily_panel):
		return
	var dm := _daily_mgr()
	if dm == null or not bool(dm.is_feature_enabled()):
		_daily_panel.visible = false
		return
	_daily_panel.visible = true

	var claimable: int = int(dm.get_total_claimable_count())
	if _daily_badge:
		_daily_badge.visible = claimable > 0
		_daily_badge.text = "● %d att hämta" % claimable
	if _daily_tab_btn:
		_daily_tab_btn.text = "Livstid (5)" if _daily_tab == "daily" else "Dagliga (3)"

	var ds: Dictionary = dm.get_daily_status()
	var day_i: int = int(ds.get("next_day_index", 1))
	var rc: int = int(ds.get("reward_coins", 0))
	var rb: int = int(ds.get("reward_battery_pct", 0))
	var bat_txt := " +%d%% batteri" % rb if rb > 0 else ""
	var can_cl: bool = bool(ds.get("can_claim", false))
	var clk_back: bool = bool(ds.get("clock_backward", false))
	if _daily_reward_lbl:
		if clk_back:
			_daily_reward_lbl.text = "Daglig belöning · Kom tillbaka imorgon"
		elif can_cl:
			_daily_reward_lbl.text = "Dag %d/7 · +%d mynt%s" % [day_i, rc, bat_txt]
		else:
			_daily_reward_lbl.text = "Dag %d/7 · Hämtad idag" % day_i
	if _daily_claim_btn:
		_daily_claim_btn.disabled = not can_cl
		_daily_claim_btn.text = "Hämta" if can_cl else ("—" if clk_back else "Klar")
		_style_claim_btn(_daily_claim_btn, can_cl)

	if _daily_list:
		for ch in _daily_list.get_children():
			ch.queue_free()
		if _daily_tab == "daily":
			var missions: Array = dm.get_daily_missions()
			for m in missions:
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 10)
				var lbl := Label.new()
				lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lbl.add_theme_font_size_override("font_size", 16)
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				var st_m: String = str(m.get("state", "active"))
				lbl.text = "%s (%d/%d) · +%d" % [str(m.get("title", "")), int(m.get("progress", 0)), int(m.get("target", 1)), int(m.get("coins", 0))]
				lbl.add_theme_color_override("font_color", Color(0.55, 0.98, 0.72) if st_m == "completed" else Color(0.84, 0.9, 0.98))
				row.add_child(lbl)
				var btn := Button.new()
				btn.custom_minimum_size = Vector2(112, 44)
				btn.add_theme_font_size_override("font_size", 16)
				if st_m == "completed":
					btn.text = "Hämta"
					btn.disabled = false
					var mid_str := str(m.get("id", ""))
					btn.pressed.connect(func() -> void: _on_daily_mission_claim(mid_str))
				elif st_m == "claimed":
					btn.text = "Klar"
					btn.disabled = true
				elif st_m == "expired":
					btn.text = "Utgått"
					btn.disabled = true
				else:
					btn.text = "%d/%d" % [int(m.get("progress", 0)), int(m.get("target", 1))]
					btn.disabled = true
				_style_claim_btn(btn, not btn.disabled)
				row.add_child(btn)
				_daily_list.add_child(row)
		else:
			var lts: Array = dm.get_lifetime_milestones()
			for lt in lts:
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 10)
				var lbl := Label.new()
				lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lbl.add_theme_font_size_override("font_size", 16)
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				var cth: int = int(lt.get("claimable_threshold", -1))
				var done_all: bool = bool(lt.get("all_claimed", false))
				lbl.text = "%s (%d/%d) · +%d" % [str(lt.get("title", "")), int(lt.get("progress", 0)), int(lt.get("target", 1)), int(lt.get("coins", 0))]
				lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35) if cth > 0 else Color(0.84, 0.9, 0.98))
				row.add_child(lbl)
				var btn := Button.new()
				btn.custom_minimum_size = Vector2(112, 44)
				btn.add_theme_font_size_override("font_size", 16)
				if cth > 0:
					btn.text = "Hämta"
					btn.disabled = false
					var lt_id := str(lt.get("id", ""))
					btn.pressed.connect(func() -> void: _on_lifetime_claim(lt_id, cth))
				elif done_all:
					btn.text = "Klar"
					btn.disabled = true
				else:
					btn.text = "Pågår"
					btn.disabled = true
				_style_claim_btn(btn, not btn.disabled)
				row.add_child(btn)
				_daily_list.add_child(row)

	if _daily_footer:
		var pend_b: int = int(ds.get("pending_battery_pct", 0))
		if pend_b > 0:
			_daily_footer.text = "Dagliga uppdrag hämtas före midnatt · +%d%% batteri nästa run (max 10%%)" % pend_b
		else:
			_daily_footer.text = "Dagliga uppdrag hämtas före midnatt"


## 0.3.0-b1: high-contrast claim buttons (bright cyan/gold when claimable, clearly muted otherwise)
func _style_claim_btn(btn: Button, claimable: bool) -> void:
	if btn == null:
		return
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(2)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	var fc: Color
	if claimable:
		sb.bg_color = Color(0.1, 0.78, 0.95, 1.0)
		sb.border_color = Color(1.0, 0.85, 0.3, 1.0)
		fc = Color(0.03, 0.05, 0.1)
	else:
		sb.bg_color = Color(0.12, 0.14, 0.2, 0.85)
		sb.border_color = Color(0.35, 0.4, 0.5, 0.6)
		fc = Color(0.6, 0.65, 0.74, 0.9)
	var sb_h := sb.duplicate() as StyleBoxFlat
	if claimable:
		sb_h.bg_color = Color(0.3, 0.9, 1.0, 1.0)
	for st in ["normal", "disabled", "focus"]:
		btn.add_theme_stylebox_override(st, sb)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	for fk in ["font_color", "font_disabled_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(fk, fc)
