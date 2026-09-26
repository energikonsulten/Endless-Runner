extends Node
## Periodic (and manual) gameplay screenshots for visual QA / AI review.
##
## Enable:
##   - Debug/editor builds: on by default
##   - Release: off unless --screenshots user arg or force_enable = true
##   - Toggle: F9  ·  One-shot: F10
##
## Output:
##   <project>/screenshots/session_YYYYMMDD_HHMMSS/shot_0001_t12s_Game3D.png
##
## Headless / dummy renderer: captures may be blank — use a real window run.

signal capture_saved(path: String)
signal session_started(dir: String)

## Seconds between auto captures while running
@export var interval_seconds: float = 5.0
## Hard cap per session (disk safety)
@export var max_shots_per_session: int = 120
## Also capture on death / level-up hooks if Game calls notify_*
@export var capture_on_events: bool = true
## Force on even in release exports
@export var force_enable: bool = false
## Only capture when a run scene is active (Game3D / Game)
@export var only_during_run: bool = true

var enabled: bool = false
var _timer: float = 0.0
var _shot_i: int = 0
var _session_dir: String = ""
var _run_active: bool = false
var _last_meta: String = ""
## CLI QA: auto-quit after this many seconds of run_active (0 = never)
var qa_seconds: float = 90.0
var _qa_mode: bool = false
var _qa_run_elapsed: float = 0.0
var _qa_quit_done: bool = false
## `--perf` is a measurement run. Never grab the viewport in that mode.
var _perf_measure: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = force_enable or OS.is_debug_build() or OS.has_feature("editor")
	for arg in OS.get_cmdline_user_args():
		var a := str(arg).strip_edges().to_lower()
		if a == "--qa" or a == "--god":
			_qa_mode = true
		elif a == "--screenshots" or a == "--shots":
			enabled = true
		elif a == "--no-screenshots":
			enabled = false
		elif a.begins_with("--qa-seconds="):
			var raw := a.substr("--qa-seconds=".length())
			if raw.is_valid_float():
				qa_seconds = float(raw)
		elif a.begins_with("--shot-interval="):
			var iv := a.substr("--shot-interval=".length())
			if iv.is_valid_float():
				interval_seconds = maxf(float(iv), 0.25)
		elif a == "--perf":
			_perf_measure = true
	if _qa_mode and not _perf_measure:
		enabled = true
	if _perf_measure:
		enabled = false
	if enabled:
		_begin_session()
		print("[ScreenshotCapture] ON interval=", interval_seconds, "s → ", _session_dir)
		if _qa_mode:
			if qa_seconds > 0.0:
				print("[ScreenshotCapture] QA auto-quit after ", qa_seconds, "s of run")
			else:
				print("[ScreenshotCapture] QA auto-quit OFF (--qa-seconds=0)")
	else:
		if _perf_measure:
			print("[ScreenshotCapture] OFF (--perf, no captures)")
		else:
			print("[ScreenshotCapture] OFF (pass --screenshots or use debug build)")


func _process(delta: float) -> void:
	if not enabled:
		return
	if only_during_run and not _run_active:
		return
	_timer += delta
	# Parser allows --shot-interval down to 0.25. Do not raise that back to 0.5.
	if _timer >= maxf(interval_seconds, 0.25):
		_timer = 0.0
		capture("auto")
	if _qa_mode and qa_seconds > 0.0 and _run_active and not _qa_quit_done:
		_qa_run_elapsed += delta
		if _qa_run_elapsed >= qa_seconds:
			_qa_quit_done = true
			print("[ScreenshotCapture] QA auto-quit shots=", _shot_i, " dir=", _session_dir)
			get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var k := event as InputEventKey
	match k.physical_keycode:
		KEY_F9:
			enabled = not enabled
			if enabled and _session_dir.is_empty():
				_begin_session()
			print("[ScreenshotCapture] enabled=", enabled)
			get_viewport().set_input_as_handled()
		KEY_F10:
			if _session_dir.is_empty():
				_begin_session()
			capture("manual")
			get_viewport().set_input_as_handled()


# ===========================================================================
# Public API (Game3D can call these)
# ===========================================================================

func set_run_active(active: bool) -> void:
	_run_active = active
	if active and enabled and _session_dir.is_empty():
		_begin_session()
	if active and enabled:
		# Immediate reference frame when a run starts
		call_deferred("capture", "run_start")


func set_shot_meta(text: String) -> void:
	_last_meta = text.replace(" ", "_").replace("/", "-")


func notify_event(event_name: String) -> void:
	if not enabled or not capture_on_events:
		return
	if only_during_run and not _run_active:
		return
	capture(event_name)


func is_enabled() -> bool:
	return enabled


func get_session_dir() -> String:
	return _session_dir


func capture(tag: String = "shot") -> String:
	if not enabled:
		return ""
	if _shot_i >= max_shots_per_session:
		return ""
	if _session_dir.is_empty():
		_begin_session()
	# Idle + post-draw so HUD (TRAIN/STREET/UNDER) is in the grabbed frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null:
		return ""
	var tex: ViewportTexture = vp.get_texture()
	if tex == null:
		return ""
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		push_warning("[ScreenshotCapture] empty image (headless/dummy renderer?)")
		return ""
	# Godot 4.x on this target: do NOT flip_y — it inverted HUD + world in QA shots
	_shot_i += 1
	var t_sec: int = int(Time.get_ticks_msec() / 1000.0)
	var scene_name := "scene"
	var cs := get_tree().current_scene
	if cs:
		scene_name = str(cs.name)
	var safe_tag := tag.replace(" ", "_")
	var meta := ("_" + _last_meta) if not _last_meta.is_empty() else ""
	var fname := "shot_%04d_t%ds_%s_%s%s.png" % [_shot_i, t_sec, safe_tag, scene_name, meta]
	var path := _session_dir.path_join(fname)
	var err := img.save_png(path)
	if err != OK:
		push_warning("[ScreenshotCapture] save failed %s err=%s" % [path, str(err)])
		return ""
	print("[ScreenshotCapture] saved ", path)
	capture_saved.emit(path)
	return path


# ===========================================================================
# Internals
# ===========================================================================

func _begin_session() -> void:
	var root := _project_root()
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "").replace(" ", "_")
	_session_dir = root.path_join("screenshots").path_join("session_" + stamp)
	DirAccess.make_dir_recursive_absolute(_session_dir)
	_shot_i = 0
	_timer = 0.0
	session_started.emit(_session_dir)
	# Write a tiny index for later review
	var idx := FileAccess.open(_session_dir.path_join("README.txt"), FileAccess.WRITE)
	if idx:
		idx.store_string(
			"Endless Runner screenshot session\n" +
			"Started: %s\n" % stamp +
			"Interval: %.1fs\n" % interval_seconds +
			"F9 toggle · F10 manual shot\n"
		)
		idx.close()


func _project_root() -> String:
	# Absolute project path so images land in the repo (readable by tools)
	var res := ProjectSettings.globalize_path("res://")
	if res.ends_with("/") or res.ends_with("\\"):
		res = res.substr(0, res.length() - 1)
	return res
