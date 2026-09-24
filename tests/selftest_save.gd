extends SceneTree
## Headless save flush check. Not --qa.
## Waits until SaveManager._ready has loaded the file. --script _initialize
## runs before autoload _ready, and saving then would wipe the real bank.
## Usage: godot --headless --path . --script res://tests/selftest_save.gd -- --selftest-save-write
##        godot --headless --path . --script res://tests/selftest_save.gd -- --selftest-save-read <expected>

var _mode := ""
var _expect := -1


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var low := str(arg).strip_edges().to_lower()
		if low == "--selftest-save-write":
			_mode = "write"
		elif low == "--selftest-save-read":
			_mode = "read"
		elif low.is_valid_int():
			_expect = int(low)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	var sm := root.get_node_or_null("SaveManager")
	if sm == null or not sm.has_method("is_loaded") or not bool(sm.call("is_loaded")):
		return
	process_frame.disconnect(_on_frame)
	if _mode == "write":
		_write(sm)
	elif _mode == "read":
		_read(sm, _expect)
	else:
		print("SELFTEST_SAVE_FAIL mode")
		quit(1)


func _write(sm: Node) -> void:
	var before: int = int(sm.get("total_coins"))
	var want: int = before + 17
	if sm.has_method("add_coins"):
		sm.add_coins(17)
	else:
		print("SELFTEST_SAVE_FAIL no add_coins")
		quit(1)
		return
	if int(sm.get("total_coins")) != want:
		print("SELFTEST_SAVE_FAIL memory ", sm.get("total_coins"))
		quit(1)
		return
	# Dirty only — disk must not already hold the new total.
	var disk_before_flush := _disk_coins()
	if disk_before_flush == want:
		print("SELFTEST_SAVE_FAIL wrote on add_coins")
		quit(1)
		return
	sm.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var disk := _disk_coins()
	if disk != want:
		print("SELFTEST_SAVE_FAIL flush disk=", disk, " want=", want, " before_flush=", disk_before_flush)
		quit(1)
		return
	print("SELFTEST_SAVE_WRITE_OK ", want)
	quit(0)


func _read(sm: Node, expect: int) -> void:
	if sm.has_method("load_game"):
		sm.load_game()
	var got: int = int(sm.get("total_coins"))
	if got != expect:
		print("SELFTEST_SAVE_FAIL reload got=", got, " want=", expect)
		quit(1)
		return
	print("SELFTEST_SAVE_READ_OK ", got)
	quit(0)


func _disk_coins() -> int:
	var sm := root.get_node_or_null("SaveManager")
	var rel := "user://test_save.cfg"
	if sm != null and sm.get("save_path") != null:
		rel = str(sm.get("save_path"))
	if rel.ends_with("endless_runner_save.cfg"):
		print("SELFTEST_SAVE_FAIL real save path")
		return -999
	var path := ProjectSettings.globalize_path(rel)
	if not FileAccess.file_exists(path):
		return -1
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return -1
	return int(cfg.get_value("progress", "total_coins", -1))
