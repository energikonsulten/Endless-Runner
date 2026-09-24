extends Node
## Autoload: lokal analytics-loggning för balans / Grok Build.
##
## Skriver JSON-rader (NDJSON) under user://analytics/
##   session_<id>.jsonl  — events för en app-session
##   index.json          — snabb översikt
##
## Framtida remote: implementera AnalyticsProvider och set_provider().

signal event_logged(event_name: String, payload: Dictionary)

const LOG_DIR := "user://analytics"
const SCHEMA_VERSION := 1

## Event-namn (stabila API-strängar för analys)
const EVT_SESSION_START := "session_start"
const EVT_SESSION_END := "session_end"
const EVT_RUN_START := "run_start"
const EVT_RUN_END := "run_end"
const EVT_DEATH := "death"
const EVT_POWERUP := "powerup_used"
const EVT_LEVEL_REACHED := "level_reached"
const EVT_LEVEL_COMPLETE := "level_complete"
const EVT_COIN := "coin_collected"
const EVT_HIGHSCORE := "highscore_update"
const EVT_MENU := "menu_action"
const EVT_DROP_OFF := "drop_off"
const EVT_PLAY_AGAIN := "play_again"
const EVT_QUIT_TO_MENU := "quit_to_menu"

var session_id: String = ""
var session_started_unix: float = 0.0
var runs_this_session: int = 0
var _events: Array = []
var _log_path: String = ""
var _current_run_id: int = 0
var _run_active: bool = false
var _last_screen: String = "unknown"
var _provider: RefCounted = null ## valfri AnalyticsProvider


func _ready() -> void:
	_ensure_dir()
	_start_session()
	# Catch app close / scene tree quit
	if not get_tree().root.tree_exiting.is_connected(_on_tree_exiting):
		get_tree().root.tree_exiting.connect(_on_tree_exiting)
	print("[Analytics] session ", session_id, " → ", _log_path)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		end_session("app_close")


func _on_tree_exiting() -> void:
	end_session("tree_exiting")


# ===========================================================================
# Provider hook (Firebase / GameAnalytics senare)
# ===========================================================================

## Sätt en provider med metod log_event(name: String, payload: Dictionary).
func set_provider(provider: RefCounted) -> void:
	_provider = provider


# ===========================================================================
# Session
# ===========================================================================

func _start_session() -> void:
	session_id = _make_session_id()
	session_started_unix = Time.get_unix_time_from_system()
	runs_this_session = 0
	_events.clear()
	_log_path = "%s/session_%s.jsonl" % [LOG_DIR, session_id]
	_last_screen = "boot"
	log_event(EVT_SESSION_START, {
		"schema": SCHEMA_VERSION,
		"platform": OS.get_name(),
		"engine": Engine.get_version_info(),
	})
	_update_index()


func end_session(reason: String = "unknown") -> void:
	if session_id.is_empty():
		return
	var duration: float = Time.get_unix_time_from_system() - session_started_unix
	# Drop-off: var spelaren var när sessionen slutade
	log_event(EVT_DROP_OFF, {
		"reason": reason,
		"last_screen": _last_screen,
		"runs_this_session": runs_this_session,
		"run_active": _run_active,
	})
	log_event(EVT_SESSION_END, {
		"reason": reason,
		"duration_sec": snappedf(duration, 0.01),
		"runs_this_session": runs_this_session,
		"event_count": _events.size(),
	})
	_flush_all()
	_update_index()
	print("[Analytics] session end (", reason, ") ", "%.1f" % duration, "s runs=", runs_this_session)
	session_id = ""


func set_screen(screen_name: String) -> void:
	_last_screen = screen_name
	log_event(EVT_MENU, {"screen": screen_name, "action": "enter"})


# ===========================================================================
# Run / gameplay API
# ===========================================================================

func log_run_start(meta: Dictionary = {}) -> void:
	runs_this_session += 1
	_current_run_id += 1
	_run_active = true
	_last_screen = "game"
	var payload := {
		"run_id": _current_run_id,
		"runs_this_session": runs_this_session,
	}
	payload.merge(meta, true)
	log_event(EVT_RUN_START, payload)


func log_run_end(meta: Dictionary = {}) -> void:
	_run_active = false
	var payload := {"run_id": _current_run_id}
	payload.merge(meta, true)
	log_event(EVT_RUN_END, payload)


## Var spelaren dog — nivå, distans, score, orsak, flags.
func log_death(payload: Dictionary) -> void:
	var p := {
		"run_id": _current_run_id,
		"cause": str(payload.get("cause", "obstacle")),
	}
	p.merge(payload, true)
	log_event(EVT_DEATH, p)
	_run_active = false


func log_powerup(type: int, type_name: String = "", extra: Dictionary = {}) -> void:
	var p := {
		"run_id": _current_run_id,
		"type": type,
		"type_name": type_name if type_name != "" else _powerup_name(type),
	}
	p.merge(extra, true)
	log_event(EVT_POWERUP, p)


func log_level_reached(level: int, speed: float = 0.0) -> void:
	log_event(EVT_LEVEL_REACHED, {
		"run_id": _current_run_id,
		"level": level,
		"speed": speed,
	})


func log_level_complete(level: int) -> void:
	log_event(EVT_LEVEL_COMPLETE, {
		"run_id": _current_run_id,
		"level": level,
	})


func log_coins(amount: int, run_total: int = -1, bank_total: int = -1) -> void:
	log_event(EVT_COIN, {
		"run_id": _current_run_id,
		"amount": amount,
		"run_total": run_total,
		"bank_total": bank_total,
	})


func log_highscore(board: String, score: int, is_new: bool = true) -> void:
	log_event(EVT_HIGHSCORE, {
		"board": board,
		"score": score,
		"is_new": is_new,
		"run_id": _current_run_id,
	})


func log_play_again() -> void:
	log_event(EVT_PLAY_AGAIN, {"run_id": _current_run_id, "runs_this_session": runs_this_session})


func log_quit_to_menu(from: String = "game") -> void:
	if _run_active:
		log_event(EVT_DROP_OFF, {
			"reason": "quit_to_menu_mid_run",
			"from": from,
			"run_id": _current_run_id,
		})
	log_event(EVT_QUIT_TO_MENU, {"from": from})
	_last_screen = "main_menu"
	_run_active = false


# ===========================================================================
# Core log
# ===========================================================================

func log_event(event_name: String, payload: Dictionary = {}) -> void:
	if session_id.is_empty():
		_start_session()

	var entry := {
		"v": SCHEMA_VERSION,
		"t": Time.get_unix_time_from_system(),
		"iso": Time.get_datetime_string_from_system(true, true),
		"session": session_id,
		"event": event_name,
		"data": payload,
	}
	_events.append(entry)
	_append_line(entry)
	event_logged.emit(event_name, payload)

	# Framtida remote sink
	if _provider != null and _provider.has_method("log_event"):
		_provider.call("log_event", event_name, payload)


func get_session_duration_sec() -> float:
	if session_started_unix <= 0.0:
		return 0.0
	return Time.get_unix_time_from_system() - session_started_unix


func get_log_path() -> String:
	return _log_path


## Läs alla events i nuvarande session (för debug / export).
func get_session_events() -> Array:
	return _events.duplicate(true)


# ===========================================================================
# Disk I/O
# ===========================================================================

func _ensure_dir() -> void:
	var abs_path := ProjectSettings.globalize_path(LOG_DIR)
	if not DirAccess.dir_exists_absolute(abs_path):
		DirAccess.make_dir_recursive_absolute(abs_path)


func _append_line(entry: Dictionary) -> void:
	var f := FileAccess.open(_log_path, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(_log_path, FileAccess.WRITE)
	if f == null:
		push_warning("[Analytics] kunde inte öppna logg: %s" % _log_path)
		return
	f.seek_end()
	f.store_line(JSON.stringify(entry))
	f.close()


func _flush_all() -> void:
	# Redan append-on-write; behålls för framtida batch-providers
	pass


func _update_index() -> void:
	var index_path := "%s/index.json" % LOG_DIR
	var index := {
		"schema": SCHEMA_VERSION,
		"updated": Time.get_datetime_string_from_system(true, true),
		"last_session": session_id,
		"last_path": _log_path,
		"note": "NDJSON session logs for Grok Build / balance analysis",
	}
	# Lista filer
	var files: Array = []
	var dir := DirAccess.open(LOG_DIR)
	if dir:
		dir.list_dir_begin()
		var fn := dir.get_next()
		while fn != "":
			if not dir.current_is_dir() and fn.ends_with(".jsonl"):
				files.append(fn)
			fn = dir.get_next()
		dir.list_dir_end()
	index["sessions"] = files
	var f := FileAccess.open(index_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(index, "\t"))
		f.close()


func _make_session_id() -> String:
	var t := Time.get_datetime_dict_from_system()
	return "%04d%02d%02d_%02d%02d%02d_%d" % [
		t.year, t.month, t.day, t.hour, t.minute, t.second, randi() % 10000
	]


func _powerup_name(type: int) -> String:
	match type:
		0: return "magnet"
		1: return "shield"
		2: return "double_coins"
		3: return "extra_life"
		4: return "timestop"
		5: return "speedboost"
		_: return "unknown_%d" % type
