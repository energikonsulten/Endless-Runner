extends Node
## Autoload: 0.3.0-b Daily rewards (day 1-7) + 3 local daily missions + 5 lifetime milestones.
## Completely local: no network calls, no permissions, no ads in claim flow, no off-device events.
## Spec: /home/box/CyberRunner/docs/drafts/daily_missions_design_030.md

signal state_changed
signal mission_toast_requested(text: String)

## Calibrated reference value R (typical run coins in Cyber Runner).
## Basis: UpgradeCatalog base costs 35-50 (+30-40/lvl); QA UG+street coin rate yields ~40-100 coins/run.
## With R = 60: 7-day daily ladder sums to 60 coins (= 100% of R) + max +20% one-time battery.
const REF_RUN_COINS: int = 60

const MAX_PENDING_BATTERY_PCT: int = 10
const CLOCK_BACKWARD_TOLERANCE_SEC: int = 300
const CLOCK_JUMP_THRESHOLD_SEC: int = 600
const MISSED_DAY_UNIX_SEC: int = 48 * 3600
const NEW_ACCOUNT_UG_AGE_SEC: int = 7 * 86400

## Daily reward ladder day 1-7 (§1.3): pct of R + one-time starting battery fill %.
const DAILY_LADDER: Array[Dictionary] = [
	{"day": 1, "pct": 0.05, "coins": 3, "battery_pct": 0},
	{"day": 2, "pct": 0.08, "coins": 5, "battery_pct": 0},
	{"day": 3, "pct": 0.10, "coins": 6, "battery_pct": 5},
	{"day": 4, "pct": 0.12, "coins": 7, "battery_pct": 0},
	{"day": 5, "pct": 0.15, "coins": 9, "battery_pct": 5},
	{"day": 6, "pct": 0.20, "coins": 12, "battery_pct": 0},
	{"day": 7, "pct": 0.30, "coins": 18, "battery_pct": 10},
]

## Daily mission pool D1-D7 (§2.2). No Hardcore, ad, or purchase requirements.
const DAILY_MISSION_POOL: Dictionary = {
	"D1": {"id": "D1", "title": "Play 3 runs", "tier": "easy", "target": 3, "coins": 3},
	"D2": {"id": "D2", "title": "Collect 30 coins", "tier": "easy", "target": 30, "coins": 3},
	"D3": {"id": "D3", "title": "Run 400 m", "tier": "easy", "target": 400, "coins": 3},
	"D4": {"id": "D4", "title": "Reach level 3", "tier": "perf", "target": 3, "coins": 5},
	"D5": {"id": "D5", "title": "Use 2 power-ups", "tier": "perf", "target": 2, "coins": 3},
	"D6": {"id": "D6", "title": "Survive 150 m without battery death", "tier": "perf", "target": 1, "min_dist": 150, "coins": 5},
	"D7": {"id": "D7", "title": "Visit Underground", "tier": "perf", "target": 1, "coins": 5},
}

const EASY_POOL: Array[String] = ["D1", "D2", "D3"]
const PERF_POOL: Array[String] = ["D4", "D5", "D6", "D7"]

## 5 Lifetime milestones (§2.3), unaffected by date/clock rules.
const LIFETIME_DEFS: Array[Dictionary] = [
	{"id": "LT_DIST", "title": "Total distance", "metric": "distance", "thresholds": [1000, 5000, 15000, 50000], "coins": 6, "unit": "m"},
	{"id": "LT_RUNS", "title": "Total runs", "metric": "runs", "thresholds": [10, 50, 100, 500], "coins": 6, "unit": ""},
	{"id": "LT_COINS", "title": "Total coins collected", "metric": "coins", "thresholds": [600, 3000, 6000, 30000], "coins": 6, "unit": ""},
	{"id": "LT_LEVEL", "title": "Highest level", "metric": "max_level", "thresholds": [5, 10, 15, 20], "coins": 6, "unit": ""},
	{"id": "LT_UPGRADES", "title": "Upgrades bought", "metric": "upgrades", "thresholds": [1, 5, 10], "coins": 9, "unit": ""},
]

## Feature flag (default ON; rollback = false → no panel, no claims, no events, save keys untouched).
var feature_enabled: bool = true

## Injectable clock for deterministic headless tests (Q1-Q13). Empty = real Godot Time.
var _mock_clock: Dictionary = {}

## Session monotonic tracking (§3.2).
var _session_anchor_set: bool = false
var _session_last_unix: int = 0
var _session_last_mono_msec: int = 0
var _in_session_forward_jump_blocked: bool = false

## Run lifecycle guard (§5.3: never reset missions mid-run).
var _in_run: bool = false
var _run_powerups_used: int = 0
var _run_visited_ug: bool = false
var _run_max_level: int = 1
var _run_toasted_ids: Dictionary = {}

## Per-run delta tracking so Extra Life / Continue resumes cleanly without double-counting.
var _run_counted: bool = false
var _run_credited_distance: int = 0
var _run_credited_coins: int = 0
var _run_credited_powerups: int = 0
var _run_credited_d6: bool = false
var _run_credited_ug: bool = false

## Track already-logged lifetime completions in-memory so we don't duplicate mission_completed.
var _lifetime_completed_logged: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--daily-missions-off"):
		feature_enabled = false
	if feature_enabled:
		check_checkpoint("app_start")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		on_app_resumed()


func is_feature_enabled() -> bool:
	return feature_enabled


func set_feature_enabled(enabled: bool) -> void:
	feature_enabled = enabled
	state_changed.emit()


# ===========================================================================
# Clock abstraction (default: Godot Time; injectable for tests)
# ===========================================================================

func set_mock_clock(clock: Dictionary) -> void:
	_mock_clock = clock.duplicate(true)


func clear_mock_clock() -> void:
	_mock_clock.clear()


## Simulates a cold process restart in tests (resets monotonic session anchor).
func reset_session_clock_anchor() -> void:
	_session_anchor_set = false
	_session_last_unix = 0
	_session_last_mono_msec = 0
	_in_session_forward_jump_blocked = false


## Re-anchors the in-session wall/monotonic baseline after OS sleep/background resume
## so Android doze (where Time.get_ticks_msec() pauses) does not trigger a false forward-jump block.
## Does NOT bypass UTC / last_seen / clock_backward rules.
func on_app_resumed() -> void:
	if not feature_enabled:
		return
	var clk := _now()
	_session_anchor_set = true
	_session_last_unix = int(clk["unix_now"])
	_session_last_mono_msec = int(clk["monotonic_msec"])


## Clears all in-memory runtime state (called from SaveManager.reset_all_progress()).
func reset_runtime_state() -> void:
	_lifetime_completed_logged.clear()
	_in_run = false
	_run_powerups_used = 0
	_run_visited_ug = false
	_run_max_level = 1
	_run_toasted_ids.clear()
	_run_counted = false
	_run_credited_distance = 0
	_run_credited_coins = 0
	_run_credited_powerups = 0
	_run_credited_d6 = false
	_run_credited_ug = false
	_in_session_forward_jump_blocked = false
	_session_anchor_set = false
	_session_last_unix = 0
	_session_last_mono_msec = 0
	state_changed.emit()


func _now() -> Dictionary:
	if not _mock_clock.is_empty():
		return {
			"utc_date": str(_mock_clock.get("utc_date", "2026-12-20")),
			"local_date": str(_mock_clock.get("local_date", str(_mock_clock.get("utc_date", "2026-12-20")))),
			"unix_now": int(_mock_clock.get("unix_now", 0)),
			"local_offset_min": int(_mock_clock.get("local_offset_min", 0)),
			"monotonic_msec": int(_mock_clock.get("monotonic_msec", 0)),
		}
	var utc_dt: Dictionary = Time.get_datetime_dict_from_system(true)
	var loc_dt: Dictionary = Time.get_datetime_dict_from_system(false)
	var tz: Dictionary = Time.get_time_zone_from_system()
	return {
		"utc_date": "%04d-%02d-%02d" % [int(utc_dt.get("year", 2026)), int(utc_dt.get("month", 1)), int(utc_dt.get("day", 1))],
		"local_date": "%04d-%02d-%02d" % [int(loc_dt.get("year", 2026)), int(loc_dt.get("month", 1)), int(loc_dt.get("day", 1))],
		"unix_now": int(Time.get_unix_time_from_system()),
		"local_offset_min": int(tz.get("bias", 0)),
		"monotonic_msec": int(Time.get_ticks_msec()),
	}


## Pure civil-date to days since 1970-01-01 (Howard Hinnant algorithm). Handles leap years cleanly.
static func utc_date_to_days(date_str: String) -> int:
	var parts := date_str.split("-")
	if parts.size() != 3:
		return 0
	var y: int = int(parts[0])
	var m: int = int(parts[1])
	var d: int = int(parts[2])
	if m <= 2:
		y -= 1
	var era: int = int(floor(float(y) / 400.0))
	var yoe: int = y - era * 400
	var mp: int = m + (-3 if m > 2 else 9)
	var doy: int = int((153 * mp + 2) / 5) + d - 1
	var doe: int = yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy
	return era * 146097 + doe - 719468


## Deterministic 32-bit FNV-1a hash for cross-platform UTC-date mission seeding.
static func _fnv1a_32(s: String) -> int:
	var h: int = 2166136261
	var bytes: PackedByteArray = s.to_utf8_buffer()
	for b in bytes:
		h = int((h ^ int(b)) & 0xFFFFFFFF)
		h = int((h * 16777619) & 0xFFFFFFFF)
	return h


# ===========================================================================
# Checkpoints (app start, MainMenu, DeathScreen after run_end)
# ===========================================================================

func check_checkpoint(_source: String = "menu") -> Dictionary:
	if not feature_enabled:
		return {"enabled": false}
	var sm := _save()
	if sm == null:
		return {"enabled": false}
	var clk := _now()
	_update_monotonic_and_jump_check(sm, clk)
	var status := _evaluate_daily_status(sm, clk, true)
	if not _in_run:
		_check_mission_rollover(sm, clk, bool(status.get("clock_backward", false)))
	state_changed.emit()
	return status


func _update_monotonic_and_jump_check(sm: Node, clk: Dictionary) -> void:
	var unix_now: int = int(clk["unix_now"])
	var mono_now: int = int(clk["monotonic_msec"])
	if not _session_anchor_set:
		_session_anchor_set = true
		_session_last_unix = unix_now
		_session_last_mono_msec = mono_now
		return
	var mono_delta_ms: int = maxi(0, mono_now - _session_last_mono_msec)
	sm.daily_monotonic_play_msec_total += mono_delta_ms
	var wall_delta_s: int = unix_now - _session_last_unix
	var mono_delta_s: float = float(mono_delta_ms) / 1000.0
	var drift_s: float = absf(float(wall_delta_s) - mono_delta_s)
	if drift_s > float(CLOCK_JUMP_THRESHOLD_SEC):
		sm.daily_clock_jump_flagged = true
		if float(wall_delta_s) - mono_delta_s > float(CLOCK_JUMP_THRESHOLD_SEC):
			# Conservative branch (§3.2): do not trust an in-session forward wall jump to unlock claims.
			_in_session_forward_jump_blocked = true
	_session_last_unix = unix_now
	_session_last_mono_msec = mono_now


# ===========================================================================
# Daily reward ladder & clock rules (§1, §3)
# ===========================================================================

func get_daily_status() -> Dictionary:
	if not feature_enabled:
		return {"enabled": false, "can_claim": false}
	var sm := _save()
	if sm == null:
		return {"enabled": false, "can_claim": false}
	var clk := _now()
	return _evaluate_daily_status(sm, clk, false)


func _evaluate_daily_status(sm: Node, clk: Dictionary, allow_side_effects: bool) -> Dictionary:
	var today_utc: String = str(clk["utc_date"])
	var unix_now: int = int(clk["unix_now"])
	var offset_min: int = int(clk["local_offset_min"])
	var last_claim: String = str(sm.daily_last_claim_utc_date)
	var last_seen_utc: String = str(sm.daily_last_seen_utc_date)
	var last_seen_unix: int = int(sm.daily_last_seen_unix)
	var streak: int = clampi(int(sm.daily_streak_day_index), 0, 7)

	# Rule 3.3.3: clock backward check (strictly UTC + unix with 300s tolerance)
	var clock_backward: bool = false
	if last_seen_utc != "" and today_utc < last_seen_utc:
		clock_backward = true
	if last_seen_unix > 0 and unix_now < last_seen_unix - CLOCK_BACKWARD_TOLERANCE_SEC:
		clock_backward = true
	if last_claim != "" and today_utc < last_claim:
		clock_backward = true

	var can_claim: bool = false
	var already_claimed_today: bool = false
	var missed_detected: bool = false
	var next_day_index: int = clampi(streak, 1, 7) if streak > 0 else 1
	var status_text: String = ""

	if clock_backward:
		can_claim = false
		status_text = "Come back tomorrow"
	elif last_claim == "":
		# Rule 3.3.2: first claim ever
		can_claim = true
		next_day_index = 1
		status_text = "Day 1 ready to claim"
	elif last_claim == today_utc:
		# Rule 3.3.1: already claimed this UTC day
		can_claim = false
		already_claimed_today = true
		next_day_index = streak if streak > 0 else 1
		status_text = "Claimed today"
	else:
		var gap_days: int = utc_date_to_days(today_utc) - utc_date_to_days(last_claim)
		var unix_gap: int = (unix_now - last_seen_unix) if last_seen_unix > 0 else 0
		if gap_days <= 0:
			clock_backward = true
			can_claim = false
			status_text = "Come back tomorrow"
		elif gap_days == 1 and (last_seen_unix == 0 or unix_gap <= MISSED_DAY_UNIX_SEC):
			# Rule 3.3.1: consecutive UTC day (7 -> 1 cycle)
			next_day_index = (streak % 7) + 1
			can_claim = true
			status_text = "Day %d ready to claim" % next_day_index
		else:
			# Rule 3.3.4: missed day (>= +2 UTC days or >48h since last seen)
			missed_detected = true
			next_day_index = 1
			can_claim = true
			status_text = "New streak — Day 1 ready"
			if allow_side_effects and streak > 0 and sm.daily_missed_logged_utc_date != today_utc:
				sm.daily_missed_logged_utc_date = today_utc
				_log_event("daily_missed_detected", {
					"prev_streak_day": streak,
					"gap_days": maxi(gap_days, 2),
					"utc_date": today_utc,
				})
				sm.mark_dirty()

	# Rule 3.2 conservative branch: in-session forward jump >10 min blocks unlocking a new claim.
	if _in_session_forward_jump_blocked and can_claim and last_claim != "":
		can_claim = false
		status_text = "Come back tomorrow"

	# Rule 3.3.6: update last_seen monotonically (never backward)
	if allow_side_effects and not clock_backward:
		var changed := false
		if last_seen_utc == "" or today_utc > last_seen_utc:
			sm.daily_last_seen_utc_date = today_utc
			changed = true
		if unix_now > last_seen_unix:
			sm.daily_last_seen_unix = unix_now
			changed = true
		if sm.daily_last_seen_local_offset_min != offset_min:
			sm.daily_last_seen_local_offset_min = offset_min
			changed = true
		if changed:
			sm.mark_dirty()

	var reward_def: Dictionary = get_ladder_reward(next_day_index)
	return {
		"enabled": true,
		"utc_date": today_utc,
		"can_claim": can_claim,
		"already_claimed_today": already_claimed_today,
		"clock_backward": clock_backward,
		"clock_jump_flagged": bool(sm.daily_clock_jump_flagged),
		"missed_detected": missed_detected,
		"current_streak_day": streak,
		"next_day_index": next_day_index,
		"reward_coins": int(reward_def["coins"]),
		"reward_battery_pct": int(reward_def["battery_pct"]),
		"pending_battery_pct": int(sm.daily_pending_battery_pct),
		"status_text": status_text,
	}


static func get_ladder_reward(day_index: int) -> Dictionary:
	var idx: int = clampi(day_index, 1, 7) - 1
	return DAILY_LADDER[idx]


func claim_daily_reward() -> Dictionary:
	if not feature_enabled:
		return {"ok": false, "reason": "disabled"}
	var sm := _save()
	if sm == null:
		return {"ok": false, "reason": "no_save"}
	var clk := _now()
	_update_monotonic_and_jump_check(sm, clk)
	var st := _evaluate_daily_status(sm, clk, true)
	if not bool(st.get("can_claim", false)):
		return {"ok": false, "reason": "not_claimable", "status": st}

	var day_idx: int = int(st["next_day_index"])
	var coins: int = int(st["reward_coins"])
	var bat_pct: int = int(st["reward_battery_pct"])
	var today_utc: String = str(st["utc_date"])

	# Credit coins via existing SaveManager wallet
	if coins > 0:
		sm.add_coins(coins)

	# Pending battery fill (capped at +10%, never stacks above 10)
	if bat_pct > 0:
		sm.daily_pending_battery_pct = mini(int(sm.daily_pending_battery_pct) + bat_pct, MAX_PENDING_BATTERY_PCT)

	sm.daily_last_claim_utc_date = today_utc
	sm.daily_streak_day_index = day_idx
	sm.daily_missed_logged_utc_date = ""
	sm.save_game()

	_log_event("daily_claimed", {
		"streak_day": day_idx,
		"coins": coins,
		"battery_pct": bat_pct,
		"utc_date": today_utc,
		"coin_balance": int(sm.total_coins),
	})
	state_changed.emit()
	return {
		"ok": true,
		"streak_day": day_idx,
		"coins": coins,
		"battery_pct": bat_pct,
		"pending_battery_pct": int(sm.daily_pending_battery_pct),
		"coin_balance": int(sm.total_coins),
	}


## Consumed once at run start in Game3D; immediately resets saved pending fill to 0.
func consume_pending_battery_pct() -> int:
	if not feature_enabled:
		return 0
	var sm := _save()
	if sm == null:
		return 0
	var pct: int = clampi(int(sm.daily_pending_battery_pct), 0, MAX_PENDING_BATTERY_PCT)
	if pct > 0:
		sm.daily_pending_battery_pct = 0
		sm.save_game()
		state_changed.emit()
	return pct


# ===========================================================================
# Daily missions (3/day, deterministic UTC seed, local midnight rollover)
# ===========================================================================

func select_missions_for_utc_date(utc_date: String, allow_ug: bool = true) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = _fnv1a_32("cyber_runner_daily_v1_" + utc_date)
	var easy: Array[String] = EASY_POOL.duplicate()
	var perf: Array[String] = []
	for pid in PERF_POOL:
		if pid == "D7" and not allow_ug:
			continue
		perf.append(pid)

	var picked: Array[String] = []
	# 1. Guaranteed at least 1 easy mission
	var e_idx: int = rng.randi_range(0, easy.size() - 1)
	picked.append(easy[e_idx])
	easy.remove_at(e_idx)

	# 2. Guaranteed at least 1 performance mission
	var p_idx: int = rng.randi_range(0, perf.size() - 1)
	picked.append(perf[p_idx])
	perf.remove_at(p_idx)

	# 3. Third mission from remaining pool
	var rest: Array[String] = []
	rest.append_array(easy)
	rest.append_array(perf)
	var r_idx: int = rng.randi_range(0, rest.size() - 1)
	picked.append(rest[r_idx])
	return picked


func _is_ug_mission_allowed(sm: Node, unix_now: int) -> bool:
	var iu: int = int(sm.install_unix)
	if iu <= 0 or unix_now <= 0:
		return true
	return (unix_now - iu) >= NEW_ACCOUNT_UG_AGE_SEC


func _check_mission_rollover(sm: Node, clk: Dictionary, clock_backward: bool) -> void:
	if _in_run:
		return
	var local_date: String = str(clk["local_date"])
	var utc_date: String = str(clk["utc_date"])
	var unix_now: int = int(clk["unix_now"])

	# Rule 3.3.3: do not rotate mission date key while clock is backward
	if clock_backward and not sm.daily_mission_ids.is_empty():
		return

	var needs_init: bool = sm.daily_mission_ids.size() != 3 or sm.daily_mission_date_local == ""
	var day_changed: bool = (not needs_init) and sm.daily_mission_date_local != local_date
	if not needs_init and not day_changed:
		return

	if day_changed:
		for mid in sm.daily_mission_ids:
			var st: String = str(sm.daily_mission_state.get(mid, "active"))
			if st == "completed":
				sm.daily_mission_state[mid] = "expired"
				_log_event("mission_expired", {
					"mission_id": mid,
					"utc_date": utc_date,
				})

	var new_ids := select_missions_for_utc_date(utc_date, _is_ug_mission_allowed(sm, unix_now))
	sm.daily_mission_date_local = local_date
	sm.daily_mission_ids = new_ids
	sm.daily_mission_progress = {}
	sm.daily_mission_state = {}
	for mid in new_ids:
		sm.daily_mission_progress[mid] = 0
		sm.daily_mission_state[mid] = "active"
	sm.save_game()


func get_daily_missions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not feature_enabled:
		return out
	var sm := _save()
	if sm == null:
		return out
	if sm.daily_mission_ids.is_empty() and not _in_run:
		check_checkpoint("get_daily_missions")
	for mid in sm.daily_mission_ids:
		var def: Dictionary = DAILY_MISSION_POOL.get(mid, {})
		if def.is_empty():
			continue
		var prog: int = int(sm.daily_mission_progress.get(mid, 0))
		var target: int = int(def["target"])
		var st: String = str(sm.daily_mission_state.get(mid, "active"))
		out.append({
			"id": mid,
			"title": str(def["title"]),
			"progress": mini(prog, target),
			"target": target,
			"coins": int(def["coins"]),
			"state": st,
		})
	return out


func claim_daily_mission(mission_id: String) -> Dictionary:
	if not feature_enabled:
		return {"ok": false, "reason": "disabled"}
	var sm := _save()
	if sm == null:
		return {"ok": false, "reason": "no_save"}
	# Enforce midnight rollover/expiry before paying out an already-open button.
	check_checkpoint("claim_daily_mission")
	if not sm.daily_mission_ids.has(mission_id):
		return {"ok": false, "reason": "not_active_today"}
	if str(sm.daily_mission_state.get(mission_id, "active")) != "completed":
		return {"ok": false, "reason": "not_completed"}
	var def: Dictionary = DAILY_MISSION_POOL.get(mission_id, {})
	var coins: int = int(def.get("coins", 0))
	if coins > 0:
		sm.add_coins(coins)
	sm.daily_mission_state[mission_id] = "claimed"
	sm.save_game()
	_log_event("mission_claimed", {
		"mission_id": mission_id,
		"scope": "daily",
		"coins": coins,
		"coin_balance": int(sm.total_coins),
	})
	state_changed.emit()
	return {"ok": true, "mission_id": mission_id, "coins": coins, "coin_balance": int(sm.total_coins)}


# ===========================================================================
# Run & upgrade hooks (evaluated on discrete events, never per frame)
# ===========================================================================

func on_run_started() -> void:
	if not feature_enabled:
		return
	var sm := _save()
	if sm != null and sm.daily_mission_ids.is_empty():
		check_checkpoint("run_start_init")
	_in_run = true
	_run_powerups_used = 0
	_run_visited_ug = false
	_run_max_level = 1
	_run_toasted_ids.clear()
	_run_counted = false
	_run_credited_distance = 0
	_run_credited_coins = 0
	_run_credited_powerups = 0
	_run_credited_d6 = false
	_run_credited_ug = false


## Called when Extra Life / Continue resumes the same run after DeathScreen.
func on_run_resumed() -> void:
	if not feature_enabled:
		return
	_in_run = true


func on_run_powerup_used() -> void:
	if not feature_enabled or not _in_run:
		return
	_run_powerups_used += 1
	_maybe_toast_in_run("D5", maxi(_run_powerups_used - _run_credited_powerups, 0))


func on_run_level_reached(level: int) -> void:
	if not feature_enabled or not _in_run:
		return
	if level > _run_max_level:
		_run_max_level = level
	_maybe_toast_in_run("D4", _run_max_level)


func on_run_visited_underground() -> void:
	if not feature_enabled or not _in_run:
		return
	if not _run_visited_ug:
		_run_visited_ug = true
		_maybe_toast_in_run("D7", 1)


func _maybe_toast_in_run(mid: String, live_add_or_val: int) -> void:
	if _run_toasted_ids.has(mid):
		return
	var sm := _save()
	if sm == null or not sm.daily_mission_ids.has(mid):
		return
	if str(sm.daily_mission_state.get(mid, "active")) != "active":
		return
	var def: Dictionary = DAILY_MISSION_POOL.get(mid, {})
	if def.is_empty():
		return
	var target: int = int(def["target"])
	var cur: int = int(sm.daily_mission_progress.get(mid, 0))
	var reached: bool = false
	if mid == "D4" or mid == "D7":
		reached = live_add_or_val >= target
	else:
		reached = (cur + live_add_or_val) >= target
	if reached:
		_run_toasted_ids[mid] = true
		mission_toast_requested.emit("Mission complete — claim in menu")


## Called at run_end BEFORE DeathScreen opens. Evaluates against the active run's day (Q9).
func on_run_ended(run_data: Dictionary) -> void:
	if not feature_enabled:
		return
	var sm := _save()
	if sm == null:
		_in_run = false
		return

	var clk := _now()
	var utc_date: String = str(clk["utc_date"])
	var dist: int = maxi(int(run_data.get("distance", 0)), 0)
	var coins: int = maxi(int(run_data.get("run_coins", 0)), 0)
	var level: int = maxi(int(run_data.get("level", _run_max_level)), _run_max_level)
	var cause: String = str(run_data.get("cause", "unknown"))
	var powerups: int = maxi(int(run_data.get("powerups_used", _run_powerups_used)), _run_powerups_used)
	var visited_ug: bool = bool(run_data.get("visited_ug", _run_visited_ug)) or int(run_data.get("floor_level", 0)) == -1

	var run_delta: int = 0 if _run_counted else 1
	var dist_delta: int = maxi(dist - _run_credited_distance, 0)
	var coins_delta: int = maxi(coins - _run_credited_coins, 0)
	var powerups_delta: int = maxi(powerups - _run_credited_powerups, 0)
	var ug_delta: int = 1 if (visited_ug and not _run_credited_ug) else 0

	var newly_completed_count: int = 0

	# 1. Update today's (active run's) 3 daily missions using per-run deltas
	for mid in sm.daily_mission_ids:
		var st: String = str(sm.daily_mission_state.get(mid, "active"))
		if st != "active":
			continue
		var def: Dictionary = DAILY_MISSION_POOL.get(mid, {})
		if def.is_empty():
			continue
		var target: int = int(def["target"])
		var prev: int = int(sm.daily_mission_progress.get(mid, 0))
		var next_val: int = prev
		match mid:
			"D1":
				next_val = prev + run_delta
			"D2":
				next_val = prev + coins_delta
			"D3":
				next_val = prev + dist_delta
			"D4":
				next_val = maxi(prev, level)
			"D5":
				next_val = prev + powerups_delta
			"D6":
				var min_d: int = int(def.get("min_dist", 150))
				if not _run_credited_d6 and dist >= min_d and cause != "battery_empty":
					next_val = prev + 1
					_run_credited_d6 = true
			"D7":
				if ug_delta > 0:
					next_val = prev + ug_delta
		sm.daily_mission_progress[mid] = mini(next_val, target)
		if next_val >= target:
			sm.daily_mission_state[mid] = "completed"
			newly_completed_count += 1
			_log_event("mission_completed", {
				"mission_id": mid,
				"scope": "daily",
				"utc_date": utc_date,
			})

	# 2. Update 5 lifetime milestones using per-run deltas (unaffected by date/clock rules)
	sm.lifetime_progress["distance"] = int(sm.lifetime_progress.get("distance", 0)) + dist_delta
	sm.lifetime_progress["runs"] = int(sm.lifetime_progress.get("runs", 0)) + run_delta
	sm.lifetime_progress["coins"] = int(sm.lifetime_progress.get("coins", 0)) + coins_delta
	sm.lifetime_progress["max_level"] = maxi(int(sm.lifetime_progress.get("max_level", 0)), level)
	newly_completed_count += _check_lifetime_completions(sm)

	_run_counted = true
	_run_credited_distance = maxi(_run_credited_distance, dist)
	_run_credited_coins = maxi(_run_credited_coins, coins)
	_run_credited_powerups = maxi(_run_credited_powerups, powerups)
	if visited_ug:
		_run_credited_ug = true
	_in_run = false
	_update_monotonic_and_jump_check(sm, clk)
	sm.save_game()

	if newly_completed_count > 0:
		mission_toast_requested.emit("Mission complete — claim in menu")
	state_changed.emit()


func on_upgrade_purchased(_upgrade_id: String, _new_level: int) -> void:
	if not feature_enabled:
		return
	var sm := _save()
	if sm == null:
		return
	sm.lifetime_progress["upgrades"] = int(sm.lifetime_progress.get("upgrades", 0)) + 1
	_check_lifetime_completions(sm)
	sm.save_game()
	state_changed.emit()


func _check_lifetime_completions(sm: Node) -> int:
	var newly: int = 0
	for def in LIFETIME_DEFS:
		var lt_id: String = str(def["id"])
		var metric: String = str(def["metric"])
		var cur: int = int(sm.lifetime_progress.get(metric, 0))
		for th in def["thresholds"]:
			var t: int = int(th)
			var key := "%s_%d" % [lt_id, t]
			if bool(sm.lifetime_claimed.get(key, false)):
				continue
			if cur >= t and not _lifetime_completed_logged.has(key):
				_lifetime_completed_logged[key] = true
				newly += 1
				_log_event("mission_completed", {
					"mission_id": key,
					"scope": "lifetime",
					"utc_date": "-",
				})
	return newly


# ===========================================================================
# Lifetime milestones API (§2.3)
# ===========================================================================

func get_lifetime_milestones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not feature_enabled:
		return out
	var sm := _save()
	if sm == null:
		return out
	for def in LIFETIME_DEFS:
		var lt_id: String = str(def["id"])
		var metric: String = str(def["metric"])
		var cur: int = int(sm.lifetime_progress.get(metric, 0))
		var thresholds: Array = def["thresholds"]
		var next_target: int = int(thresholds[thresholds.size() - 1])
		var claimable_threshold: int = -1
		var all_claimed: bool = true
		for th in thresholds:
			var t: int = int(th)
			var key := "%s_%d" % [lt_id, t]
			if not bool(sm.lifetime_claimed.get(key, false)):
				all_claimed = false
				next_target = t
				if cur >= t:
					claimable_threshold = t
				break
		out.append({
			"id": lt_id,
			"title": str(def["title"]),
			"metric": metric,
			"progress": cur,
			"target": next_target,
			"coins": int(def["coins"]),
			"unit": str(def["unit"]),
			"claimable_threshold": claimable_threshold,
			"all_claimed": all_claimed,
		})
	return out


func claim_lifetime_milestone(milestone_id: String, threshold: int) -> Dictionary:
	if not feature_enabled:
		return {"ok": false, "reason": "disabled"}
	var sm := _save()
	if sm == null:
		return {"ok": false, "reason": "no_save"}
	var target_def: Dictionary = {}
	for def in LIFETIME_DEFS:
		if str(def["id"]) == milestone_id:
			target_def = def
			break
	if target_def.is_empty():
		return {"ok": false, "reason": "unknown_milestone"}
	if not (target_def["thresholds"] as Array).has(threshold):
		return {"ok": false, "reason": "invalid_threshold"}
	var key := "%s_%d" % [milestone_id, threshold]
	if bool(sm.lifetime_claimed.get(key, false)):
		return {"ok": false, "reason": "already_claimed"}
	var cur: int = int(sm.lifetime_progress.get(str(target_def["metric"]), 0))
	if cur < threshold:
		return {"ok": false, "reason": "not_reached"}

	var coins: int = int(target_def["coins"])
	if coins > 0:
		sm.add_coins(coins)
	sm.lifetime_claimed[key] = true
	sm.save_game()
	_log_event("mission_claimed", {
		"mission_id": key,
		"scope": "lifetime",
		"coins": coins,
		"coin_balance": int(sm.total_coins),
	})
	state_changed.emit()
	return {"ok": true, "mission_id": key, "coins": coins, "coin_balance": int(sm.total_coins)}


func get_total_claimable_count() -> int:
	if not feature_enabled:
		return 0
	var count: int = 0
	var ds := get_daily_status()
	if bool(ds.get("can_claim", false)):
		count += 1
	for m in get_daily_missions():
		if str(m.get("state", "")) == "completed":
			count += 1
	for lt in get_lifetime_milestones():
		if int(lt.get("claimable_threshold", -1)) > 0:
			count += 1
	return count


# ===========================================================================
# Helpers
# ===========================================================================

func _save() -> Node:
	return get_node_or_null("/root/SaveManager")


func _log_event(event_name: String, payload: Dictionary) -> void:
	if not feature_enabled:
		return
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event(event_name, payload)
