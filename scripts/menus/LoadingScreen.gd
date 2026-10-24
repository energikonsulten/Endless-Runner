extends Control
## Boot loading screen — preloads Game3D, character, audio, then opens MainMenu.
## Goal: when the menu appears, Play starts instantly with no hitch.

const MENU_SCENE := "res://scenes/menus/MainMenu.tscn"
const LOAD_BUDGET_MS := 20000  # preload budget; after that the rest is skipped
const PAINT_FRAMES := 2
const AssetWarmupScript := preload("res://scripts/systems/AssetWarmup.gd")

const PRELOAD_PATHS: PackedStringArray = [
	"res://scenes/main/Game3D.tscn",
	"res://scenes/player/Player3D.tscn",
	"res://scenes/obstacles/ObstacleLow3D.tscn",
	"res://scenes/obstacles/ObstacleHigh3D.tscn",
	"res://scenes/obstacles/ObstacleFull3D.tscn",
	"res://scenes/powerups/Coin3D.tscn",
	"res://scenes/powerups/Magnet3D.tscn",
	"res://scenes/powerups/Shield3D.tscn",
	"res://scenes/powerups/DoubleCoins3D.tscn",
	"res://scenes/powerups/ExtraLife3D.tscn",
	"res://scenes/powerups/SpeedBoost3D.tscn",
	"res://scenes/obstacles/FloorRamp3D.tscn",
	"res://scenes/obstacles/FloorHole3D.tscn",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Running_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Jump_Over_Obstacle_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Jump_and_Roll_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Knock_Down_1_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_RunFast_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Turn_Left_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Turn_Right_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Idle_12_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Walking_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Stumble_Walk_withSkin.glb",
	"res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Skill_01_withSkin.glb",
	"res://assets/audio/jump.wav",
	"res://assets/audio/roll.wav",
	"res://assets/audio/lane.wav",
	"res://assets/audio/coin.wav",
	"res://assets/audio/music_menu.wav",
	"res://assets/audio/music/lvl_01.ogg",
	# lvl5/10/ug load on demand — keep boot snappy
	"res://assets/ui/Main_menu_BG.jpg",
	"res://scenes/menus/MainMenu.tscn",
]

@onready var _bar: ProgressBar = $Center/VBox/ProgressBar
@onready var _status: Label = $Center/VBox/StatusLabel
@onready var _title: Label = $Center/VBox/TitleLabel
@onready var _pct: Label = $Center/VBox/PctLabel

var _i: int = 0
var _loaded: int = 0
var _total: int = 0
var _current_path: String = ""
var _done: bool = false
var _min_show_t: float = 0.55
var _elapsed: float = 0.0
var _warm_root: Node3D = null
var _warm_frames: int = 0
var _warmed: bool = false
var _paint_wait: int = 0
var _t0_ms: int = 0
var _err: Label = null


func _ready() -> void:
	_total = PRELOAD_PATHS.size()
	if _bar:
		_bar.min_value = 0.0
		_bar.max_value = 100.0
		_bar.value = 0.0
	if _title:
		_title.text = "CYAN DISTRICT"
	if _status:
		_status.text = "Loading cyber grid…"
	_update_pct(0.0)
	_t0_ms = Time.get_ticks_msec()
	# Kick menu music early if AudioManager ready
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_menu_music"):
		am.play_menu_music()
	if AssetWarmup.skip_preload():
		Log.p("[LoadingScreen] SKIP_PRELOAD on - straight to the menu")
		call_deferred("_go_menu")
		return
	call_deferred("_request_next")
	Log.p("[LoadingScreen] preloading ", _total, " assets")


func _process(delta: float) -> void:
	_elapsed += delta
	if _done:
		if not _warmed:
			if _status:
				_status.text = "Warming shaders…"
			_warm_root = AssetWarmupScript.spawn(self)
			_warmed = true
			return
		_warm_frames += 1
		# Extra frames so GPU compiles hyperloop torus + lime-pad shaders.
		if _warm_frames < 8:
			return
		_free_warmup()
		if _elapsed >= _min_show_t:
			_go_menu()
		return
	if _paint_wait > 0:
		_paint_wait -= 1
		return
	if _current_path.is_empty():
		return  # _request_next() runs deferred from _ready, then chains from _load_current()
	_load_current()


## Preload runs on the MAIN thread, one resource per step (Fas 53). The old threaded
## request (use_sub_threads=true) could sit in IN_PROGRESS forever on the phone and leave
## the bar at 0% "Caching Game3D.tscn". Sync loads cannot deadlock against the worker
## pool, a 20 s budget stops the preload, and every failure is shown on screen.
func _request_next() -> void:
	if _i < PRELOAD_PATHS.size() and Time.get_ticks_msec() - _t0_ms > LOAD_BUDGET_MS:
		_show_error("Preload over %d s - skipping the rest" % int(LOAD_BUDGET_MS / 1000))
		_i = PRELOAD_PATHS.size()
		_loaded = _total
	while _i < PRELOAD_PATHS.size():
		var path: String = PRELOAD_PATHS[_i]
		_i += 1
		if not ResourceLoader.exists(path):
			Log.w("[LoadingScreen] missing: ", path)
			_loaded += 1
			_refresh_progress()
			continue
		_current_path = path
		_paint_wait = PAINT_FRAMES  # let the "Caching ..." text paint before the blocking load
		if _status:
			_status.text = "Caching  %s" % path.get_file()
		return
	# Queue empty
	_done = true
	if _status:
		_status.text = "Ready"
	_refresh_progress()
	Log.p("[LoadingScreen] complete loaded=", _loaded, "/", _total)


func _load_current() -> void:
	var path := _current_path
	_current_path = ""
	var res: Resource = ResourceLoader.load(path)
	if res == null:
		Log.w("[LoadingScreen] failed: ", path)
		_show_error("failed to load %s" % path.get_file())
	else:
		AssetWarmup.kept[path] = res  # keep it cached for MainMenu / Game3D
	_loaded += 1
	_refresh_progress()
	_request_next()


func _show_error(msg: String) -> void:
	Log.w("[LoadingScreen] ", msg)
	_min_show_t = maxf(_min_show_t, 2.5)  # keep the screen up long enough to read it
	if _err == null:
		var box := get_node_or_null("Center/VBox")
		if box == null:
			return
		_err = Label.new()
		_err.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))
		_err.add_theme_font_size_override("font_size", 14)
		_err.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(_err)
	_err.text = msg if _err.text.is_empty() else _err.text + "\n" + msg

func _refresh_progress() -> void:
	var t: float = 0.0
	if _total > 0:
		t = float(_loaded) / float(_total)
	if _bar:
		_bar.value = t * 100.0
	_update_pct(t)


func _update_pct(t: float) -> void:
	if _pct:
		_pct.text = "%d%%" % int(round(clampf(t, 0.0, 1.0) * 100.0))


func _free_warmup() -> void:
	if _warm_root and is_instance_valid(_warm_root):
		_warm_root.free()
	_warm_root = null


func _go_menu() -> void:
	set_process(false)
	_free_warmup()
	if OS.is_debug_build() and _cli_flag("--selftest-hit"):
		Log.p("[LoadingScreen] selftest-hit → Game3D (not --qa)")
		get_tree().change_scene_to_file("res://scenes/main/Game3D.tscn")
		return
	if OS.is_debug_build() and _cli_flag("--selftest-hud"):
		Log.p("[LoadingScreen] selftest-hud → Game3D (not --qa)")
		get_tree().change_scene_to_file("res://scenes/main/Game3D.tscn")
		return
	if _cli_wants_qa() or (OS.is_debug_build() and _cli_flag("--selftest-retention")):
		var hardcore := _cli_wants_hardcore()
		var gm := get_node_or_null("/root/GameMode")
		if gm and gm.has_method("set_mode"):
			gm.set_mode("hardcore" if hardcore else "casual")
		Log.p("[LoadingScreen] QA → Game3D ", "hardcore" if hardcore else "casual", " (skip MainMenu)")
		get_tree().change_scene_to_file("res://scenes/main/Game3D.tscn")
		return
	get_tree().change_scene_to_file(MENU_SCENE)


func _cli_flag(flag: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if str(arg).strip_edges().to_lower() == flag:
			return true
	return false


func _cli_wants_qa() -> bool:
	return _cli_flag("--qa") or _cli_flag("--god")


func _cli_wants_hardcore() -> bool:
	for arg in OS.get_cmdline_user_args():
		var a := str(arg).strip_edges().to_lower()
		if a == "--hardcore":
			return true
	return false
