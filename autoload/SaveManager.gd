extends Node
## Autoload: persistent save-data mellan runs.
## Format: ConfigFile (user://endless_runner_save.cfg). QA/selftest uses user://test_save.cfg.
##
## Sparar:
##   - total_coins, highscores, upgrades, skins
##   - settings: sound, vibration, control_type

signal data_loaded
signal data_saved
signal total_coins_changed(total: int)
signal highscore_changed(board: String, score: int)
signal upgrade_changed(upgrade_id: String, new_level: int)
signal skin_unlocked(skin_id: String)
signal skin_equipped(skin_id: String)
signal settings_changed

const REAL_SAVE_PATH := "user://endless_runner_save.cfg"
const TEST_SAVE_PATH := "user://test_save.cfg"
## Switched to TEST_SAVE_PATH before load when a selftest/QA flag is set.
var save_path: String = REAL_SAVE_PATH
const SAVE_VERSION := 6

const BOARD_RAW := "raw"
const BOARD_SESSION := "session"
const BOARD_ABSOLUTE := "absolute"

const CONTROL_SWIPE := "swipe"
const CONTROL_BUTTONS := "buttons"

## Default skins enligt brief: 1 standard + 2 upplåsbara
const SKIN_DEFAULT := "default"
const SKIN_IDS: PackedStringArray = ["default", "skin_a", "skin_b"]

## Default upgrade-nycklar (nivå 0 = bas / inte uppgraderad)
const DEFAULT_UPGRADES: Dictionary = {
	"run_speed": 0,
	"magnet_duration": 0,
	"shield_duration": 0,
	"coin_value": 0,
	"slower_battery_drain": 0,
	"battery_charge_boost": 0,
	"speedboost_duration": 0,
}

# ---------------------------------------------------------------------------
# Runtime (efter load)
# ---------------------------------------------------------------------------
var total_coins: int = 0

## Tre scoreboards (brief)
var highscore_raw: int = 0 ## Inga extra liv alls under runen
var highscore_session: int = 0 ## Bara session-liv (power-ups), ej meta/köpta
var highscore_absolute: int = 0 ## Allt tillåtet
## Separate Hardcore absolute best
var highscore_hardcore: int = 0

## upgrade_id -> nivå (int >= 0)
var upgrades: Dictionary = {}

## Upplåsta skin-ids
var unlocked_skins: PackedStringArray = PackedStringArray([SKIN_DEFAULT])
var equipped_skin: String = SKIN_DEFAULT

## --- Settings (Options) ---
var sound_enabled: bool = true
var vibration_enabled: bool = true
## "swipe" | "buttons" (knappar förberedda, swipe default)
var control_type: String = CONTROL_SWIPE

## Per-category audio volumes (linear 0–1) for Options tuning
const DEFAULT_AUDIO_VOLUMES: Dictionary = {
	"music": 0.85,
	"jump": 0.85,
	"roll": 0.85,
	"lane": 0.75,
	"coin": 0.90,
	"powerup": 0.90,
	"death": 1.0,
	"ui": 0.70,
	"ambient": 0.45,
}
var audio_volumes: Dictionary = {}

## --- IAP / Remove Ads (förberedd struktur, köp ej implementerat än) ---
## true = skippa interstitial + rewarded (AdManager respekterar detta).
var ads_removed: bool = false

## --- Achievements ---
var achievements_unlocked: PackedStringArray = PackedStringArray()
var achievement_stats: Dictionary = {}
## 0.2.16: unix s (UTC) of first open, 0 = never claimed. Not progress: survives reset_all_progress().
var install_unix: int = 0

## --- 0.3.0-b: Daily rewards + missions + lifetime milestones (additive, §5.2) ---
var daily_last_claim_utc_date: String = ""
var daily_streak_day_index: int = 0
var daily_pending_battery_pct: int = 0
var daily_last_seen_utc_date: String = ""
var daily_last_seen_unix: int = 0
var daily_last_seen_local_offset_min: int = 0
var daily_monotonic_play_msec_total: int = 0
var daily_clock_jump_flagged: bool = false
var daily_missed_logged_utc_date: String = ""
var daily_mission_date_local: String = ""
var daily_mission_ids: Array[String] = []
var daily_mission_progress: Dictionary = {}
var daily_mission_state: Dictionary = {}
var lifetime_progress: Dictionary = {}
var lifetime_claimed: Dictionary = {}

var _loaded: bool = false
## Coin pickups mark this. Disk writes are deferred (see flush_if_dirty).
var _dirty: bool = false
var _dirty_age: float = 0.0
const DIRTY_FLUSH_SEC := 10.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Must run before load_game(). QA and selftests never open the real file.
	_select_save_path()
	_reset_to_defaults()
	load_game()
	apply_settings()
	Log.p("[SaveManager] redo — mynt=", total_coins,
		" sound=", sound_enabled, " vib=", vibration_enabled, " ctrl=", control_type)


func _process(delta: float) -> void:
	if not _dirty:
		return
	_dirty_age += delta
	if _dirty_age >= DIRTY_FLUSH_SEC:
		flush_if_dirty()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		flush_if_dirty()


func mark_dirty() -> void:
	_dirty = true


func flush_if_dirty() -> void:
	if _dirty:
		save_game()


# ===========================================================================
# Load / Save
# ===========================================================================

func _select_save_path() -> void:
	save_path = TEST_SAVE_PATH if _cli_wants_isolated_save() else REAL_SAVE_PATH
	if save_path == TEST_SAVE_PATH:
		Log.p("[SaveManager] TEST save — real file not opened")


func _cli_wants_isolated_save() -> bool:
	for arg in OS.get_cmdline_user_args():
		var a := str(arg).strip_edges().to_lower()
		if a == "--qa" or a == "--god" or a == "--selftest-hit":
			return true
		if a.begins_with("--selftest"):
			return true
	return false


func load_game() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(save_path)
	if err != OK:
		Log.p("[SaveManager] ingen sparfil — använder defaults")
		_reset_to_defaults()
		_loaded = true
		data_loaded.emit()
		return

	var version: int = int(cfg.get_value("meta", "version", 1))
	install_unix = maxi(int(cfg.get_value("meta", "install_unix", 0)), 0)
	total_coins = maxi(int(cfg.get_value("progress", "total_coins", 0)), 0)

	# Scoreboards (migrera gammal highscore_raw → alla tre om nya saknas)
	highscore_raw = maxi(int(cfg.get_value("progress", "highscore_raw", 0)), 0)
	highscore_session = maxi(int(cfg.get_value("progress", "highscore_session", highscore_raw)), 0)
	highscore_absolute = maxi(int(cfg.get_value("progress", "highscore_absolute", highscore_raw)), 0)
	highscore_hardcore = maxi(int(cfg.get_value("progress", "highscore_hardcore", 0)), 0)

	# Upgrades
	upgrades = DEFAULT_UPGRADES.duplicate()
	for key in DEFAULT_UPGRADES.keys():
		upgrades[key] = int(cfg.get_value("upgrades", key, 0))

	# Skins
	var unlocked: Variant = cfg.get_value("skins", "unlocked", [SKIN_DEFAULT])
	unlocked_skins = PackedStringArray()
	if unlocked is PackedStringArray:
		unlocked_skins = unlocked
	elif unlocked is Array:
		for s in unlocked:
			unlocked_skins.append(str(s))
	if unlocked_skins.is_empty() or not unlocked_skins.has(SKIN_DEFAULT):
		unlocked_skins = PackedStringArray([SKIN_DEFAULT])

	equipped_skin = str(cfg.get_value("skins", "equipped", SKIN_DEFAULT))
	if not is_skin_unlocked(equipped_skin):
		equipped_skin = SKIN_DEFAULT

	# Settings
	sound_enabled = bool(cfg.get_value("settings", "sound_enabled", true))
	vibration_enabled = bool(cfg.get_value("settings", "vibration_enabled", true))
	control_type = str(cfg.get_value("settings", "control_type", CONTROL_SWIPE))
	if control_type != CONTROL_SWIPE and control_type != CONTROL_BUTTONS:
		control_type = CONTROL_SWIPE
	audio_volumes = DEFAULT_AUDIO_VOLUMES.duplicate()
	for key in DEFAULT_AUDIO_VOLUMES.keys():
		audio_volumes[key] = clampf(float(cfg.get_value("audio_vol", key, DEFAULT_AUDIO_VOLUMES[key])), 0.0, 1.0)

	# IAP / Remove Ads
	ads_removed = bool(cfg.get_value("iap", "ads_removed", false))

	# Achievements
	var ach: Variant = cfg.get_value("achievements", "unlocked", [])
	achievements_unlocked = PackedStringArray()
	if ach is PackedStringArray:
		achievements_unlocked = ach
	elif ach is Array:
		for a in ach:
			achievements_unlocked.append(str(a))
	achievement_stats = {}
	if cfg.has_section("achievement_stats"):
		for key in cfg.get_section_keys("achievement_stats"):
			achievement_stats[key] = int(cfg.get_value("achievement_stats", key, 0))

	# 0.3.0-b: Daily rewards + missions (additive; missing section/keys default to empty/zero)
	daily_last_claim_utc_date = str(cfg.get_value("daily_missions", "daily_last_claim_utc_date", ""))
	daily_streak_day_index = clampi(int(cfg.get_value("daily_missions", "daily_streak_day_index", 0)), 0, 7)
	daily_pending_battery_pct = clampi(int(cfg.get_value("daily_missions", "daily_pending_battery_pct", 0)), 0, 10)
	daily_last_seen_utc_date = str(cfg.get_value("daily_missions", "daily_last_seen_utc_date", ""))
	daily_last_seen_unix = maxi(int(cfg.get_value("daily_missions", "daily_last_seen_unix", 0)), 0)
	daily_last_seen_local_offset_min = int(cfg.get_value("daily_missions", "daily_last_seen_local_offset_min", 0))
	daily_monotonic_play_msec_total = maxi(int(cfg.get_value("daily_missions", "daily_monotonic_play_msec_total", 0)), 0)
	daily_clock_jump_flagged = bool(cfg.get_value("daily_missions", "daily_clock_jump_flagged", false))
	daily_missed_logged_utc_date = str(cfg.get_value("daily_missions", "daily_missed_logged_utc_date", ""))
	daily_mission_date_local = str(cfg.get_value("daily_missions", "daily_mission_date_local", ""))
	var dm_ids: Variant = cfg.get_value("daily_missions", "daily_mission_ids", [])
	daily_mission_ids = []
	if dm_ids is Array or dm_ids is PackedStringArray:
		for mid in dm_ids:
			daily_mission_ids.append(str(mid))
	var dm_prog: Variant = cfg.get_value("daily_missions", "daily_mission_progress", {})
	daily_mission_progress = dm_prog.duplicate(true) if dm_prog is Dictionary else {}
	var dm_state: Variant = cfg.get_value("daily_missions", "daily_mission_state", {})
	daily_mission_state = dm_state.duplicate(true) if dm_state is Dictionary else {}
	var lt_prog: Variant = cfg.get_value("daily_missions", "lifetime_progress", {})
	lifetime_progress = lt_prog.duplicate(true) if lt_prog is Dictionary else {}
	var lt_cl: Variant = cfg.get_value("daily_missions", "lifetime_claimed", {})
	lifetime_claimed = lt_cl.duplicate(true) if lt_cl is Dictionary else {}

	_loaded = true
	data_loaded.emit()
	Log.p("[SaveManager] laddad v", version, " — mynt=", total_coins,
		" sound=", sound_enabled, " ctrl=", control_type)


func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SAVE_VERSION)
	if install_unix > 0:
		cfg.set_value("meta", "install_unix", install_unix)
	cfg.set_value("progress", "total_coins", total_coins)
	cfg.set_value("progress", "highscore_raw", highscore_raw)
	cfg.set_value("progress", "highscore_session", highscore_session)
	cfg.set_value("progress", "highscore_absolute", highscore_absolute)
	cfg.set_value("progress", "highscore_hardcore", highscore_hardcore)

	for key in upgrades.keys():
		cfg.set_value("upgrades", str(key), int(upgrades[key]))

	var unlocked_arr: Array = []
	for s in unlocked_skins:
		unlocked_arr.append(s)
	cfg.set_value("skins", "unlocked", unlocked_arr)
	cfg.set_value("skins", "equipped", equipped_skin)

	cfg.set_value("settings", "sound_enabled", sound_enabled)
	cfg.set_value("settings", "vibration_enabled", vibration_enabled)
	cfg.set_value("settings", "control_type", control_type)
	for key in audio_volumes.keys():
		cfg.set_value("audio_vol", str(key), float(audio_volumes[key]))

	cfg.set_value("iap", "ads_removed", ads_removed)

	var ach_arr: Array = []
	for a in achievements_unlocked:
		ach_arr.append(a)
	cfg.set_value("achievements", "unlocked", ach_arr)
	for key in achievement_stats.keys():
		cfg.set_value("achievement_stats", str(key), int(achievement_stats[key]))

	# 0.3.0-b: Daily rewards + missions (additive)
	cfg.set_value("daily_missions", "daily_last_claim_utc_date", daily_last_claim_utc_date)
	cfg.set_value("daily_missions", "daily_streak_day_index", daily_streak_day_index)
	cfg.set_value("daily_missions", "daily_pending_battery_pct", daily_pending_battery_pct)
	cfg.set_value("daily_missions", "daily_last_seen_utc_date", daily_last_seen_utc_date)
	cfg.set_value("daily_missions", "daily_last_seen_unix", daily_last_seen_unix)
	cfg.set_value("daily_missions", "daily_last_seen_local_offset_min", daily_last_seen_local_offset_min)
	cfg.set_value("daily_missions", "daily_monotonic_play_msec_total", daily_monotonic_play_msec_total)
	cfg.set_value("daily_missions", "daily_clock_jump_flagged", daily_clock_jump_flagged)
	cfg.set_value("daily_missions", "daily_missed_logged_utc_date", daily_missed_logged_utc_date)
	cfg.set_value("daily_missions", "daily_mission_date_local", daily_mission_date_local)
	var dm_ids_out: Array = []
	for mid in daily_mission_ids:
		dm_ids_out.append(str(mid))
	cfg.set_value("daily_missions", "daily_mission_ids", dm_ids_out)
	cfg.set_value("daily_missions", "daily_mission_progress", daily_mission_progress)
	cfg.set_value("daily_missions", "daily_mission_state", daily_mission_state)
	cfg.set_value("daily_missions", "lifetime_progress", lifetime_progress)
	cfg.set_value("daily_missions", "lifetime_claimed", lifetime_claimed)

	var err := cfg.save(save_path)
	if err != OK:
		push_error("[SaveManager] kunde inte spara: %s" % error_string(err))
		return
	_dirty = false
	_dirty_age = 0.0
	data_saved.emit()


## Retention first_open gate: true exactly once per save (sets + saves install_unix).
func claim_first_open() -> bool:
	if install_unix != 0:
		return false
	install_unix = int(Time.get_unix_time_from_system())
	save_game()
	return true


func get_install_unix() -> int:
	return install_unix


func is_loaded() -> bool:
	return _loaded


# ===========================================================================
# Coins
# ===========================================================================

## Lägg till mynt i totala banken och spara.
func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	total_coins += amount
	total_coins_changed.emit(total_coins)
	mark_dirty()


func get_total_coins() -> int:
	return total_coins


## Spendera mynt (upgrades senare). Returnerar false om otillräckligt.
func spend_coins(amount: int) -> bool:
	if amount <= 0:
		return true
	if total_coins < amount:
		return false
	total_coins -= amount
	total_coins_changed.emit(total_coins)
	save_game()
	return true


# ===========================================================================
# Highscores — Raw / Session / Absolute
# ===========================================================================
#
# run_flags (från Game vid död):
#   used_any_extra_life  — power-up extra liv plockats eller förbrukats
#   used_meta_extra_life — köpt/meta start-liv använts (för Absolute vs Session)
#
# Regler:
#   Absolute  → alltid kandidat
#   Session   → om INTE used_meta_extra_life
#   Raw       → om INTE used_any_extra_life (inga extra liv alls)

## Uppdatera alla tillämpliga boards. Returnerar Dictionary med vilka som slog rekord.
func submit_run_score(score: int, used_any_extra_life: bool, used_meta_extra_life: bool = false) -> Dictionary:
	return submit_run_score_mode(score, used_any_extra_life, used_meta_extra_life, false)


## Mode-aware score submit. Hardcore only updates highscore_hardcore (+ still coins via Game).
func submit_run_score_mode(score: int, used_any_extra_life: bool, used_meta_extra_life: bool = false, hardcore: bool = false) -> Dictionary:
	var records := {
		BOARD_RAW: false,
		BOARD_SESSION: false,
		BOARD_ABSOLUTE: false,
		"hardcore": false,
	}
	var dirty := false

	if hardcore:
		if score > highscore_hardcore:
			highscore_hardcore = score
			records["hardcore"] = true
			highscore_changed.emit("hardcore", highscore_hardcore)
			dirty = true
		if dirty:
			save_game()
		flush_if_dirty()
		Log.p("[SaveManager] hardcore score=", score, " best=", highscore_hardcore, " records=", records)
		return records

	# Absolute — alltid
	if score > highscore_absolute:
		highscore_absolute = score
		records[BOARD_ABSOLUTE] = true
		highscore_changed.emit(BOARD_ABSOLUTE, highscore_absolute)
		dirty = true

	# Session — ej meta/köpta extra liv
	if not used_meta_extra_life and score > highscore_session:
		highscore_session = score
		records[BOARD_SESSION] = true
		highscore_changed.emit(BOARD_SESSION, highscore_session)
		dirty = true

	# Raw — inga extra liv överhuvudtaget
	if not used_any_extra_life and score > highscore_raw:
		highscore_raw = score
		records[BOARD_RAW] = true
		highscore_changed.emit(BOARD_RAW, highscore_raw)
		dirty = true

	if dirty:
		save_game()
	flush_if_dirty()
	Log.p("[SaveManager] submit score=", score,
		" any_life=", used_any_extra_life, " meta_life=", used_meta_extra_life,
		" records=", records)
	return records


## Bakåtkompatibel: uppdaterar endast Raw (använd submit_run_score i nya kodvägar).
func try_set_highscore_raw(score: int) -> bool:
	if score > highscore_raw:
		highscore_raw = score
		highscore_changed.emit(BOARD_RAW, highscore_raw)
		save_game()
		return true
	return false


func get_highscore_raw() -> int:
	return highscore_raw


func get_highscore_session() -> int:
	return highscore_session


func get_highscore_absolute() -> int:
	return highscore_absolute


func get_highscore_hardcore() -> int:
	return highscore_hardcore


func get_highscore(board: String) -> int:
	match board:
		BOARD_SESSION:
			return highscore_session
		BOARD_ABSOLUTE:
			return highscore_absolute
		"hardcore":
			return highscore_hardcore
		_:
			return highscore_raw


# ===========================================================================
# Upgrades
# ===========================================================================

func get_upgrade_level(upgrade_id: String) -> int:
	return int(upgrades.get(upgrade_id, 0))


func set_upgrade_level(upgrade_id: String, level: int) -> void:
	upgrades[upgrade_id] = maxi(level, 0)
	upgrade_changed.emit(upgrade_id, upgrades[upgrade_id])
	save_game()


## Öka upgrade ett steg (efter lyckad betalning).
func upgrade_increment(upgrade_id: String) -> void:
	set_upgrade_level(upgrade_id, get_upgrade_level(upgrade_id) + 1)


## Köp nästa nivå via UpgradeCatalog. Returnerar true om köpet gick igenom.
func try_purchase_upgrade(upgrade_id: String) -> bool:
	if not UpgradeCatalog.DEFS.has(upgrade_id):
		Log.w("SaveManager: okänd upgrade %s" % upgrade_id)
		return false
	var level: int = get_upgrade_level(upgrade_id)
	if UpgradeCatalog.is_maxed(upgrade_id, level):
		Log.p("[SaveManager] ", upgrade_id, " redan max")
		return false
	var cost: int = UpgradeCatalog.get_cost(upgrade_id, level)
	if not spend_coins(cost):
		Log.p("[SaveManager] för lite mynt för ", upgrade_id, " (kostar ", cost, ")")
		return false
	# spend_coins sparade redan — öka nivå (sparar igen)
	upgrades[upgrade_id] = level + 1
	upgrade_changed.emit(upgrade_id, upgrades[upgrade_id])
	save_game()
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_upgrade_purchased"):
		an.log_upgrade_purchased(upgrade_id, UpgradeCatalog.get_display_name(upgrade_id),
			int(upgrades[upgrade_id]), cost, total_coins)
	var dm := get_node_or_null("/root/DailyMissionsManager")
	if dm and dm.has_method("on_upgrade_purchased"):
		dm.on_upgrade_purchased(upgrade_id, int(upgrades[upgrade_id]))
	Log.p("[SaveManager] köpt ", upgrade_id, " → nivå ", upgrades[upgrade_id], " (−", cost, " mynt)")
	return true


# ===========================================================================
# Skins (default + skin_a + skin_b)
# ===========================================================================

func is_skin_unlocked(skin_id: String) -> bool:
	return unlocked_skins.has(skin_id)


func unlock_skin(skin_id: String) -> void:
	if skin_id.is_empty() or unlocked_skins.has(skin_id):
		return
	unlocked_skins.append(skin_id)
	skin_unlocked.emit(skin_id)
	save_game()


func equip_skin(skin_id: String) -> bool:
	if not is_skin_unlocked(skin_id):
		return false
	equipped_skin = skin_id
	skin_equipped.emit(skin_id)
	save_game()
	return true


## Lås upp med mynt (kostnad från SkinCatalog). Returnerar true vid lyckat köp.
func try_unlock_skin(skin_id: String) -> bool:
	if skin_id.is_empty() or not SkinCatalog.DEFS.has(skin_id):
		return false
	if is_skin_unlocked(skin_id):
		Log.p("[SaveManager] skin redan upplåst: ", skin_id)
		return false
	var cost: int = SkinCatalog.get_unlock_cost(skin_id)
	if cost > 0 and not spend_coins(cost):
		Log.p("[SaveManager] för lite mynt för skin ", skin_id, " (kostar ", cost, ")")
		return false
	# Gratis (cost 0) eller betald — lägg till utan dubbel save-on-spend only
	if not unlocked_skins.has(skin_id):
		unlocked_skins.append(skin_id)
		skin_unlocked.emit(skin_id)
	save_game()
	Log.p("[SaveManager] skin upplåst: ", skin_id)
	return true


## Lås upp (om behövs) och equip. För gratis default.
func try_equip_skin(skin_id: String) -> bool:
	if not is_skin_unlocked(skin_id):
		return false
	return equip_skin(skin_id)


func get_equipped_skin() -> String:
	return equipped_skin


func get_unlocked_skins() -> PackedStringArray:
	return unlocked_skins.duplicate()


# ===========================================================================
# Debug / reset
# ===========================================================================

## Rader all progress (debug / settings "radera data").
func reset_all_progress() -> void:
	_reset_to_defaults()
	save_game()
	var dm := get_node_or_null("/root/DailyMissionsManager")
	if dm and dm.has_method("reset_runtime_state"):
		dm.reset_runtime_state()
	Log.p("[SaveManager] progress nollställd")


# ===========================================================================
# Settings (Options)
# ===========================================================================

func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	apply_settings()
	# AudioManager reagerar via settings_changed
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("set_enabled"):
		am.set_enabled(enabled)
	save_game()
	settings_changed.emit()


func set_vibration_enabled(enabled: bool) -> void:
	vibration_enabled = enabled
	save_game()
	settings_changed.emit()


func set_control_type(type: String) -> void:
	if type != CONTROL_SWIPE and type != CONTROL_BUTTONS:
		type = CONTROL_SWIPE
	control_type = type
	save_game()
	settings_changed.emit()


func is_sound_enabled() -> bool:
	return sound_enabled


func is_vibration_enabled() -> bool:
	return vibration_enabled


func get_control_type() -> String:
	return control_type


func use_swipe_controls() -> bool:
	return control_type != CONTROL_BUTTONS


func get_audio_volume(category: String) -> float:
	if audio_volumes.is_empty():
		audio_volumes = DEFAULT_AUDIO_VOLUMES.duplicate()
	return float(audio_volumes.get(category, DEFAULT_AUDIO_VOLUMES.get(category, 1.0)))


func set_audio_volume(category: String, linear: float) -> void:
	if audio_volumes.is_empty():
		audio_volumes = DEFAULT_AUDIO_VOLUMES.duplicate()
	if not DEFAULT_AUDIO_VOLUMES.has(category):
		return
	audio_volumes[category] = clampf(linear, 0.0, 1.0)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("set_category_volume"):
		am.set_category_volume(category, float(audio_volumes[category]))
	save_game()
	settings_changed.emit()


func get_all_audio_volumes() -> Dictionary:
	if audio_volumes.is_empty():
		audio_volumes = DEFAULT_AUDIO_VOLUMES.duplicate()
	return audio_volumes.duplicate()


# ===========================================================================
# IAP / Remove Ads (hook för framtida Play Billing)
# ===========================================================================

func is_ads_removed() -> bool:
	return ads_removed


## Anropas när Remove Ads köps, återställs via restore purchases, eller debug.
func set_ads_removed(removed: bool) -> void:
	if ads_removed == removed:
		return
	ads_removed = removed
	save_game()
	Log.p("[SaveManager] ads_removed = ", ads_removed)
	settings_changed.emit()
	var am := get_node_or_null("/root/AdManager")
	if am and am.has_method("load_interstitial"):
		# Uppdatera ad-state (skip load om removed)
		if removed:
			pass
		else:
			am.load_interstitial()
			if am.has_method("load_rewarded"):
				am.load_rewarded()


## Applicera runtime-effekter (ljud-mute etc.) efter load eller ändring.
func apply_settings() -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, not sound_enabled)
	Log.p("[SaveManager] apply_settings — mute=", not sound_enabled)


## Mobil-vibration om tillåten (no-op på desktop utan stöd).
func try_vibrate(duration_ms: int = 40) -> void:
	if not vibration_enabled:
		return
	# Godot 4 Input.vibrate_handheld
	if Input.has_method("vibrate_handheld"):
		Input.vibrate_handheld(duration_ms)


# ===========================================================================
# Achievements (data-lager; logik i AchievementManager)
# ===========================================================================

func set_achievement_stats(stats: Dictionary) -> void:
	achievement_stats = stats.duplicate()
	mark_dirty()


func set_achievements_unlocked(ids: PackedStringArray) -> void:
	achievements_unlocked = ids.duplicate()
	save_game()


func get_achievements_unlocked() -> PackedStringArray:
	return achievements_unlocked.duplicate()


func get_achievement_stats() -> Dictionary:
	return achievement_stats.duplicate()


func _reset_to_defaults() -> void:
	total_coins = 0
	highscore_raw = 0
	highscore_session = 0
	highscore_absolute = 0
	highscore_hardcore = 0
	upgrades = DEFAULT_UPGRADES.duplicate()
	unlocked_skins = PackedStringArray([SKIN_DEFAULT])
	equipped_skin = SKIN_DEFAULT
	sound_enabled = true
	vibration_enabled = true
	control_type = CONTROL_SWIPE
	audio_volumes = DEFAULT_AUDIO_VOLUMES.duplicate()
	ads_removed = false
	achievements_unlocked = PackedStringArray()
	achievement_stats = {}
	daily_last_claim_utc_date = ""
	daily_streak_day_index = 0
	daily_pending_battery_pct = 0
	daily_last_seen_utc_date = ""
	daily_last_seen_unix = 0
	daily_last_seen_local_offset_min = 0
	daily_monotonic_play_msec_total = 0
	daily_clock_jump_flagged = false
	daily_missed_logged_utc_date = ""
	daily_mission_date_local = ""
	daily_mission_ids = []
	daily_mission_progress = {}
	daily_mission_state = {}
	lifetime_progress = {}
	lifetime_claimed = {}
