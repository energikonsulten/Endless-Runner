extends SceneTree
## 0.3.0-b Headless deterministic unit test suite (Q1-Q13 + feature-flag rollback).
## Run: Godot --headless --path . --script res://tests/test_daily_missions.gd -- --selftest-daily

var _passed: int = 0
var _failed: int = 0
var _events: Array[Dictionary] = []


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await process_frame
	var sm := root.get_node_or_null("/root/SaveManager")
	var an := root.get_node_or_null("/root/AnalyticsManager")
	var dm := root.get_node_or_null("/root/DailyMissionsManager")
	var ad := root.get_node_or_null("/root/AdManager")

	if sm == null or an == null or dm == null:
		printerr("[FAIL] Missing autoloads: sm=", sm, " an=", an, " dm=", dm)
		quit(1)
		return

	if an.has_signal("event_logged"):
		an.event_logged.connect(func(ev_name: String, payload: Dictionary) -> void:
			_events.append({"event": ev_name, "data": payload.duplicate(true)})
		)

	print("=== Cyber Runner 0.3.0-b Headless Unit Tests (Q1-Q13 + Rollback) ===")
	_test_q1_first_claim(sm, dm)
	_test_q2_streak_cycle(sm, dm)
	_test_q3_missed_day(sm, dm)
	_test_q4_clock_backward(sm, dm)
	_test_q5_in_session_clock_jump(sm, dm)
	_test_q6_timezone_travel(sm, dm)
	_test_q7_missions_progress_and_claim(sm, dm)
	_test_q8_missions_midnight_rollover_and_expire(sm, dm)
	_test_q9_run_crossing_midnight(sm, dm)
	_test_q10_lifetime_milestones(sm, dm)
	_test_q11_battery_fill_cap_and_consume(sm, dm)
	_test_q12_offline_cold_restart_and_legacy_save(sm, dm)
	_test_q13_ads_isolation(sm, dm, ad)
	_test_rollback_feature_flag(sm, dm)

	print("=== SUMMARY: passed=%d failed=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _reset(sm: Node, dm: Node) -> void:
	_events.clear()
	sm.reset_all_progress()
	dm.set_feature_enabled(true)
	dm.clear_mock_clock()
	dm.reset_session_clock_anchor()
	dm._in_run = false
	dm._lifetime_completed_logged.clear()


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _count_events(ev_name: String) -> int:
	var c := 0
	for e in _events:
		if str(e["event"]) == ev_name:
			c += 1
	return c


func _last_event(ev_name: String) -> Dictionary:
	for i in range(_events.size() - 1, -1, -1):
		if str(_events[i]["event"]) == ev_name:
			return _events[i]["data"]
	return {}


func _clk(utc_date: String, unix_now: int, mono_ms: int = 1000, local_date: String = "", offset_min: int = 60) -> Dictionary:
	return {
		"utc_date": utc_date,
		"local_date": local_date if local_date != "" else utc_date,
		"unix_now": unix_now,
		"local_offset_min": offset_min,
		"monotonic_msec": mono_ms,
	}


func _test_q1_first_claim(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	dm.set_mock_clock(_clk("2026-12-20", 1797768000, 1000))
	var st: Dictionary = dm.check_checkpoint("main_menu")
	_assert(bool(st["can_claim"]), "Q1: first claim should be allowed")
	_assert(int(st["next_day_index"]) == 1, "Q1: first claim should be day 1")
	var r1: Dictionary = dm.claim_daily_reward()
	_assert(bool(r1["ok"]), "Q1: claim_daily_reward ok")
	_assert(int(r1["streak_day"]) == 1 and int(r1["coins"]) == 3, "Q1: day 1 gives 3 coins")
	_assert(int(sm.total_coins) == 3, "Q1: bank increased by 3")
	_assert(_count_events("daily_claimed") == 1, "Q1: daily_claimed logged once")
	# Second start same UTC day
	dm.reset_session_clock_anchor()
	dm.set_mock_clock(_clk("2026-12-20", 1797771600, 2000))
	var r2: Dictionary = dm.claim_daily_reward()
	_assert(not bool(r2["ok"]), "Q1: second claim same UTC day blocked")
	_assert(_count_events("daily_claimed") == 1, "Q1: no duplicate daily_claimed")
	print("[PASS] Q1 first claim")


func _test_q2_streak_cycle(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	var dates := ["2026-12-01", "2026-12-02", "2026-12-03", "2026-12-04", "2026-12-05", "2026-12-06", "2026-12-07", "2026-12-08"]
	var expected_days := [1, 2, 3, 4, 5, 6, 7, 1]
	var expected_coins := [3, 5, 6, 7, 9, 12, 18, 3]
	var base_unix := 1796126400
	var seven_day_sum := 0
	for i in range(dates.size()):
		dm.reset_session_clock_anchor()
		dm.set_mock_clock(_clk(dates[i], base_unix + i * 86400, 1000))
		var r: Dictionary = dm.claim_daily_reward()
		_assert(bool(r["ok"]), "Q2: day %d claim ok" % (i + 1))
		_assert(int(r["streak_day"]) == expected_days[i], "Q2: step %d expected day %d got %d" % [i, expected_days[i], int(r["streak_day"])])
		_assert(int(r["coins"]) == expected_coins[i], "Q2: step %d coins match" % i)
		if i < 7:
			seven_day_sum += int(r["coins"])
	_assert(seven_day_sum == 60, "Q2: 7-day cycle sums to 60 (= 100%% of R)")
	_assert(_count_events("daily_claimed") == 8, "Q2: 8 daily_claimed events")
	print("[PASS] Q2 streak 1..7 -> 1 cycle")


func _test_q3_missed_day(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	var base_unix := 1796126400
	dm.set_mock_clock(_clk("2026-12-01", base_unix, 1000))
	dm.claim_daily_reward()
	dm.reset_session_clock_anchor()
	dm.set_mock_clock(_clk("2026-12-02", base_unix + 86400, 1000))
	dm.claim_daily_reward()
	_assert(int(sm.daily_streak_day_index) == 2, "Q3: streak reached 2")
	# Skip 2026-12-03 -> land on 2026-12-04 (+2 days, >48h)
	dm.reset_session_clock_anchor()
	dm.set_mock_clock(_clk("2026-12-04", base_unix + 3 * 86400 + 3600, 1000))
	var st: Dictionary = dm.check_checkpoint("main_menu")
	_assert(bool(st["missed_detected"]), "Q3: missed_detected true")
	_assert(_count_events("daily_missed_detected") == 1, "Q3: daily_missed_detected logged once")
	# Second checkpoint same day must not log duplicate
	dm.check_checkpoint("main_menu")
	_assert(_count_events("daily_missed_detected") == 1, "Q3: no duplicate daily_missed_detected")
	var r: Dictionary = dm.claim_daily_reward()
	_assert(bool(r["ok"]) and int(r["streak_day"]) == 1, "Q3: reset to day 1 immediately claimable")
	_assert(int(sm.total_coins) == 3 + 5 + 3, "Q3: no retroactive claims and no clawback")
	print("[PASS] Q3 missed day")


func _test_q4_clock_backward(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	var base_unix := 1797768000
	dm.set_mock_clock(_clk("2026-12-20", base_unix, 1000))
	dm.claim_daily_reward()
	var saved_seen_utc: String = sm.daily_last_seen_utc_date
	var saved_seen_unix: int = sm.daily_last_seen_unix
	# Turn clock backward 1 day
	dm.reset_session_clock_anchor()
	dm.set_mock_clock(_clk("2026-12-19", base_unix - 86400, 1000))
	var st: Dictionary = dm.check_checkpoint("main_menu")
	_assert(bool(st["clock_backward"]), "Q4: clock_backward detected")
	_assert(not bool(st["can_claim"]), "Q4: no claim when clock backward")
	_assert(str(st["status_text"]) == "Kom tillbaka imorgon", "Q4: neutral status text")
	_assert(sm.daily_last_seen_utc_date == saved_seen_utc, "Q4: last_seen_utc never moves backward")
	_assert(sm.daily_last_seen_unix == saved_seen_unix, "Q4: last_seen_unix never moves backward")
	_assert(int(sm.daily_streak_day_index) == 1, "Q4: streak untouched")
	# Restore clock to next day -> normal consecutive claim without penalty
	dm.reset_session_clock_anchor()
	dm.set_mock_clock(_clk("2026-12-21", base_unix + 86400, 1000))
	var r: Dictionary = dm.claim_daily_reward()
	_assert(bool(r["ok"]) and int(r["streak_day"]) == 2, "Q4: restored clock resumes streak day 2")
	print("[PASS] Q4 clock backward")


func _test_q5_in_session_clock_jump(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	var base_unix := 1797768000
	dm.set_mock_clock(_clk("2026-12-20", base_unix, 1000))
	dm.claim_daily_reward()
	# Same session (NO reset_session_clock_anchor!): jump wall clock +25h while monotonic only +2s
	dm.set_mock_clock(_clk("2026-12-21", base_unix + 90000, 3000))
	var st: Dictionary = dm.check_checkpoint("main_menu")
	_assert(bool(sm.daily_clock_jump_flagged), "Q5: daily_clock_jump_flagged set on >10m wall jump")
	_assert(not bool(st["can_claim"]), "Q5: conservative branch blocks claim after in-session forward jump")
	var r: Dictionary = dm.claim_daily_reward()
	_assert(not bool(r["ok"]), "Q5: claim rejected in conservative branch")
	print("[PASS] Q5 in-session clock jump")


func _test_q6_timezone_travel(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	var base_unix := 1797768000
	# Claim in UTC+1
	dm.set_mock_clock(_clk("2026-12-20", base_unix, 1000, "2026-12-20", 60))
	var r1: Dictionary = dm.claim_daily_reward()
	_assert(bool(r1["ok"]) and int(r1["streak_day"]) == 1, "Q6: initial claim day 1")
	# Travel east across dateline: local_date jumps to 2026-12-21, UTC is STILL 2026-12-20
	dm.reset_session_clock_anchor()
	dm.set_mock_clock(_clk("2026-12-20", base_unix + 3600, 1000, "2026-12-21", 780))
	var r2: Dictionary = dm.claim_daily_reward()
	_assert(not bool(r2["ok"]), "Q6: eastbound TZ jump does not grant extra claim on same UTC day")
	# Travel west: local_date goes back to 2026-12-19, UTC advances to 2026-12-21
	dm.reset_session_clock_anchor()
	dm.set_mock_clock(_clk("2026-12-21", base_unix + 86400, 1000, "2026-12-20", -600))
	var r3: Dictionary = dm.claim_daily_reward()
	_assert(bool(r3["ok"]) and int(r3["streak_day"]) == 2, "Q6: UTC+1 day advances streak to day 2 regardless of offset")
	print("[PASS] Q6 timezone/travel")


func _test_q7_missions_progress_and_claim(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	dm.set_mock_clock(_clk("2026-12-20", 1797768000, 1000))
	dm.check_checkpoint("main_menu")
	var ms: Array = dm.get_daily_missions()
	_assert(ms.size() == 3, "Q7: 3 daily missions selected")
	var first_id: String = str(ms[0]["id"])
	var pre_claim: Dictionary = dm.claim_daily_mission(first_id)
	_assert(not bool(pre_claim["ok"]), "Q7: cannot claim before target reached")
	# Complete all 3 runs with enough coins/distance/level/powerups/UG to finish any selected daily mission
	for _i in range(3):
		dm.on_run_started()
		dm.on_run_powerup_used()
		dm.on_run_powerup_used()
		dm.on_run_level_reached(4)
		dm.on_run_visited_underground()
		dm.on_run_ended({"distance": 250, "run_coins": 20, "level": 4, "floor_level": -1, "cause": "obstacle"})
	_assert(_count_events("mission_completed") >= 3, "Q7: mission_completed logged")
	var coins_before: int = int(sm.total_coins)
	var cl: Dictionary = dm.claim_daily_mission(first_id)
	_assert(bool(cl["ok"]), "Q7: manual claim succeeds")
	_assert(int(sm.total_coins) == coins_before + int(cl["coins"]), "Q7: coins credited")
	_assert(_count_events("mission_claimed") == 1, "Q7: mission_claimed logged")
	var cl2: Dictionary = dm.claim_daily_mission(first_id)
	_assert(not bool(cl2["ok"]), "Q7: double claim blocked")
	print("[PASS] Q7 missions progress + claim")


func _test_q8_missions_midnight_rollover_and_expire(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	var base_unix := 1797768000
	dm.set_mock_clock(_clk("2026-12-20", base_unix, 1000, "2026-12-20", 60))
	dm.check_checkpoint("main_menu")
	var old_ids: Array = sm.daily_mission_ids.duplicate()
	# Complete missions but leave unclaimed
	for _i in range(3):
		dm.on_run_started()
		dm.on_run_ended({"distance": 300, "run_coins": 30, "level": 5, "floor_level": -1, "cause": "obstacle", "powerups_used": 2, "visited_ug": true})
	# Pass local midnight
	dm.reset_session_clock_anchor()
	dm.set_mock_clock(_clk("2026-12-21", base_unix + 86400, 1000, "2026-12-21", 60))
	dm.check_checkpoint("main_menu")
	_assert(_count_events("mission_expired") == 3, "Q8: 3 unclaimed completed missions logged mission_expired")
	_assert(sm.daily_mission_date_local == "2026-12-21", "Q8: mission date rolled to new local day")
	for mid in sm.daily_mission_ids:
		_assert(str(sm.daily_mission_state.get(mid, "")) == "active", "Q8: new day missions start active")
		_assert(int(sm.daily_mission_progress.get(mid, -1)) == 0, "Q8: new day progress starts at 0")
	_assert(old_ids.size() == 3, "Q8: had 3 old ids")
	print("[PASS] Q8 midnight rollover + expired")


func _test_q9_run_crossing_midnight(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	var base_unix := 1797807540 # 22:59 UTC / 23:59 CET
	dm.set_mock_clock(_clk("2026-12-20", base_unix, 1000, "2026-12-20", 60))
	dm.check_checkpoint("main_menu")
	dm.on_run_started()
	# Cross local midnight MID-RUN!
	dm.set_mock_clock(_clk("2026-12-20", base_unix + 120, 121000, "2026-12-21", 60))
	dm.check_checkpoint("mid_run_guard")
	_assert(sm.daily_mission_date_local == "2026-12-20", "Q9: never rolls over mid-run")
	# Finish run -> evaluated on 2026-12-20 missions
	dm.on_run_ended({"distance": 500, "run_coins": 50, "level": 5, "floor_level": -1, "cause": "obstacle", "powerups_used": 3, "visited_ug": true})
	_assert(sm.daily_mission_date_local == "2026-12-20", "Q9: run_end finishes on old day")
	_assert(_count_events("mission_completed") >= 1, "Q9: old day mission completed")
	# Now DeathScreen checkpoint rotates to new day
	dm.check_checkpoint("death_screen")
	_assert(sm.daily_mission_date_local == "2026-12-21", "Q9: rotates at DeathScreen checkpoint after run_end")
	_assert(_count_events("mission_expired") >= 1, "Q9: unclaimed old-day completed mission expired at checkpoint")
	print("[PASS] Q9 run crossing midnight")


func _test_q10_lifetime_milestones(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	var base_unix := 1797768000
	dm.set_mock_clock(_clk("2026-12-20", base_unix, 1000))
	dm.check_checkpoint("main_menu")
	for _i in range(10):
		dm.on_run_started()
		dm.on_run_ended({"distance": 120, "run_coins": 70, "level": 6, "floor_level": 0, "cause": "obstacle"})
	dm.on_upgrade_purchased("run_speed", 1)
	# Even with clock backward, lifetime milestones remain claimable and intact!
	dm.reset_session_clock_anchor()
	dm.set_mock_clock(_clk("2026-12-18", base_unix - 172800, 1000))
	dm.check_checkpoint("main_menu")
	var r_runs: Dictionary = dm.claim_lifetime_milestone("LT_RUNS", 10)
	var r_dist: Dictionary = dm.claim_lifetime_milestone("LT_DIST", 1000)
	var r_coins: Dictionary = dm.claim_lifetime_milestone("LT_COINS", 600)
	var r_lvl: Dictionary = dm.claim_lifetime_milestone("LT_LEVEL", 5)
	var r_up: Dictionary = dm.claim_lifetime_milestone("LT_UPGRADES", 1)
	_assert(bool(r_runs["ok"]) and bool(r_dist["ok"]) and bool(r_coins["ok"]) and bool(r_lvl["ok"]) and bool(r_up["ok"]), "Q10: all 5 lifetime milestones claimable even when clock backward")
	var r_dup: Dictionary = dm.claim_lifetime_milestone("LT_RUNS", 10)
	_assert(not bool(r_dup["ok"]), "Q10: lifetime threshold claimable only once")
	print("[PASS] Q10 lifetime milestones")


func _test_q11_battery_fill_cap_and_consume(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	var base_unix := 1796126400
	var dates := ["2026-12-01", "2026-12-02", "2026-12-03", "2026-12-04", "2026-12-05", "2026-12-06", "2026-12-07"]
	for i in range(dates.size()):
		dm.reset_session_clock_anchor()
		dm.set_mock_clock(_clk(dates[i], base_unix + i * 86400, 1000))
		dm.claim_daily_reward()
	# Day 3 (+5) + Day 5 (+5) + Day 7 (+10) = 20 raw, MUST cap at 10!
	_assert(int(sm.daily_pending_battery_pct) == 10, "Q11: pending battery capped at +10%%")
	var consumed: int = dm.consume_pending_battery_pct()
	_assert(consumed == 10, "Q11: run start consumes +10%%")
	_assert(int(sm.daily_pending_battery_pct) == 0, "Q11: saved pending battery immediately reset to 0")
	_assert(dm.consume_pending_battery_pct() == 0, "Q11: second consume returns 0")
	print("[PASS] Q11 battery fill cap & one-time consume")


func _test_q12_offline_cold_restart_and_legacy_save(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	dm.set_mock_clock(_clk("2026-12-20", 1797768000, 1000))
	dm.claim_daily_reward()
	sm.save_game()
	# Simulate cold restart reload from disk
	sm._reset_to_defaults()
	sm.load_game()
	dm.reset_session_clock_anchor()
	_assert(sm.daily_last_claim_utc_date == "2026-12-20", "Q12: daily_last_claim_utc_date persisted")
	_assert(int(sm.daily_streak_day_index) == 1, "Q12: daily_streak_day_index persisted")
	_assert(int(sm.total_coins) == 3, "Q12: total_coins persisted")
	# Legacy save without [daily_missions] section loads cleanly
	var legacy := ConfigFile.new()
	legacy.set_value("meta", "version", 6)
	legacy.set_value("progress", "total_coins", 123)
	legacy.save(sm.save_path)
	sm.load_game()
	_assert(int(sm.total_coins) == 123, "Q12: legacy total_coins untouched")
	_assert(sm.daily_last_claim_utc_date == "" and int(sm.daily_streak_day_index) == 0, "Q12: legacy save defaults daily keys cleanly")
	print("[PASS] Q12 offline persistence + legacy save")


func _test_q13_ads_isolation(sm: Node, dm: Node, ad: Node) -> void:
	_reset(sm, dm)
	# Disable ads completely (ads_removed = true)
	sm.set_ads_removed(true)
	dm.set_mock_clock(_clk("2026-12-20", 1797768000, 1000))
	var r: Dictionary = dm.claim_daily_reward()
	_assert(bool(r["ok"]) and int(r["coins"]) == 3, "Q13: daily claim works identically with ads off")
	if ad != null:
		_assert(int(ad.IV_EVERY_N_RUNS) == 3, "Q13: AdManager IV_EVERY_N_RUNS stays 3")
		_assert(int(ad.IV_MIN_GAP_S) == 180, "Q13: AdManager IV_MIN_GAP_S stays 180")
	print("[PASS] Q13 ads isolation")


func _test_rollback_feature_flag(sm: Node, dm: Node) -> void:
	_reset(sm, dm)
	dm.set_mock_clock(_clk("2026-12-20", 1797768000, 1000))
	dm.claim_daily_reward()
	var coins_before: int = int(sm.total_coins)
	var claim_date_before: String = sm.daily_last_claim_utc_date
	_events.clear()
	# Turn feature flag OFF (rollback)
	dm.set_feature_enabled(false)
	dm.set_mock_clock(_clk("2026-12-21", 1797768000 + 86400, 1000))
	_assert(not bool(dm.get_daily_status().get("can_claim", true)), "Rollback: can_claim false when off")
	_assert(not bool(dm.claim_daily_reward().get("ok", true)), "Rollback: claim blocked when off")
	_assert(dm.get_daily_missions().is_empty(), "Rollback: no daily missions when off")
	dm.on_run_started()
	dm.on_run_ended({"distance": 500, "run_coins": 50, "level": 5, "floor_level": -1, "cause": "obstacle"})
	_assert(_events.is_empty(), "Rollback: 0 new events emitted when off")
	_assert(int(sm.total_coins) == coins_before, "Rollback: credited coins untouched")
	_assert(sm.daily_last_claim_utc_date == claim_date_before, "Rollback: saved daily_* keys left untouched")
	dm.set_feature_enabled(true)
	print("[PASS] Rollback feature flag OFF")
