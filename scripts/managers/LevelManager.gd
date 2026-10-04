extends Node
class_name LevelManager
## Nivå + diskret hastighet. Paus-break vid 5/10/15 (Game visar UI).
## Efter break: advance_after_break() → Game kör 10 s upprampning.

# ---------------------------------------------------------------------------
# Signaler
# ---------------------------------------------------------------------------
signal level_changed(new_level: int, speed: float)
## Emittas när en nivå tar slut (före ev. advance).
signal level_completed(completed_level: int)
signal speed_changed(speed: float)
## Emittas när en break-nivå klarats och spelet väntar på Fortsätt.
signal level_break_started(completed_level: int)

# ---------------------------------------------------------------------------
# Balans
# ---------------------------------------------------------------------------
@export var base_speed: float = 380.0
@export var speed_step_per_level: float = 40.0
@export var max_speed_level: int = 15
@export var max_speed: float = 0.0

## Seconds from run start (L1) until reaching level 5 (completing L1–L4).
@export var time_to_level_5_seconds: float = 120.0
## Seconds from reaching level 5 until reaching level 10 (completing L5–L9).
@export var time_level_5_to_10_seconds: float = 120.0

## Nivåer som ger paus (efter att de klarats). Tom = inga level-breaks.
@export var break_levels: Array[int] = []

@export var debug_short_levels: bool = false
@export var debug_level_duration: float = 10.0

## After max_speed_level: tiny speed creep until hard ceiling (fraction of step)
@export var post_max_speed_creep: float = 0.15
@export var post_max_speed_cap_extra: float = 3.0

# ---------------------------------------------------------------------------
# Runtime
# ---------------------------------------------------------------------------
var current_level: int = 1
var _level_elapsed: float = 0.0
var _run_active: bool = false
var _progression_paused: bool = false
## true medan vi väntar på Fortsätt efter 5/10/15
var _waiting_for_break_continue: bool = false
var _break_completed_level: int = 0
var _hardcore: bool = false


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	if not _run_active or _progression_paused:
		return

	_level_elapsed += delta
	if _level_elapsed >= _duration_for_current_settings():
		_complete_and_advance()


# ===========================================================================
# Publik API
# ===========================================================================

## QA only (debug build): --qa-level=N starts the run on level N (magnet / spawn checks at L5, L10).
static func _qa_start_level() -> int:
	if not OS.is_debug_build():
		return 1
	for a in OS.get_cmdline_user_args():
		var s: String = str(a).strip_edges().to_lower()
		if s.begins_with("--qa-level="):
			return clampi(int(s.get_slice("=", 1)), 1, 40)
	return 1


func start_run() -> void:
	current_level = _qa_start_level()
	_level_elapsed = 0.0
	_run_active = true
	_progression_paused = false
	_waiting_for_break_continue = false
	_break_completed_level = 0
	var speed := get_speed_for_level(current_level)
	speed_changed.emit(speed)
	level_changed.emit(current_level, speed)
	_analytics_log("level_manager", {"action": "run_start", "level": current_level, "speed": speed})
	Log.p("[LevelManager] run start — level 1, speed=", speed)


func stop_run() -> void:
	_run_active = false
	_progression_paused = false
	_waiting_for_break_continue = false
	Log.p("[LevelManager] run stop — level ", current_level)


## Återuppta samma run efter död + rewarded continue (nollställer inte nivå).
func resume_run() -> void:
	_run_active = true
	_progression_paused = false
	_waiting_for_break_continue = false
	var speed := get_speed_for_level(current_level)
	speed_changed.emit(speed)
	Log.p("[LevelManager] run resume — level ", current_level, " speed=", speed)


func is_run_active() -> bool:
	return _run_active


func set_progression_paused(value: bool) -> void:
	_progression_paused = value


func is_progression_paused() -> bool:
	return _progression_paused


func is_waiting_for_break() -> bool:
	return _waiting_for_break_continue


func get_break_completed_level() -> int:
	return _break_completed_level


## true om avklarad nivå ska ge paus-UI (endast 5, 10, 15).
func should_break_on_complete(completed_level: int) -> bool:
	return completed_level in break_levels


func get_current_speed() -> float:
	return get_speed_for_level(current_level)


func set_hardcore(value: bool) -> void:
	_hardcore = value


func is_hardcore() -> bool:
	return _hardcore


func get_speed_for_level(level: int) -> float:
	var lvl: int = maxi(level, 1)
	var cap: float = _resolve_max_speed()
	if lvl < max_speed_level:
		var steps: int = lvl - 1
		return base_speed + float(steps) * speed_step_per_level
	# Post level 15: slight creep toward a hard ceiling
	var over: int = lvl - max_speed_level
	var creep: float = post_max_speed_creep * (1.35 if _hardcore else 1.0)
	var extra_cap: float = post_max_speed_cap_extra * (1.25 if _hardcore else 1.0)
	var post: float = minf(float(over) * creep, extra_cap)
	return cap + post


func get_level_progress() -> float:
	var dur := _duration_for_current_settings()
	if dur <= 0.0:
		return 1.0
	return clampf(_level_elapsed / dur, 0.0, 1.0)


func get_level_elapsed() -> float:
	return _level_elapsed


func get_level_duration() -> float:
	return _duration_for_current_settings()


## Efter Fortsätt: gå till nästa nivå (hastighet appliceras av Game via ramp).
## Returnerar { "from_speed", "to_speed", "new_level", "completed_level" }.
func advance_after_break() -> Dictionary:
	if not _waiting_for_break_continue:
		Log.w("LevelManager.advance_after_break: ingen aktiv break")
		return {}

	var completed: int = _break_completed_level
	var from_speed: float = get_speed_for_level(completed)
	var new_level: int = completed + 1
	current_level = new_level
	_level_elapsed = 0.0
	_waiting_for_break_continue = false
	_progression_paused = false
	_break_completed_level = 0

	var to_speed: float = get_speed_for_level(new_level)
	# level_changed utan att tvinga omedelbar full speed — Game ramp:ar
	level_changed.emit(new_level, to_speed)
	Log.p("[LevelManager] break klar → Level ", new_level, " ramp ", from_speed, "→", to_speed)

	return {
		"completed_level": completed,
		"new_level": new_level,
		"from_speed": from_speed,
		"to_speed": to_speed,
	}


func debug_force_advance() -> void:
	if _run_active and not _waiting_for_break_continue:
		_complete_and_advance()


# ===========================================================================
# Intern
# ===========================================================================

func _duration_for_current_settings() -> float:
	if debug_short_levels:
		return maxf(debug_level_duration, 1.0)
	return _duration_for_level(current_level)


func _duration_for_level(level: int) -> float:
	# L1–L4: four equal slices so L5 is reached at time_to_level_5_seconds.
	# L5+: five equal slices per band so L5→L10 (and L10→L15, …) match
	# time_level_5_to_10_seconds.
	if level < 5:
		return maxf(time_to_level_5_seconds / 4.0, 1.0)
	return maxf(time_level_5_to_10_seconds / 5.0, 1.0)


func _resolve_max_speed() -> float:
	if max_speed > 0.0:
		return max_speed
	var steps_to_max: int = maxi(max_speed_level - 1, 0)
	return base_speed + float(steps_to_max) * speed_step_per_level


func _complete_and_advance() -> void:
	var completed: int = current_level
	_level_elapsed = 0.0

	level_completed.emit(completed)
	_analytics_log("level_complete_internal", {
		"completed_level": completed,
		"is_break": should_break_on_complete(completed),
	})

	# Break 5/10/15: stanna på completed tills Fortsätt (Game sätter pause i signal — men vi gör det här också om break)
	if should_break_on_complete(completed):
		_progression_paused = true
		_waiting_for_break_continue = true
		_break_completed_level = completed
		level_break_started.emit(completed)
		Log.p("[LevelManager] BREAK efter level ", completed, " — väntar på Fortsätt")
		return

	if _progression_paused:
		Log.p("[LevelManager] level ", completed, " klar — progression pausad externt")
		return

	current_level = completed + 1
	var speed := get_speed_for_level(current_level)
	speed_changed.emit(speed)
	level_changed.emit(current_level, speed)
	if not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[LevelManager] → Level ", current_level, " | speed=", speed)


func _analytics_log(event_name: String, data: Dictionary = {}) -> void:
	var a := get_node_or_null("/root/AnalyticsManager")
	if a and a.has_method("log_event"):
		a.log_event(event_name, data)
