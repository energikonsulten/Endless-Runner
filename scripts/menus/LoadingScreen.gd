extends Control
## Boot loading screen — preloads Game3D, character, audio, then opens MainMenu.
## Goal: when the menu appears, Play starts instantly with no hitch.

const MENU_SCENE := "res://scenes/menus/MainMenu.tscn"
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
	# Kick menu music early if AudioManager ready
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_menu_music"):
		am.play_menu_music()
	call_deferred("_request_next")
	print("[LoadingScreen] preloading ", _total, " assets")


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
	if _current_path.is_empty():
		return
	var st := ResourceLoader.load_threaded_get_status(_current_path)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_get(_current_path)
		_loaded += 1
	elif st == ResourceLoader.THREAD_LOAD_FAILED:
		push_warning("[LoadingScreen] failed: ", _current_path)
		_loaded += 1
	else:
		# Invalid / not requested — count and move on
		_loaded += 1
	_refresh_progress()
	_current_path = ""
	_request_next()


func _request_next() -> void:
	while _i < PRELOAD_PATHS.size():
		var path: String = PRELOAD_PATHS[_i]
		_i += 1
		if not ResourceLoader.exists(path):
			_loaded += 1
			_refresh_progress()
			continue
		var err := ResourceLoader.load_threaded_request(path, "", true)
		if err != OK:
			# Already cached or busy — try sync load once
			if ResourceLoader.exists(path):
				load(path)
			_loaded += 1
			_refresh_progress()
			continue
		_current_path = path
		if _status:
			_status.text = "Caching  %s" % path.get_file()
		return
	# Queue empty
	_done = true
	if _status:
		_status.text = "Ready"
	_refresh_progress()
	print("[LoadingScreen] complete loaded=", _loaded, "/", _total)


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
		print("[LoadingScreen] selftest-hit → Game3D (not --qa)")
		get_tree().change_scene_to_file("res://scenes/main/Game3D.tscn")
		return
	if OS.is_debug_build() and _cli_flag("--selftest-hud"):
		print("[LoadingScreen] selftest-hud → Game3D (not --qa)")
		get_tree().change_scene_to_file("res://scenes/main/Game3D.tscn")
		return
	if _cli_wants_qa():
		var hardcore := _cli_wants_hardcore()
		var gm := get_node_or_null("/root/GameMode")
		if gm and gm.has_method("set_mode"):
			gm.set_mode("hardcore" if hardcore else "casual")
		print("[LoadingScreen] QA → Game3D ", "hardcore" if hardcore else "casual", " (skip MainMenu)")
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
