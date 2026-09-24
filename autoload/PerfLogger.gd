extends Node
## QA-only frame logger. Runs only for a debug build launched with both
## `--qa` and `--perf`. Release exports never open the log (not a debug build).

const SPIKE_MS := 33.0

var _active: bool = false
var _file: FileAccess
var _csv_path: String = ""
var _qa_seconds: float = 0.0
var _wall_s: float = 0.0
var _run_s: float = 0.0
var _sample_acc: float = 0.0
var _quit_done: bool = false
var _run_latched: bool = false
var _pending_scenes: PackedStringArray = PackedStringArray()
var _pending_other: int = 0
var _frame_ms: PackedFloat32Array = PackedFloat32Array()
var _spike_times_ms: PackedFloat32Array = PackedFloat32Array()
var _node_samples: PackedInt32Array = PackedInt32Array()
var _orphan_samples: PackedInt32Array = PackedInt32Array()
var _sec_frame_ms: PackedFloat32Array = PackedFloat32Array()
var _sec_spike_spawns: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_physics_process(false)
	if not OS.is_debug_build():
		set_process(false)
		return
	var qa := false
	var perf := false
	for arg in OS.get_cmdline_user_args():
		var a := str(arg).strip_edges().to_lower()
		if a == "--qa" or a == "--god":
			qa = true
		elif a == "--perf":
			perf = true
		elif a.begins_with("--qa-seconds="):
			var raw := a.substr("--qa-seconds=".length())
			if raw.is_valid_float():
				_qa_seconds = float(raw)
	if not qa or not perf:
		set_process(false)
		return
	_active = true
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	_csv_path = "user://perf_%s.csv" % stamp
	_file = FileAccess.open(_csv_path, FileAccess.WRITE)
	if _file == null:
		push_warning("[PerfLogger] could not open %s" % _csv_path)
		_active = false
		set_process(false)
		return
	_file.store_line("# perf logger debug-only --qa --perf")
	_file.store_line("# csv=%s" % ProjectSettings.globalize_path(_csv_path))
	_file.store_line("# physics_ticks=%s interpolation=%s vsync=%s max_fps=%s" % [
		ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60),
		ProjectSettings.get_setting("physics/common/physics_interpolation", false),
		ProjectSettings.get_setting("display/window/vsync/vsync_mode", 1),
		ProjectSettings.get_setting("application/run/max_fps", 0),
	])
	_file.store_line("t_s,kind,fps,frame_ms,process_ms,physics_ms,objects,nodes,orphans,draw_calls,static_mem_mb,floor,spawned")
	_file.flush()
	get_tree().node_added.connect(_on_node_added)
	print("[PerfLogger] ON → ", ProjectSettings.globalize_path(_csv_path), " qa_seconds=", _qa_seconds)


func _on_node_added(n: Node) -> void:
	if not _active:
		return
	var scene_path := n.scene_file_path
	if scene_path != "":
		if _pending_scenes.size() < 16:
			_pending_scenes.append(scene_path.get_file())
		else:
			_pending_other += 1
	else:
		_pending_other += 1


func _process(delta: float) -> void:
	if not _active or _file == null or _quit_done:
		return
	var frame_ms := delta * 1000.0
	var spawned := _take_spawned()
	var running := _run_is_active()
	if running and not _run_latched:
		_run_latched = true
		print("[PerfLogger] run active — counting ", _qa_seconds, "s")
	_wall_s += delta
	if running:
		_run_s += delta
		_frame_ms.append(frame_ms)
	_sec_frame_ms.append(frame_ms)
	if frame_ms > SPIKE_MS:
		if running:
			_spike_times_ms.append(frame_ms)
		_write_row("spike", frame_ms, _floor_state(running), spawned)
		if spawned != "":
			_sec_spike_spawns.append(spawned)
	_sample_acc += delta
	while _sample_acc >= 1.0:
		_sample_acc -= 1.0
		var sample_ms := frame_ms
		if _sec_frame_ms.size() > 0:
			var acc := 0.0
			for ms in _sec_frame_ms:
				acc += ms
			sample_ms = acc / float(_sec_frame_ms.size())
		var spawn_note := ""
		if _sec_spike_spawns.size() > 0:
			spawn_note = ";".join(_sec_spike_spawns)
		_write_row("sample", sample_ms, _floor_state(running), spawn_note)
		if running:
			_node_samples.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
			_orphan_samples.append(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
		_sec_frame_ms.clear()
		_sec_spike_spawns.clear()
		_file.flush()
	if _qa_seconds > 0.0 and running and _run_s >= _qa_seconds:
		_finish("qa-seconds")
	elif _qa_seconds > 0.0 and _wall_s >= _qa_seconds + 180.0:
		_finish("safety-cap")


func _run_is_active() -> bool:
	var shots := get_node_or_null("/root/ScreenshotCapture")
	if shots != null and bool(shots.get("_run_active")):
		return true
	return false


func _floor_state(running: bool) -> String:
	if not running:
		return "BOOT"
	var fl := "STREET"
	var ug := "ug=0"
	var tree := get_tree()
	if tree == null:
		return "BOOT"
	var player := tree.get_first_node_in_group("player")
	if player != null and "floor_level" in player:
		match int(player.floor_level):
			-1:
				fl = "UNDER"
			0:
				fl = "STREET"
			1:
				fl = "TRAIN"
			2:
				fl = "SKY"
			_:
				fl = "floor_%d" % int(player.floor_level)
	var game := tree.current_scene
	if game != null and "_underground_active" in game:
		ug = "ug=1" if bool(game.get("_underground_active")) else "ug=0"
	return "%s %s" % [fl, ug]


func _take_spawned() -> String:
	var scenes := ";".join(_pending_scenes)
	var other := _pending_other
	_pending_scenes.clear()
	_pending_other = 0
	if scenes == "" and other == 0:
		return ""
	if other <= 0:
		return scenes
	if scenes == "":
		return "+%d nodes" % other
	return "%s;+%d nodes" % [scenes, other]


func _write_row(kind: String, frame_ms: float, floor_state: String, spawned: String) -> void:
	if _file == null:
		return
	var fps := Performance.get_monitor(Performance.TIME_FPS)
	var process_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var safe_spawn := spawned.replace("\"", "'").replace(",", "|")
	var safe_floor := floor_state.replace(",", "|")
	_file.store_line("%.3f,%s,%.2f,%.2f,%.2f,%.2f,%d,%d,%d,%d,%.2f,%s,%s" % [
		_wall_s, kind, fps, frame_ms, process_ms, physics_ms,
		objects, nodes, orphans, draws, mem_mb, safe_floor, safe_spawn,
	])


func _finish(reason: String) -> void:
	if _quit_done:
		return
	_quit_done = true
	var n := _frame_ms.size()
	var avg_fps := 0.0
	var low1 := 0.0
	var sum_s := 0.0
	for ms in _frame_ms:
		sum_s += ms / 1000.0
	if sum_s > 0.0:
		avg_fps = float(n) / sum_s
	if n > 0:
		var sorted := _frame_ms.duplicate()
		sorted.sort()
		var worst_n := maxi(int(ceil(float(n) * 0.01)), 1)
		var worst_s := 0.0
		for i in range(n - worst_n, n):
			worst_s += sorted[i] / 1000.0
		if worst_s > 0.0:
			low1 = float(worst_n) / worst_s
	var nodes_first := -1
	var nodes_last := -1
	var orphans_last := -1
	if _node_samples.size() > 0:
		nodes_first = _node_samples[0]
		nodes_last = _node_samples[_node_samples.size() - 1]
	if _orphan_samples.size() > 0:
		orphans_last = _orphan_samples[_orphan_samples.size() - 1]
	var line := "[PerfLogger] DONE reason=%s run_s=%.1f frames=%d avg_fps=%.2f low1_fps=%.2f spikes=%d nodes_first=%d nodes_last=%d orphans_last=%d csv=%s" % [
		reason, _run_s, n, avg_fps, low1, _spike_times_ms.size(),
		nodes_first, nodes_last, orphans_last, ProjectSettings.globalize_path(_csv_path),
	]
	if _file != null:
		_file.store_line("# " + line)
		_file.flush()
		_file.close()
		_file = null
	print(line)
	var tree := get_tree()
	if tree != null:
		tree.quit()


func _exit_tree() -> void:
	if _active and not _quit_done:
		_finish("exit-tree")
