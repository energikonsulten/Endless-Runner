extends Control
class_name DeathScreen
## Game-over-skärm med resultat, restart och rewarded-annonser.
## Rewarded: "Extra liv" (fortsätt run) + "Dubbla mynt".

# ---------------------------------------------------------------------------
# Signaler (Game lyssnar)
# ---------------------------------------------------------------------------
signal play_again_pressed
signal menu_pressed
signal shop_pressed
signal skins_pressed
## Emittas när skärmen visas (bra för ads / analytics)
signal shown(score: int, coins: int)
signal screen_hidden
## Rewarded-val (Game startar AdManager + ger belöning)
signal reward_extra_life_requested
signal reward_double_coins_requested

# ---------------------------------------------------------------------------
# Nodes
# ---------------------------------------------------------------------------
@onready var _root_panel: Control = $Panel
@onready var _title: Label = $Panel/VBox/TitleLabel
@onready var _score_label: Label = $Panel/VBox/ScoreLabel
@onready var _coins_label: Label = $Panel/VBox/CoinsLabel
@onready var _highscore_label: Label = $Panel/VBox/HighscoreLabel
@onready var _bank_label: Label = $Panel/VBox/BankLabel
@onready var _distance_label: Label = $Panel/VBox/DistanceLabel
@onready var _extra_stats_label: Label = get_node_or_null("Panel/VBox/ExtraStatsLabel") as Label
@onready var _play_again_btn: Button = $Panel/VBox/PlayAgainButton
@onready var _reward_life_btn: Button = $Panel/VBox/RewardExtraLifeButton
@onready var _reward_coins_btn: Button = $Panel/VBox/RewardDoubleCoinsButton
@onready var _shop_btn: Button = $Panel/VBox/ShopButton
@onready var _skins_btn: Button = $Panel/VBox/SkinsButton
@onready var _menu_btn: Button = $Panel/VBox/MenuButton

## Om true: "Till meny" är klickbar
@export var menu_enabled: bool = true

var _last_run_coins: int = 0
var _extra_life_used: bool = false
var _double_coins_used: bool = false
var _reward_busy: bool = false
## Hardcore: no video revive
var _hardcore_mode: bool = false
var _overlay_orig: Dictionary = {}
var _missions_panel: PanelContainer = null
var _missions_rows: VBoxContainer = null


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS

	if _play_again_btn:
		_play_again_btn.pressed.connect(_on_play_again)
	if _reward_life_btn:
		_reward_life_btn.pressed.connect(_on_reward_extra_life)
	if _reward_coins_btn:
		_reward_coins_btn.pressed.connect(_on_reward_double_coins)
	if _shop_btn:
		_shop_btn.pressed.connect(_on_shop)
	if _skins_btn:
		_skins_btn.pressed.connect(_on_skins)
	if _menu_btn:
		_menu_btn.pressed.connect(_on_menu)
		set_menu_enabled(menu_enabled)

	_apply_premium_style()
	_setup_missions_row()
	hide_screen()
	# Real ads load asynchronously: re-check the reward buttons when readiness changes.
	var am := _ads()
	if am and am.has_signal("ads_ready_changed"):
		am.ads_ready_changed.connect(_refresh_reward_buttons)


func _apply_premium_style() -> void:
	if _root_panel is PanelContainer:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.04, 0.12, 0.94)
		sb.set_border_width_all(2)
		sb.border_color = Color(1.0, 0.25, 0.55, 0.7)
		sb.set_corner_radius_all(16)
		sb.content_margin_left = 22
		sb.content_margin_right = 22
		sb.content_margin_top = 18
		sb.content_margin_bottom = 18
		sb.shadow_color = Color(0.8, 0.1, 0.4, 0.3)
		sb.shadow_size = 14
		(_root_panel as PanelContainer).add_theme_stylebox_override("panel", sb)
	if _title:
		_title.text = "RUN TERMINATED"
		_title.add_theme_color_override("font_color", Color(1.0, 0.35, 0.5))
		_title.add_theme_color_override("font_outline_color", Color(0.2, 0.0, 0.1, 0.9))
		_title.add_theme_constant_override("outline_size", 6)
	for b in [_play_again_btn, _reward_life_btn, _reward_coins_btn, _shop_btn, _skins_btn, _menu_btn]:
		if b == null:
			continue
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.1, 0.1, 0.18, 1)
		normal.set_border_width_all(2)
		normal.border_color = Color(0.35, 0.9, 1.0, 0.8)
		normal.set_corner_radius_all(10)
		normal.content_margin_left = 10
		normal.content_margin_right = 10
		normal.content_margin_top = 8
		normal.content_margin_bottom = 8
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0.14, 0.16, 0.28, 1)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	if _play_again_btn:
		var n2 := StyleBoxFlat.new()
		n2.bg_color = Color(0.1, 0.45, 0.55, 1)
		n2.set_border_width_all(2)
		n2.border_color = Color(0.3, 1.0, 1.0, 1)
		n2.set_corner_radius_all(10)
		n2.content_margin_left = 12
		n2.content_margin_right = 12
		n2.content_margin_top = 10
		n2.content_margin_bottom = 10
		_play_again_btn.add_theme_stylebox_override("normal", n2)


# ===========================================================================
# Publik API
# ===========================================================================

## Hardcore disables the "continue with video" reward.
func set_hardcore_mode(hardcore: bool) -> void:
	_hardcore_mode = hardcore
	if _reward_life_btn:
		_reward_life_btn.visible = not hardcore
		if hardcore:
			_reward_life_btn.disabled = true
	if _reward_coins_btn:
		_reward_coins_btn.visible = not hardcore  # K5: no 2x in Hardcore either


## Visa death screen med run-resultat + sparad progress.
func show_results(
	score: int,
	coins: int,
	distance: float = 0.0,
	total_bank: int = -1,
	highscore: int = -1,
	is_new_record: bool = false
) -> void:
	_last_run_coins = coins
	_extra_life_used = _hardcore_mode # hardcore: treat as already used
	_double_coins_used = false
	_reward_busy = false

	if _score_label:
		_score_label.text = "Score:  %d" % score
	if _coins_label:
		_coins_label.text = "Run coins:  %d" % coins
	if _distance_label:
		_distance_label.text = "Distance:  %d" % int(distance / 10.0)

	var bank: int = total_bank
	var hs: int = highscore
	if bank < 0 or hs < 0:
		var sm := _save()
		if sm:
			if bank < 0:
				bank = int(sm.get_total_coins()) if sm.has_method("get_total_coins") else 0
			if hs < 0:
				hs = int(sm.get_highscore_raw()) if sm.has_method("get_highscore_raw") else 0

	if _bank_label:
		_bank_label.text = "Bank (total):  %d" % maxi(bank, 0)
	if _highscore_label:
		if is_new_record:
			_highscore_label.text = "NEW RECORD!  %d" % maxi(hs, score)
		else:
			_highscore_label.text = "Highscore:  %d" % maxi(hs, 0)

	if _title:
		_title.text = "GAME OVER" if not is_new_record else "NEW RECORD!"
	if _extra_stats_label:
		_extra_stats_label.text = ""
	if _play_again_btn:
		_play_again_btn.text = "▶  ONE MORE RUN"

	if _reward_life_btn:
		_reward_life_btn.visible = not _hardcore_mode
	_refresh_reward_buttons()
	_refresh_missions_row()
	visible = true
	_place_overlays.call_deferred(true)
	if _play_again_btn:
		_play_again_btn.grab_focus()

	shown.emit(score, coins)
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("set_screen"):
		an.set_screen("death_screen")
	if an and an.has_method("log_event"):
		an.log_event("menu_action", {
			"screen": "death_screen",
			"action": "show",
			"score": score,
			"run_coins": coins,
			"bank": bank,
			"is_new_record": is_new_record,
		})
	Log.p("[DeathScreen] visad — score=", score, " run_coins=", coins, " bank=", bank)


func set_extra_stats(text: String) -> void:
	if _extra_stats_label == null:
		var vbox := get_node_or_null("Panel/VBox") as VBoxContainer
		if vbox:
			_extra_stats_label = Label.new()
			_extra_stats_label.name = "ExtraStatsLabel"
			_extra_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_extra_stats_label.add_theme_font_size_override("font_size", 16)
			_extra_stats_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
			vbox.add_child(_extra_stats_label)
			vbox.move_child(_extra_stats_label, mini(4, vbox.get_child_count() - 1))
	if _extra_stats_label:
		_extra_stats_label.text = text


func _save() -> Node:
	return get_node_or_null("/root/SaveManager")


func _ads() -> Node:
	return get_node_or_null("/root/AdManager")


func hide_screen() -> void:
	visible = false
	_place_overlays(false)
	_reward_busy = false
	screen_hidden.emit()


func _exit_tree() -> void:
	_place_overlays(false)


## S-1: the NEW BEST banner (LevelBanner) and the achievement toast are centred on screen and
## covered the rewarded buttons. While this screen is open, centre them in the free band below
## the panel instead, and keep them click-through so a tap on them can never start an ad.
func _place_overlays(open: bool) -> void:
	if not open:
		for id in _overlay_orig.keys():
			var entry: Dictionary = _overlay_orig[id]
			var orig_c := entry.get("node") as Control
			if is_instance_valid(orig_c):
				orig_c.anchor_top = float(entry.get("anchor_top", 0.0))
				orig_c.offset_top = float(entry.get("offset_top", 0.0))
			var mf_list: Array = entry.get("mouse_filters", [])
			for pair in mf_list:
				var ctrl := pair[0] as Control
				if is_instance_valid(ctrl):
					ctrl.mouse_filter = int(pair[1])
		_overlay_orig.clear()
		return
	if not is_inside_tree() or not visible:
		return
	var tree := get_tree()
	if tree == null:
		return
	var top := 0.0
	if is_instance_valid(_root_panel):
		var vh := get_viewport_rect().size.y
		if vh > 0.0:
			top = clampf(_root_panel.get_global_rect().end.y / vh, 0.0, 0.9)
	var scene := tree.current_scene
	var layers: Array[Node] = [
		scene.get_node_or_null("LevelBanner") if is_instance_valid(scene) else null,
		get_node_or_null("/root/AchievementManager/AchievementToast"),
	]
	for layer in layers:
		if not is_instance_valid(layer) or layer.get_child_count() == 0:
			continue
		var c := layer.get_child(0) as Control
		if not is_instance_valid(c):
			continue
		var cid := c.get_instance_id()
		if not _overlay_orig.has(cid):
			var mf_list: Array = [[c, c.mouse_filter]]
			for n in c.find_children("*", "Control", true, false):
				if is_instance_valid(n):
					var ctrl := n as Control
					mf_list.append([ctrl, ctrl.mouse_filter])
			_overlay_orig[cid] = {
				"node": c,
				"anchor_top": c.anchor_top,
				"offset_top": c.offset_top,
				"mouse_filters": mf_list,
			}
		c.anchor_top = top
		c.offset_top = 0.0
		for n in c.find_children("*", "Control", true, false):
			if is_instance_valid(n):
				(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_open() -> bool:
	return visible


## Framtida: aktivera menyknapp när MainMenu finns.
func set_menu_enabled(enabled: bool) -> void:
	menu_enabled = enabled
	if _menu_btn:
		_menu_btn.disabled = not enabled
		_menu_btn.text = "Menu" if enabled else "Menu (soon)"


## Game anropar efter lyckad belöning (extra liv → skärm stängs, mynt → uppdatera UI).
func mark_extra_life_claimed() -> void:
	_extra_life_used = true
	_reward_busy = false
	_refresh_reward_buttons()


func mark_double_coins_claimed(new_run_coins: int = -1, new_bank: int = -1) -> void:
	_double_coins_used = true
	_reward_busy = false
	if new_run_coins >= 0:
		_last_run_coins = new_run_coins
		if _coins_label:
			_coins_label.text = "Run coins:  %d (x2!)" % new_run_coins
	if new_bank >= 0 and _bank_label:
		_bank_label.text = "Bank (total):  %d" % new_bank
	_refresh_reward_buttons()


func set_reward_busy(busy: bool) -> void:
	_reward_busy = busy
	_refresh_reward_buttons()


func _refresh_reward_buttons() -> void:
	var ads_ok := not _are_ads_removed()
	# K5: rewarded exists only in Casual (no revive, no 2x in Hardcore).
	var casual := not _hardcore_mode
	var am := _ads()
	var life_ready := true
	var coins_ready := true
	if am and am.has_method("is_rewarded_ready"):
		life_ready = bool(am.is_rewarded_ready(&"continue"))
		coins_ready = bool(am.is_rewarded_ready(&"double_coins"))
	if am and am.has_method("is_double_claimed_this_run") and bool(am.is_double_claimed_this_run()):
		_double_coins_used = true  # double_coins 1x per run, also after a revive
	var can_life := ads_ok and casual and life_ready and not _extra_life_used and not _reward_busy
	var can_coins := ads_ok and casual and coins_ready and not _double_coins_used and not _reward_busy and _last_run_coins > 0

	if _reward_life_btn:
		# Not loaded yet (real ads) -> hidden, no spinner.
		_reward_life_btn.visible = ads_ok and casual and (life_ready or _extra_life_used or _reward_busy)
		_reward_life_btn.disabled = not can_life
		if _extra_life_used:
			_reward_life_btn.text = "Extra life used"
		else:
			_reward_life_btn.text = "▶ Watch: Extra Life"

	if _reward_coins_btn:
		# P4: nothing to double -> hide the button instead of a grey "Double Coins (0)".
		_reward_coins_btn.visible = ads_ok and casual and _last_run_coins > 0 and (coins_ready or _double_coins_used or _reward_busy)
		_reward_coins_btn.disabled = not can_coins
		if _double_coins_used:
			_reward_coins_btn.text = "Coins doubled!"
		else:
			_reward_coins_btn.text = "▶ Watch: Double Coins (+%d)" % _last_run_coins
	# Release: mock rewards are instant, so drop the "Watch:" wording.
	if (not OS.is_debug_build() or "--force-release-ui" in OS.get_cmdline_user_args()):
		for b in [_reward_life_btn, _reward_coins_btn]:
			if b and "Watch: " in b.text:
				b.text = b.text.substr(b.text.find("Watch: ") + 7)


func _are_ads_removed() -> bool:
	var am := _ads()
	if am and am.has_method("are_ads_removed"):
		return bool(am.are_ads_removed())
	var sm := _save()
	if sm and sm.has_method("is_ads_removed"):
		return bool(sm.is_ads_removed())
	return false


# ===========================================================================
# Knappar
# ===========================================================================

func _on_play_again() -> void:
	if _reward_busy:
		return
	Log.p("[DeathScreen] Spela igen")
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event("menu_action", {"screen": "death_screen", "action": "play_again"})
	play_again_pressed.emit()


func _on_reward_extra_life() -> void:
	if _hardcore_mode or _reward_busy or _extra_life_used or _are_ads_removed():
		return
	Log.p("[DeathScreen] Rewarded → extra liv")
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event("menu_action", {"screen": "death_screen", "action": "reward_extra_life"})
	_reward_busy = true
	_refresh_reward_buttons()
	reward_extra_life_requested.emit()


func _on_reward_double_coins() -> void:
	if _hardcore_mode or _reward_busy or _double_coins_used or _are_ads_removed() or _last_run_coins <= 0:
		return
	Log.p("[DeathScreen] Rewarded → dubbla mynt")
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event("menu_action", {"screen": "death_screen", "action": "reward_double_coins"})
	_reward_busy = true
	_refresh_reward_buttons()
	reward_double_coins_requested.emit()


func _on_shop() -> void:
	if _reward_busy:
		return
	Log.p("[DeathScreen] Öppna shop")
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event("menu_action", {"screen": "death_screen", "action": "shop"})
	shop_pressed.emit()


func _on_skins() -> void:
	if _reward_busy:
		return
	Log.p("[DeathScreen] Öppna skins")
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event("menu_action", {"screen": "death_screen", "action": "skins"})
	skins_pressed.emit()


func _on_menu() -> void:
	if not menu_enabled or _reward_busy:
		return
	Log.p("[DeathScreen] Till meny")
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event("menu_action", {"screen": "death_screen", "action": "to_menu"})
	menu_pressed.emit()


# ===========================================================================
# 0.3.0-b: Compact daily missions row inside DeathScreen (zero overlap with 2x / Continue)
# ===========================================================================

func _setup_missions_row() -> void:
	var dm := get_node_or_null("/root/DailyMissionsManager")
	if dm == null or not dm.has_method("is_feature_enabled") or not bool(dm.is_feature_enabled()):
		return
	var vbox := get_node_or_null("Panel/VBox") as VBoxContainer
	if vbox == null:
		return
	vbox.add_theme_constant_override("separation", 8)
	if _root_panel:
		_root_panel.offset_top = -500.0
		_root_panel.offset_bottom = 500.0

	var card := PanelContainer.new()
	card.name = "DailyMissionsRow"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.16, 0.90)
	sb.border_color = Color(0.2, 0.85, 1.0, 0.40)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", sb)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	card.add_child(cv)

	var hdr := Label.new()
	hdr.text = "DAILY MISSIONS (claim before midnight)"
	hdr.add_theme_font_size_override("font_size", 17)
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr.add_theme_color_override("font_color", Color(0.45, 0.94, 1.0))
	cv.add_child(hdr)

	_missions_rows = VBoxContainer.new()
	_missions_rows.add_theme_constant_override("separation", 8)
	cv.add_child(_missions_rows)

	vbox.add_child(card)
	_missions_panel = card


func _refresh_missions_row() -> void:
	if _missions_panel == null or not is_instance_valid(_missions_panel):
		return
	var dm := get_node_or_null("/root/DailyMissionsManager")
	if dm == null or not bool(dm.is_feature_enabled()):
		_missions_panel.visible = false
		return
	if dm.has_method("check_checkpoint"):
		dm.check_checkpoint("death_screen")
	_missions_panel.visible = true
	if _missions_rows == null:
		return
	for ch in _missions_rows.get_children():
		ch.queue_free()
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
		btn.custom_minimum_size = Vector2(108, 42)
		btn.add_theme_font_size_override("font_size", 16)
		if st_m == "completed":
			btn.text = "Claim"
			btn.disabled = false
			var mid_str := str(m.get("id", ""))
			btn.pressed.connect(func() -> void: _on_death_mission_claim(mid_str))
		elif st_m == "claimed":
			btn.text = "Done"
			btn.disabled = true
		else:
			btn.text = "%d/%d" % [int(m.get("progress", 0)), int(m.get("target", 1))]
			btn.disabled = true
		_style_death_claim_btn(btn, not btn.disabled)
		row.add_child(btn)
		_missions_rows.add_child(row)


func _on_death_mission_claim(mission_id: String) -> void:
	var dm := get_node_or_null("/root/DailyMissionsManager")
	if dm and dm.has_method("claim_daily_mission"):
		var res: Dictionary = dm.claim_daily_mission(mission_id)
		if bool(res.get("ok", false)) and _bank_label:
			_bank_label.text = "Bank (total):  %d" % int(res.get("coin_balance", 0))
		_refresh_missions_row()


## 0.3.0-b1: high-contrast claim buttons (bright cyan/gold when claimable, clearly muted otherwise)
func _style_death_claim_btn(btn: Button, claimable: bool) -> void:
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
