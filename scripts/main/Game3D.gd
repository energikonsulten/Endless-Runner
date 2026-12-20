extends Node3D
## Full 3D endless runner: levels, HUD, meta, ads, analytics, clean restart.

const MENU_SCENE := "res://scenes/menus/MainMenu.tscn"
const _SafeArea := preload("res://scripts/ui/SafeAreaHelper.gd")
const _HudKit := preload("res://scripts/ui/HudKit.gd")

# --- Balance (3D meters/sec; LevelManager drives discrete steps) ---
@export var base_world_speed: float = 12.0
@export var score_per_meter: float = 2.0
@export var score_per_coin: int = 10
## Run battery bank (0–100). Drain while the run is live; pickups recharge a fixed amount.
@export var battery_max: float = 100.0
@export var battery_start: float = 100.0
@export var battery_drain_casual: float = 2.70
@export var battery_drain_hardcore: float = 3.60
## Additive: +5% of Casual/Hardcore *base* per level after L1 (not compound).
## drain = base * (1 + 0.05 * (level-1)) * saver_mul. L1 = base. UNDER floor: effective 0.
@export var battery_drain_per_level: float = 0.05
## One cell = +1% of the bank (cap 100). Charge Boost shop adds this per level.
@export var battery_recharge: float = 1.0
@export var battery_charge_boost_per_level: float = 0.25
## Slice restored if shield / extra life eats an empty-bank kill().
@export var battery_survive_fill: float = 45.0
@export var ramp_duration_seconds: float = 10.0

@export var obstacle_spawn_interval: float = 2.0
## ~3× previous draw distance so the track fills far ahead
@export var obstacle_spawn_z: float = -84.0
@export var first_obstacle_delay: float = 1.0
## Min clear time on a lane after one obstacle's rear before the next front
@export var same_lane_gap_seconds: float = 0.5
## Jump-boost (ramp) must sit ≥ this long after the previous obstacle ends
@export var boost_clear_after_seconds: float = 1.0
## Jump-boost must sit ≥ this long before the next obstacle begins
@export var boost_clear_before_seconds: float = 0.3
@export var weight_low: float = 1.0
@export var weight_high: float = 0.55
@export var weight_full: float = 0.35

@export var coin_spawn_interval: float = 2.4
@export var coin_spawn_z: float = -72.0
## Street: ~1 cell / 2–3 s (10–18 live pickups in first 30 s Casual L1).
@export var coin_spawn_chance: float = 0.42
## Gold shop-coins: sparser than batteries so first upgrade is 1–2 solid runs.
@export var gold_coin_spawn_interval: float = 2.25
@export var gold_coin_spawn_z: float = -76.0
@export var gold_coin_spawn_chance: float = 0.55

@export var powerup_spawn_interval: float = 5.5
@export var powerup_spawn_z: float = -90.0
@export var powerup_spawn_chance: float = 0.55
@export var weight_magnet: float = 1.0
@export var weight_shield: float = 1.0
@export var weight_double: float = 0.9
@export var weight_life: float = 0.3
## Speedboost is its own slot (not magnet). ~1/min after spawn/pickup.
@export var speedboost_first_delay: float = 8.0
@export var speedboost_spawn_interval: float = 60.0
@export var speedboost_spawn_interval_hardcore: float = 72.0

## Dual-floor spawn chance for upper track (0–1)
@export var upper_floor_spawn_chance: float = 0.42
## Ramp / hole cadence (Subway Surfers style)
@export var ramp_spawn_interval: float = 6.5
@export var hole_spawn_interval: float = 7.5
@export var first_ramp_delay: float = 4.0
@export var sky_ramp_spawn_interval: float = 14.0
@export var first_sky_ramp_delay: float = 14.0
## Longer sequences (3–5 obstacles)
@export var sequence_spawn_interval: float = 9.5
@export var sequence_chance: float = 0.42
## Underground risk/reward (~every 4th level)
@export var underground_level_interval: int = 4
## Max UG playtime per visit before forced exit (short + dense)
@export var underground_stretch_seconds: float = 15.0
## Banner this many seconds before auto-surface (no exit ramp)
@export var underground_exit_warn_seconds: float = 3.0

# --- Nodes ---
@onready var _player: CharacterBody3D = $Player3D
@onready var _road: Node3D = $ScrollingRoad3D
@onready var _level_manager: Node = $LevelManager
@onready var _obstacles_root: Node3D = $Obstacles
@onready var _coins_root: Node3D = $Coins
@onready var _powerups_root: Node3D = $PowerUps
@onready var _portals_root: Node3D = get_node_or_null("Portals") as Node3D
@onready var _powerups: Node = $PowerUpController3D
@onready var _death_screen: Control = $UI/DeathScreen
@onready var _level_complete: Control = $UI/LevelCompleteScreen
@onready var _upgrade_shop: Control = $UI/UpgradeShop
@onready var _skin_select: Control = $UI/SkinSelect
@onready var _level_banner: CanvasLayer = $LevelBanner
@onready var _hint: Label = $UI/HintLabel
@onready var _status: Label = $UI/StatusLabel
@onready var _score_label: Label = $UI/ScoreLabel
@onready var _sync_label: Label = $UI/SyncLabel
@onready var _battery_label: Label = get_node_or_null("UI/BatteryLabel") as Label
@onready var _battery_bar: ProgressBar = get_node_or_null("UI/BatteryBar") as ProgressBar
@onready var _coins_label: Label = $UI/CoinsLabel
@onready var _bank_label: Label = $UI/BankLabel
@onready var _level_label: Label = $UI/LevelLabel
@onready var _powerup_label: Label = $UI/PowerUpLabel
## Fas 58: compact top HUD + power-up slots + pooled pickup feedback (scripts/ui/HudKit.gd)
var _hud_kit: Control = null
var _qa_hud_demo: bool = false
var _qa_hud_audit: bool = false

var world_speed: float = 12.0
var _spawn_obs_cd: float = 0.0
var _spawn_coin_cd: float = 0.0
var _spawn_gold_cd: float = 0.0
var _spawn_pu_cd: float = 0.0
var _spawn_boost_cd: float = 0.0
var _is_game_over: bool = false
## True from kill until death UI — freezes spawns while death anim plays
var _is_dying: bool = false
var _in_level_break: bool = false
var _distance: float = 0.0
var _score: int = 0
var _run_coins: int = 0
var _run_battery_score: int = 0
var _coin_pickup_bonus: int = 0
var _battery_drain_upgrade_mul: float = 1.0
var _battery_charge_bonus: float = 0.0
var _battery: float = 100.0
## 0.3.0-b: one-time daily battery fill buffer (consumed first by normal drain; never raises battery_max).
var _battery_bonus_buffer: float = 0.0
var _batteries_spawned: int = 0
var _ug_batteries_spawned: int = 0
var _ug_coins_spawned: int = 0
## Cumulative coin count at the start of the current underground visit.
var _ug_visit_coin_base: int = 0
var _ug_coin_cd: float = 0.0
var _ug_pattern_i: int = 0
var _ug_visit_full_logged: bool = false
## One visit offers this many gold discs (value stays 2). Not a street/bridge knob.
const UG_VISIT_COIN_TARGET := 50
const UG_COIN_VALUE := 2
var _run_elapsed: float = 0.0
var _battery_spawn_logged_30: bool = false
var _battery_empty_triggered: bool = false
var _battery_low_armed: bool = true
var _run_used_any_extra_life: bool = false
var _run_used_meta_extra_life: bool = false
var _ad_continue_used: bool = false
var _pending_death_is_record: bool = false
## Video continues this run (ad length scales up)
var _video_continues_this_run: int = 0
var _post_revive_pressure_t: float = 0.0

var _is_ramping: bool = false
var _ramp_time: float = 0.0
var _ramp_from: float = 0.0
var _ramp_to: float = 0.0

# Juice
var _coin_combo: int = 0
var _combo_timer: float = 0.0
var _sync_tween: Tween
var _displayed_score: float = 0.0
var _death_slowmo: float = 0.0
## Extra-life stumble: slow world scroll so recovery reads as "lost speed"
var _recovery_t: float = 0.0
var _recovery_dur: float = 1.35
@export var recovery_speed_mul: float = 0.28
var _near_miss_cd: float = 0.0
var _near_miss_count: int = 0
var _max_speed_reached: float = 0.0
var _upper_time_total: float = 0.0
var _score_pulse: float = 0.0

## Run mode / difficulty extras
var _is_hardcore: bool = false
var _density_scale: float = 1.0
var _current_theme: String = "city"
var _base_obs_interval: float = 2.0
var _base_weight_life: float = 0.3
var _base_ramp_interval: float = 6.5
var _base_hole_interval: float = 7.5
var _spawn_ramp_cd: float = 0.0
var _spawn_hole_cd: float = 0.0
var _spawn_sequence_cd: float = 0.0
var _spawn_sky_ramp_cd: float = 0.0
var _ramps_spawned: int = 0
var _sky_ramps_spawned: int = 0
var _player_on_upper_time: float = 0.0
var _underground_active: bool = false
var _underground_timer: float = 0.0
var _underground_spawned_level: int = -1
var _underground_exit_spawned: bool = false
var _underground_exit_warned: bool = false
var _spawn_jump_chain_cd: float = 0.0
var _jump_chain_hits: int = 0
var _last_level_for_ug: int = 0
var _base_sequence_interval: float = 9.5
var _base_sequence_chance: float = 0.42

## Hold world frozen until first frames render after menu → game
var _boot_hold: bool = true
var _boot_hold_t: float = 0.0
@export var boot_hold_seconds: float = 1.15
## CLI/debug only (--qa / --god). Never cleared by run reset.
var _qa_god: bool = false
## AFK lane ping-pong while _qa_god (0 → 1 → 2 → 1 → 0). Unused in normal Play.
var _qa_wander_cd: float = 0.35
var _qa_wander_dir: int = -1
const QA_WANDER_INTERVAL: float = 2.8
## --qa only: scripted TRAIN then SKY then UG so 40s shots see all three.
var _qa_run_t: float = 0.0
var _qa_saw_train: bool = false
var _qa_saw_sky: bool = false
var _qa_saw_alt: bool = false
var _qa_train_backup_done: bool = false
var _qa_sky_backup_done: bool = false
var _qa_alt_backup_done: bool = false
var _qa_floor_lock_t: float = 0.0
## --qa only: hop on UNDER so chase-cam jump shots exist (normal Play untouched).
var _qa_ug_jump_cd: float = 0.55
var _qa_ug_jump_shot_t: float = -1.0
var _qa_shop_shown: bool = false
var _qa_shop_closed: bool = false
## --qa-scan: keep the Player3D obstacle scan on during god mode.
var _qa_scan: bool = false
## Debug-only, not --qa. Spawns one LOW on the player and expects a kill.
var _selftest_hit: bool = false
var _selftest_t: float = -1.0
var _selftest_hud: bool = false
## 0.2.16 retention: real death cause for death/run_end ("" = not proven yet -> "unknown").
var _pending_death_cause: String = ""
## --selftest-retention (debug, no --qa): scripted pass over the retention event paths.
var _selftest_ret: bool = false
var _sr_phase: int = 0
var _sr_t: float = 0.0
var _sr_total: float = 0.0
var _selftest_hud_t: float = -1.0
var _scroll_nodes: Array[Node] = []
## World pause (boot, death, level break). Queued spawns must not scroll.
var _world_paused: bool = false
## Heavy instantiations waiting for a later frame. Z/speed track a live node.
var _pending_spawns: Array[Dictionary] = []
var _heavy_built_frame: int = -1
var _heavy_built_count: int = 0
## Battery GLBs warmed at boot and reused. A fresh pair after a ramp was a 33–40 ms hitch.
var _battery_pool: Array[Node] = []
var _batteries_prewarmed: bool = false
const BATTERY_POOL_WARM := 12
## Ramp + FULL nodes warmed at boot and reused. Instantiating both in one frame was 60–78 ms.
var _full_pool: Array[Node] = []
var _ramp_pool: Array[Node] = []
## Analytics append moved off the level-up frame (~7 ms of disk).
var _deferred_analytics_level: int = -1
var _deferred_analytics_speed: float = 0.0
var _banner_warm_i: int = 0
const _BANNER_WARM: PackedStringArray = [
	"LVL2", "LVL3", "LVL4", "LVL5", "LVL6", "LVL10", "LVL15",
	"JUMP CHAIN", "SKY PATH", "NEAR MISS", "BOOST", "2× BOOST",
]
var _heavies_prewarmed: bool = false
const FULL_POOL_WARM := 3
const RAMP_POOL_WARM := 3
## FULL, ramp, battery GLB, speedboost GLB, gold discs, neon pads. Max 2 nodes per frame.
## Ramp and FULL each consume the whole cap so they never share a frame.
const HEAVY_SPAWN_CAP := 2
## Lime neon step: chain peak + landings. Was 2 (1 peak + 1 landing).
const NEON_STEP_BATTERY_COUNT := 6
var _hud_score_txt: String = ""
var _hud_coins_txt: String = ""
var _hud_level_txt: String = ""
var _hud_status_txt: String = ""
var _hud_battery_txt: String = ""
var _hud_score_scale: float = -1.0
var _run_loading_ui: CanvasLayer = null

var _scene_low: PackedScene = preload("res://scenes/obstacles/ObstacleLow3D.tscn")
var _scene_high: PackedScene = preload("res://scenes/obstacles/ObstacleHigh3D.tscn")
var _scene_full: PackedScene = preload("res://scenes/obstacles/ObstacleFull3D.tscn")
var _scene_coin: PackedScene = preload("res://scenes/powerups/Coin3D.tscn")
var _scene_magnet: PackedScene = preload("res://scenes/powerups/Magnet3D.tscn")
var _scene_shield: PackedScene = preload("res://scenes/powerups/Shield3D.tscn")
var _scene_double: PackedScene = preload("res://scenes/powerups/DoubleCoins3D.tscn")
var _scene_life: PackedScene = preload("res://scenes/powerups/ExtraLife3D.tscn")
var _scene_ramp: PackedScene = preload("res://scenes/obstacles/FloorRamp3D.tscn")
var _scene_hole: PackedScene = preload("res://scenes/obstacles/FloorHole3D.tscn")
var _scene_speedboost: PackedScene = preload("res://scenes/powerups/SpeedBoost3D.tscn")
const SkyPlatform3DScript = preload("res://scripts/systems/SkyPlatform3D.gd")


func _ready() -> void:
	_qa_god = _cli_wants_qa()
	_qa_scan = _cli_flag("--qa-scan")
	_selftest_hit = OS.is_debug_build() and _cli_flag("--selftest-hit")
	_selftest_hud = OS.is_debug_build() and _cli_flag("--selftest-hud")
	_selftest_ret = OS.is_debug_build() and _cli_flag("--selftest-retention")
	if _qa_god:
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("[Game3D] QA GOD mode (CLI --qa/--god)")
	if _qa_scan:
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("[Game3D] QA scan ON (lane-block walk not skipped)")
	if OS.is_debug_build() and _cli_flag("--qa-layout-audit"):
		var au: Node = preload("res://scripts/qa/LayoutAudit.gd").new()
		au.name = "LayoutAudit"
		add_child(au)
		au.setup(self, _obstacles_root, _coins_root, _powerups_root, _portals_root)
	_base_obs_interval = obstacle_spawn_interval
	_base_weight_life = weight_life
	_base_ramp_interval = ramp_spawn_interval
	_base_hole_interval = hole_spawn_interval
	_base_sequence_interval = sequence_spawn_interval
	_base_sequence_chance = sequence_chance
	if _portals_root == null:
		_portals_root = Node3D.new()
		_portals_root.name = "Portals"
		add_child(_portals_root)
	_bind_scroll_roots()
	_wire_level_manager()
	_wire_death_screen()
	_wire_level_complete()
	_wire_shops()
	_style_premium_hud()
	_ensure_battery_hud()
	_qa_hud_demo = OS.is_debug_build() and _cli_flag("--qa-hud-demo")
	_qa_hud_audit = OS.is_debug_build() and _cli_flag("--qa-hud-audit")
	_apply_safe_area_hud()
	# Store screenshots (debug only): hide the debug status line, nothing else.
	if _status:
		_status.visible = OS.is_debug_build() and not _cli_flag("--force-release-ui")
	if OS.is_debug_build() and _cli_flag("--store-shots") and _status:
		_status.visible = false
	# Build world frozen under a loading overlay so first frames can render
	_show_run_loading("LOADING RUN…")
	_start_run(true)
	_analytics_screen("game3d")
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] boot hold — waiting ", boot_hold_seconds, "s before run")


func _process(delta: float) -> void:
	if _deferred_analytics_level > 0:
		var lv := _deferred_analytics_level
		var spd := _deferred_analytics_speed
		_deferred_analytics_level = -1
		_analytics_level(lv, spd)
	if _selftest_hit:
		_tick_selftest_hit(delta)
	if _selftest_hud:
		_tick_selftest_hud(delta)
	if _selftest_ret:
		_tick_selftest_retention(delta)
	# Boot hold: let scene render fully, then release character into the run.
	# Intro heavy nodes drain here while the world is paused (same Z as an immediate spawn).
	if _boot_hold:
		_boot_hold_t += delta
		_drain_heavy_spawns()
		_prewarm_level_banner()
		_update_hud()
		if _boot_hold_t >= boot_hold_seconds:
			_finish_boot_hold()
		return

	# Death slow-mo recovery
	if _death_slowmo > 0.0:
		_death_slowmo -= delta
		if _death_slowmo <= 0.0:
			Engine.time_scale = 1.0

	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_coin_combo = 0

	# Smooth score count-up
	_displayed_score = lerpf(_displayed_score, float(_score), 1.0 - exp(-10.0 * delta))

	# Freeze gameplay (spawns, score, world) during death anim and game over UI
	if _is_game_over or _is_dying:
		_update_hud()
		return

	_qa_update_wander(delta)
	_qa_update_floor_script(delta)
	_qa_update_ug_jump(delta)
	_qa_magnet_test_tick(delta)
	_qa_hud_demo_tick(delta)
	_qa_hud_audit_tick(delta)

	if _is_ramping:
		_update_ramp(delta)

	if not _in_level_break:
		if _recovery_t > 0.0:
			_recovery_t = maxf(_recovery_t - delta, 0.0)
		if _post_revive_pressure_t > 0.0:
			_post_revive_pressure_t = maxf(_post_revive_pressure_t - delta, 0.0)
		var scroll: float = _scroll_speed_now()
		_apply_scroll_speed(scroll)
		# Finish queued FULL / ramp / battery nodes before this frame decides new ones.
		_drain_heavy_spawns()
		if _player and "speed" in _player:
			_player.speed = scroll
		_distance += scroll * delta
		_score = _score_now()

		_spawn_obs_cd -= delta
		if _spawn_obs_cd <= 0.0:
			_spawn_obstacle()
			var min_gap: float = 0.55 if _is_hardcore else 0.7
			var dens: float = maxf(_density_scale, 0.5)
			if _underground_active:
				# UG only: pack more gates into the 15 s visit (Hardcore tighter)
				dens *= (1.75 if _is_hardcore else 1.4)
				min_gap = 0.42 if _is_hardcore else 0.55
			# Post-revive: keep normal spacing (no denser spam after video life)
			var cd: float = obstacle_spawn_interval * (12.0 / maxf(world_speed, 6.0)) / dens
			if _in_retention_intro() and not _underground_active:
				cd *= (1.25 if _is_hardcore else 1.55)
				min_gap = 1.05 if _is_hardcore else 1.5
			_spawn_obs_cd = maxf(cd, min_gap)

		_spawn_coin_cd -= delta
		if _spawn_coin_cd <= 0.0:
			var coin_chance: float = coin_spawn_chance
			var coin_iv: float = coin_spawn_interval
			if _underground_active:
				coin_chance = 0.68 if _is_hardcore else 0.58
				coin_iv = coin_spawn_interval * (0.62 if _is_hardcore else 0.72)
			if randf() <= coin_chance:
				_spawn_coin()
			_spawn_coin_cd = coin_iv

		_spawn_gold_cd -= delta
		if _spawn_gold_cd <= 0.0:
			var gold_chance: float = gold_coin_spawn_chance
			var gold_iv: float = gold_coin_spawn_interval
			if _underground_active:
				gold_chance = 0.72 if _is_hardcore else 0.62
				gold_iv = gold_coin_spawn_interval * (0.62 if _is_hardcore else 0.72)
			if randf() <= gold_chance:
				_spawn_gold_coin()
			_spawn_gold_cd = gold_iv

		_spawn_pu_cd -= delta
		if _spawn_pu_cd <= 0.0:
			if randf() <= powerup_spawn_chance:
				_spawn_powerup()
			_spawn_pu_cd = powerup_spawn_interval

		_spawn_boost_cd -= delta
		if _spawn_boost_cd <= 0.0:
			if _try_spawn_speedboost():
				_spawn_boost_cd = _speedboost_interval()
			else:
				_spawn_boost_cd = 0.5

		# Ramp pads boost you onto trains (SS style)
		_spawn_ramp_cd -= delta
		if _spawn_ramp_cd <= 0.0 and not _underground_active:
			_spawn_ramp()
			_spawn_ramp_cd = ramp_spawn_interval * (12.0 / maxf(world_speed, 8.0))

		# Sky glass road ramps (third layer)
		_spawn_sky_ramp_cd -= delta
		if _spawn_sky_ramp_cd <= 0.0 and not _underground_active:
			_spawn_sky_ramp()
			_spawn_sky_ramp_cd = sky_ramp_spawn_interval * (12.0 / maxf(world_speed, 8.0))

		# 4-step synced jump chain (street)
		_spawn_jump_chain_cd -= delta
		if _spawn_jump_chain_cd <= 0.0 and not _underground_active:
			if _ramps_spawned >= 1 and randf() < 0.55:
				_spawn_jump_chain()
			_spawn_jump_chain_cd = 16.0 * (12.0 / maxf(world_speed, 8.0))

		# Longer optional / required sequences
		_spawn_sequence_cd -= delta
		if _spawn_sequence_cd <= 0.0 and not _underground_active:
			if randf() <= sequence_chance:
				_spawn_obstacle_sequence()
			_spawn_sequence_cd = sequence_spawn_interval * (12.0 / maxf(world_speed, 8.0))

		_tick_ug_preload(delta)
		# Underground: timed stretch then auto-surface (no exit ramp)
		if _underground_active:
			_tick_ug_visit_coins(delta)
			_underground_timer -= delta
			if not _underground_exit_warned and _underground_timer <= underground_exit_warn_seconds:
				_underground_exit_warned = true
				_banner_msg("SURFACING")
				if _player:
					FloorPortal3D.spawn_portal_burst(_player, _player.global_position, false)
				_shots_meta_now()
				_shots_event("SURFACING")
			if _underground_timer <= 0.0 and _player_floor() == -1:
				if _player and _player.has_method("exit_underground"):
					if bool(_player.exit_underground()):
						if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
							Log.p("[Game3D] underground TIME UP — auto surface")
						_shots_meta_now()
						_shots_event("ug_exit")

		if _player and "floor_level" in _player and int(_player.floor_level) == 1:
			_player_on_upper_time += delta
			_upper_time_total += delta
		else:
			_player_on_upper_time = 0.0

		_max_speed_reached = maxf(_max_speed_reached, world_speed)
		if _score_pulse > 0.0:
			_score_pulse = maxf(_score_pulse - delta * 3.0, 0.0)

		_update_near_miss(delta)
		_update_underground_env(delta)
		_update_music_intensity()
		_update_battery_bank(delta)
		_run_elapsed += delta
		if not _battery_spawn_logged_30 and _run_elapsed >= 30.0:
			_battery_spawn_logged_30 = true
			var live: int = _live_battery_pickup_count()
			Log.p("[Game3D] spawn ~30s: ", live, " batteries live (", _batteries_spawned,
				" spawned; street interval=", coin_spawn_interval, " chance=", coin_spawn_chance,
				"; skilled break-even ≈ 1 cell / 2-3 s Casual L1)")

	_update_hud()


# ===========================================================================
# Run lifecycle
# ===========================================================================

var _ads_run_id: int = 0
var _ads_paused_by_ad: bool = false
var _ads_prev_paused: bool = false
var _ads_prev_master_mute: bool = false
var _ads_iv_busy: bool = false
var _run_rewarded_bonus_coins: int = 0


func _start_run(from_boot: bool = false) -> void:
	Engine.time_scale = 1.0
	_death_slowmo = 0.0
	_is_game_over = false
	_is_dying = false
	_recovery_t = 0.0
	_in_level_break = false
	_cancel_ramp()
	_score = 0
	_displayed_score = 0.0
	_run_coins = 0
	_run_rewarded_bonus_coins = 0
	_run_battery_score = 0
	_battery = battery_start
	_battery_bonus_buffer = 0.0
	var dm_start := get_node_or_null("/root/DailyMissionsManager")
	if dm_start and dm_start.has_method("on_run_started"):
		dm_start.on_run_started()
	if dm_start and dm_start.has_method("consume_pending_battery_pct"):
		var bonus_pct: int = int(dm_start.consume_pending_battery_pct())
		if bonus_pct > 0:
			_battery_bonus_buffer = float(bonus_pct)
			Log.p("[Game3D] daily battery start fill applied: +", bonus_pct, "% (one-time buffer, max stays ", int(battery_max), ")")
	_battery_empty_triggered = false
	_battery_low_armed = true
	_batteries_spawned = 0
	_ug_batteries_spawned = 0
	_ug_coins_spawned = 0
	_ug_visit_coin_base = 0
	_ug_coin_cd = 0.0
	_ug_pattern_i = 0
	_run_elapsed = 0.0
	_battery_spawn_logged_30 = false
	_distance = 0.0
	_coin_combo = 0
	_combo_timer = 0.0
	_hide_sync_hud()
	if _hud_kit != null:
		_hud_kit.reset()
	_run_used_any_extra_life = false
	_run_used_meta_extra_life = false
	_pending_death_cause = ""
	_ad_continue_used = false
	_video_continues_this_run = 0
	_ads_run_id = _ads_call_int("on_run_started")
	_post_revive_pressure_t = 0.0
	_spawn_obs_cd = first_obstacle_delay
	_spawn_coin_cd = 0.8
	_spawn_gold_cd = 1.15
	_spawn_pu_cd = 3.5
	_spawn_boost_cd = speedboost_first_delay
	_ramps_spawned = 0
	_hyperloops_spawned = 0
	_next_hyperloop_dist = 28.0
	_qa_wander_cd = 0.35
	_qa_wander_dir = -1
	_qa_run_t = 0.0
	_qa_saw_train = false
	_qa_saw_sky = false
	_qa_saw_alt = false
	_qa_train_backup_done = false
	_qa_sky_backup_done = false
	_qa_alt_backup_done = false
	_qa_floor_lock_t = 0.0
	_qa_ug_jump_cd = 0.55
	_qa_ug_jump_shot_t = -1.0
	_qa_shop_shown = false
	_qa_shop_closed = false
	_player_on_upper_time = 0.0
	_upper_time_total = 0.0
	_near_miss_count = 0
	_max_speed_reached = base_world_speed
	_score_pulse = 0.0
	_density_scale = 1.0
	_underground_active = false
	_underground_timer = 0.0
	_underground_spawned_level = -1
	_underground_exit_spawned = false
	_underground_exit_warned = false
	_last_level_for_ug = 0
	obstacle_spawn_interval = _base_obs_interval
	weight_life = _base_weight_life
	ramp_spawn_interval = _base_ramp_interval
	hole_spawn_interval = _base_hole_interval
	sequence_spawn_interval = _base_sequence_interval
	sequence_chance = _base_sequence_chance

	_clear_world_pickups()
	_apply_mode_from_autoload()
	# Mode may adjust first_ramp_delay / intervals
	_spawn_ramp_cd = first_ramp_delay
	_spawn_hole_cd = first_ramp_delay + 3.0
	_spawn_sequence_cd = first_ramp_delay + 5.0
	_spawn_sky_ramp_cd = first_sky_ramp_delay
	_spawn_jump_chain_cd = first_ramp_delay + 8.0
	_jump_chain_hits = 0
	_sky_ramps_spawned = 0
	if _road and _road.has_method("set_street_layer_visible"):
		_road.set_street_layer_visible(true)
	_apply_upgrades_from_save()
	_apply_settings_from_save()

	if _player:
		if not _player.died.is_connected(_on_player_died):
			_player.died.connect(_on_player_died)
		if _player.has_signal("dying") and not _player.dying.is_connected(_on_player_dying):
			_player.dying.connect(_on_player_dying)
	# Retention: obstacles emit hit_player only after a kill() that went through.
	if _obstacles_root and not _obstacles_root.child_entered_tree.is_connected(_on_obstacle_child_added):
		_obstacles_root.child_entered_tree.connect(_on_obstacle_child_added)
	if _player:
		if _player.has_signal("extra_life_used") and not _player.extra_life_used.is_connected(_on_extra_life_used):
			_player.extra_life_used.connect(_on_extra_life_used)
		if _player.has_signal("ramp_used") and not _player.ramp_used.is_connected(_on_ramp_used):
			_player.ramp_used.connect(_on_ramp_used)
		if _player.has_signal("hole_fallen") and not _player.hole_fallen.is_connected(_on_hole_fallen):
			_player.hole_fallen.connect(_on_hole_fallen)
		if _player.has_signal("underground_entered") and not _player.underground_entered.is_connected(_on_underground_entered):
			_player.underground_entered.connect(_on_underground_entered)
		if _player.has_signal("underground_exited") and not _player.underground_exited.is_connected(_on_underground_exited):
			_player.underground_exited.connect(_on_underground_exited)
		if _player.has_signal("floor_changed") and not _player.floor_changed.is_connected(_on_player_floor_changed):
			_player.floor_changed.connect(_on_player_floor_changed)
		_reset_player()
		if _qa_god:
			_player.set("qa_god", true)
		if _qa_scan:
			_player.set("qa_scan", true)
		if _player.has_method("apply_skin"):
			_player.apply_skin(_equipped_skin_id())
		if _player.has_method("set_control_scheme"):
			_player.set_control_scheme(_control_type())

	if _powerups:
		if _powerups.has_method("setup_refs"):
			_powerups.setup_refs(_player, _coins_root)
		if _powerups.has_method("clear_all"):
			_powerups.clear_all()
		if _powerups.has_signal("powerup_started") and not _powerups.powerup_started.is_connected(_on_powerup_started):
			_powerups.powerup_started.connect(_on_powerup_started)
		if _powerups.has_signal("powerup_ended") and not _powerups.powerup_ended.is_connected(_on_powerup_ended):
			_powerups.powerup_ended.connect(_on_powerup_ended)

	if _level_manager and _level_manager.has_method("start_run"):
		_level_manager.start_run()
		if _level_manager.has_method("get_current_speed"):
			world_speed = float(_level_manager.get_current_speed())
	else:
		world_speed = base_world_speed

	_apply_world_speed()
	var start_lv: int = 1
	if _level_manager and "current_level" in _level_manager:
		start_lv = maxi(int(_level_manager.current_level), 1)
	_push_magnet_level(start_lv)
	_apply_environment_for_level(start_lv)

	if _death_screen and _death_screen.has_method("hide_screen"):
		_death_screen.hide_screen()
	if _level_complete and _level_complete.has_method("hide_screen"):
		_level_complete.hide_screen()
	if _upgrade_shop and _upgrade_shop.has_method("hide_shop"):
		_upgrade_shop.hide_shop()
	if _skin_select and _skin_select.has_method("hide_select"):
		_skin_select.hide_select()

	# Pre-seed track while still frozen on boot
	_spawn_intro_pack()
	_update_hud()
	Log.p("[Game3D] battery drain formula: base*(1+", battery_drain_per_level,
		"*(level-1))*upgrade_mul additive L1=base recharge=+", battery_recharge,
		"+", _battery_charge_bonus, " saver_mul=", "%.2f" % _battery_drain_upgrade_mul)
	Log.p("[Game3D] battery bank ", int(_battery), "/", int(battery_max),
		" drain=", "%.3f" % _battery_drain_rate(), "/s L1=",
		"%.2f" % (battery_drain_hardcore if _is_hardcore else battery_drain_casual),
		" recharge=+", battery_recharge + _battery_charge_bonus)
	var boost_lv: int = 0
	if battery_charge_boost_per_level > 0.0:
		boost_lv = int(round(_battery_charge_bonus / battery_charge_boost_per_level))
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] recharge=+%.1f (upgrade %d)" % [battery_recharge, boost_lv])
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] Casual L1 drain=%.3f/s (street)" % battery_drain_casual)
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] Hardcore base=%.2f" % battery_drain_hardcore)
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] HC base=%.2f" % battery_drain_hardcore)
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] charge_boost step=+%.2f" % battery_charge_boost_per_level)
	Log.p("[Game3D] battery spawn street interval=", coin_spawn_interval,
		" chance=", coin_spawn_chance, " (UG batteries off; street unchanged)")
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] speedboost first=", speedboost_first_delay, "s interval=", _speedboost_interval(), "s")
	_log_economy_table()

	if from_boot:
		# Freeze until loading overlay finishes (character idle, no scroll)
		_boot_hold = true
		_boot_hold_t = 0.0
		_pause_world(true)
		if _player and _player.has_method("set_controls_locked"):
			_player.set_controls_locked(true)
	else:
		_boot_hold = false
		_release_run_start()


func _prewarm_level_banner() -> void:
	if _level_banner == null or not _level_banner.has_method("prewarm_draw"):
		return
	if _banner_warm_i < _BANNER_WARM.size():
		_level_banner.prewarm_draw(_BANNER_WARM[_banner_warm_i])
		_banner_warm_i += 1
	elif _banner_warm_i == _BANNER_WARM.size():
		if _level_banner.has_method("prewarm_hide"):
			_level_banner.prewarm_hide()
		_banner_warm_i += 1


func _finish_boot_hold() -> void:
	_boot_hold = false
	if _level_banner and _level_banner.has_method("prewarm_hide"):
		_level_banner.prewarm_hide()
	_hide_run_loading()
	_release_run_start()
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] boot hold done — run start")


func _release_run_start() -> void:
	_pause_world(false)
	if _player and _player.has_method("set_controls_locked"):
		_player.set_controls_locked(false)
	if _player and _player.has_method("reset_for_new_run"):
		# Ensure run anim is live
		pass
	if _hint:
		_hint.visible = false
	_play_go_sequence()
	_analytics_run_start()
	_shots_set_run(true)
	_shots_meta_now()
	# Grid Runner lvl1 starts when the run actually begins
	var am0 := get_node_or_null("/root/AudioManager")
	if am0:
		if am0.has_method("set_underground"):
			am0.set_underground(false)
		if am0.has_method("set_music_intensity"):
			am0.set_music_intensity(0.0)
		if am0.has_method("play_run_music"):
			am0.play_run_music()
		elif am0.has_method("set_game_music"):
			am0.set_game_music(1, false)
		if am0.has_method("fade_music_in"):
			am0.fade_music_in(0.35)


func _show_run_loading(msg: String = "LOADING…") -> void:
	if _run_loading_ui and is_instance_valid(_run_loading_ui):
		_run_loading_ui.visible = true
		var lab0 := _run_loading_ui.get_node_or_null("Center/VBox/Label") as Label
		if lab0:
			lab0.text = msg
		return
	var layer := CanvasLayer.new()
	layer.name = "RunLoading"
	layer.layer = 80
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.1, 0.92)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)
	center.name = "Center"
	var title := Label.new()
	title.name = "Label"
	title.text = msg
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.35, 0.95, 1.0))
	vbox.add_child(title)
	var sub := Label.new()
	sub.text = "Building neon district…"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
	vbox.add_child(sub)
	add_child(layer)
	_run_loading_ui = layer


func _hide_run_loading() -> void:
	if _run_loading_ui and is_instance_valid(_run_loading_ui):
		_run_loading_ui.queue_free()
	_run_loading_ui = null


func _clear_world_pickups() -> void:
	_ug_pre_reset()
	_pending_spawns.clear()
	_full_pool.clear()
	_ramp_pool.clear()
	for root in [_obstacles_root, _coins_root, _powerups_root, _portals_root]:
		if root == null:
			continue
		for child in root.get_children():
			child.queue_free()


## Remove obstacles/portals closer than `seconds` of travel (fair continue after pause).
## Lime jump-chain pads are not hazards. A revive used to drop the queued ones and
## free the ones already in the world, leaving the step's batteries with no pad.
func _clear_imminent_hazards(seconds: float = 0.5) -> void:
	var horizon: float = maxf(world_speed, 6.0) * maxf(seconds, 0.15)
	# Obstacles scroll +Z toward player at z≈0; ahead means z in (-horizon, +small]
	for root in [_obstacles_root, _portals_root]:
		if root == null:
			continue
		for child in root.get_children():
			if not is_instance_valid(child):
				continue
			if not (child is Node3D):
				continue
			if _is_lime_pad_node(child):
				continue
			# Parked pool nodes sit at z=40. They are not in the play field.
			var active: Variant = child.get("_active")
			if active != null and active == false:
				continue
			var z: float = (child as Node3D).global_position.z
			# Within 0.5s ahead, or already slightly past
			if z > -horizon:
				child.queue_free()
	# Queued hazards that have scrolled into the same window must not appear later.
	var keep: Array[Dictionary] = []
	for job in _pending_spawns:
		var jk := str(job.get("kind", ""))
		if jk == "sky" and int(job.get("chain_step", 0)) > 0:
			keep.append(job)
			continue
		if (jk == "full" or jk == "ramp" or jk == "sky") and float(job.get("z", -9999.0)) > -horizon:
			continue
		keep.append(job)
	_pending_spawns = keep


func _is_lime_pad_node(node: Node) -> bool:
	if not node.is_in_group("sky_platforms"):
		return false
	return int(node.get("chain_step")) > 0


func _reset_player() -> void:
	if _player == null:
		return
	# Full player + cyber-model reset (clears death lock / pose)
	if _player.has_method("reset_for_new_run"):
		_player.reset_for_new_run()
		_clear_underground_world_flags()
		return
	if "is_dead" in _player:
		_player.is_dead = false
	if "is_jumping" in _player:
		_player.is_jumping = false
	if "is_rolling" in _player:
		_player.is_rolling = false
	if "is_changing_floor" in _player:
		_player.is_changing_floor = false
	if "controls_locked" in _player:
		_player.controls_locked = false
	if "has_shield" in _player:
		_player.has_shield = false
	if "is_invulnerable" in _player:
		_player.is_invulnerable = false
	# qa_god is CLI-owned — do not clear
	if _player.has_method("clear_extra_lives"):
		_player.clear_extra_lives()
	if _player.has_method("set_shield_active"):
		_player.set_shield_active(false)
	if "velocity" in _player:
		_player.velocity = Vector3.ZERO
	if "lane" in _player:
		_player.lane = 1
	if "floor_level" in _player:
		_player.floor_level = 0
	if "is_changing_floor" in _player:
		_player.is_changing_floor = false
	if "collision_mask" in _player:
		_player.collision_mask = 4
	if "_floor_y" in _player:
		var fy_low: float = float(_player.get("floor_y_lower")) if "floor_y_lower" in _player else 0.0
		_player._floor_y = fy_low
	_clear_underground_world_flags()
	var mid_x := 0.0
	if "lane_positions" in _player and _player.lane_positions.size() > 1:
		mid_x = float(_player.lane_positions[1])
		if "_lane_x" in _player:
			_player._lane_x = mid_x
	_player.global_position = Vector3(mid_x, 0.05, 0.0)
	if "velocity" in _player:
		_player.velocity = Vector3.ZERO
	var visual := _player.get_node_or_null("Visual") as Node3D
	if visual:
		visual.visible = true
		var vs: float = float(_player.get("visual_scale")) if "visual_scale" in _player else 1.55
		visual.scale = Vector3.ONE * vs
		visual.position = Vector3.ZERO
		visual.rotation = Vector3.ZERO


func _pause_world(paused: bool) -> void:
	_world_paused = paused
	for i in _pending_spawns.size():
		var job := _pending_spawns[i]
		job["paused"] = paused
		_pending_spawns[i] = job
	if paused:
		var sm := _save()
		if sm and sm.has_method("flush_if_dirty"):
			sm.flush_if_dirty()
	if _road and _road.has_method("set_paused"):
		_road.set_paused(paused)
	for child in _scroll_nodes:
		if is_instance_valid(child) and child.has_method("set_paused"):
			child.set_paused(paused)
	if _powerups and _powerups.has_method("set_paused"):
		_powerups.set_paused(paused)
	if _player:
		if _player.has_method("set_controls_locked"):
			_player.set_controls_locked(paused)
		elif "controls_locked" in _player:
			_player.controls_locked = paused


# ===========================================================================
# Level system
# ===========================================================================

func _wire_level_manager() -> void:
	if _level_manager == null:
		return
	if _level_manager.has_signal("level_changed"):
		_level_manager.level_changed.connect(_on_level_changed)
	if _level_manager.has_signal("speed_changed"):
		_level_manager.speed_changed.connect(_on_speed_changed)
	if _level_manager.has_signal("level_completed"):
		_level_manager.level_completed.connect(_on_level_completed)
	if _level_manager.has_signal("level_break_started"):
		_level_manager.level_break_started.connect(_on_level_break_started)


func _on_level_changed(new_level: int, speed: float) -> void:
	_push_magnet_level(new_level)
	if _is_game_over or _in_level_break:
		return
	_ach_report_level(new_level)
	var dm_lvl := get_node_or_null("/root/DailyMissionsManager")
	if dm_lvl and dm_lvl.has_method("on_run_level_reached"):
		dm_lvl.on_run_level_reached(new_level)
	# Disk append is ~7 ms. It waits one frame so the level frame stays short.
	_deferred_analytics_level = new_level
	_deferred_analytics_speed = speed
	_update_post15_density(new_level)
	_apply_environment_for_level(new_level)
	_shots_meta_now()
	_shots_event("level_%d" % new_level)
	# Underground entrance ~every 4th level (optional, one random lane)
	if new_level > 1 and new_level % underground_level_interval == 0 and new_level != _underground_spawned_level:
		_spawn_underground_entrance(new_level)
	if new_level > 1:
		_audio_level_up()
		# Quiet: only level banner, no NEW ZONE spam
		_banner_level(new_level)
	if _is_ramping:
		return
	world_speed = speed
	_apply_world_speed()


func _on_speed_changed(speed: float) -> void:
	if _is_game_over or _in_level_break or _is_ramping:
		return
	world_speed = speed
	_apply_world_speed()


func _on_level_completed(completed_level: int) -> void:
	_analytics_event("level_complete", {"level": completed_level})


func _on_level_break_started(completed_level: int) -> void:
	if _is_game_over:
		return
	_enter_level_break(completed_level)


func _enter_level_break(completed_level: int) -> void:
	_in_level_break = true
	_cancel_ramp()
	_score = _score_now()
	_pause_world(true)
	if _level_complete and _level_complete.has_method("show_break"):
		_level_complete.show_break(completed_level, _score, _run_coins, completed_level + 1)
	if _hint:
		_hint.visible = false
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] level break L", completed_level)


func _on_level_continue() -> void:
	if _is_game_over or not _in_level_break:
		return
	if _level_complete and _level_complete.has_method("hide_screen"):
		_level_complete.hide_screen()
	_in_level_break = false

	var ramp_info: Dictionary = {}
	if _level_manager and _level_manager.has_method("advance_after_break"):
		ramp_info = _level_manager.advance_after_break()

	var to_speed: float = float(ramp_info.get("to_speed", world_speed))
	var new_level: int = int(ramp_info.get("new_level", 1))

	_pause_world(false)
	# Same board, same target speed — no slow ramp-up
	_cancel_ramp()
	world_speed = to_speed
	_apply_world_speed()
	# Fair re-entry: clear hazards within ~0.5s of travel
	_clear_imminent_hazards(0.5)
	_banner_level(new_level)
	if _hint:
		_hint.visible = false
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] continue → L", new_level, " speed=", to_speed, " (no ramp)")


func _start_ramp(from_speed: float, to_speed: float) -> void:
	_is_ramping = true
	_ramp_time = 0.0
	_ramp_from = from_speed
	_ramp_to = to_speed
	world_speed = from_speed
	_apply_world_speed()


func _update_ramp(delta: float) -> void:
	_ramp_time += delta
	var t: float = clampf(_ramp_time / maxf(ramp_duration_seconds, 0.1), 0.0, 1.0)
	# Smoothstep
	t = t * t * (3.0 - 2.0 * t)
	world_speed = lerpf(_ramp_from, _ramp_to, t)
	_apply_world_speed()
	if _ramp_time >= ramp_duration_seconds:
		_is_ramping = false
		world_speed = _ramp_to
		_apply_world_speed()
		# No FULL THROTTLE banner — speed is felt, not read


func _cancel_ramp() -> void:
	_is_ramping = false
	_ramp_time = 0.0


# ===========================================================================
# Spawning
# ===========================================================================

func _apply_world_speed() -> void:
	_apply_scroll_speed(_scroll_speed_now())


func _scroll_speed_now() -> float:
	## Target level speed, optionally reduced during stumble recovery.
	var spd: float = world_speed
	if _recovery_t > 0.0 and _recovery_dur > 0.001:
		var remaining: float = _recovery_t / _recovery_dur # 1 at start → 0 at end
		# Hold deep slow for most of the stumble, then ease back to full speed
		if remaining > 0.32:
			spd = world_speed * recovery_speed_mul
		else:
			var t: float = 1.0 - remaining / 0.32
			var eased: float = t * t * (3.0 - 2.0 * t) # smoothstep
			spd = world_speed * lerpf(recovery_speed_mul, 1.0, eased)
	if _powerups and _powerups.has_method("get_run_speed_multiplier"):
		spd *= float(_powerups.get_run_speed_multiplier())
	return spd


func _bind_scroll_roots() -> void:
	for root in [_obstacles_root, _coins_root, _powerups_root, _portals_root]:
		if root == null:
			continue
		if not root.child_entered_tree.is_connected(_on_scroll_child_in):
			root.child_entered_tree.connect(_on_scroll_child_in)
		if not root.child_exiting_tree.is_connected(_on_scroll_child_out):
			root.child_exiting_tree.connect(_on_scroll_child_out)
		for child in root.get_children():
			_on_scroll_child_in(child)


func _on_scroll_child_in(node: Node) -> void:
	if node != null and not _scroll_nodes.has(node):
		_scroll_nodes.append(node)


func _on_scroll_child_out(node: Node) -> void:
	_scroll_nodes.erase(node)


func _apply_scroll_speed(scroll: float) -> void:
	if _player and "speed" in _player:
		_player.speed = scroll
	if _road and _road.has_method("set_scroll_speed"):
		_road.set_scroll_speed(scroll)
	var i := _scroll_nodes.size() - 1
	while i >= 0:
		var child := _scroll_nodes[i]
		if not is_instance_valid(child):
			_scroll_nodes.remove_at(i)
		elif child.has_method("set_scroll_speed"):
			child.set_scroll_speed(scroll)
		i -= 1
	# Queued nodes are not in the tree yet; keep the same speed the live copy would have.
	for pi in _pending_spawns.size():
		var job := _pending_spawns[pi]
		job["speed"] = scroll
		_pending_spawns[pi] = job


func start_stumble_recovery(duration: float = 1.35) -> void:
	_recovery_dur = maxf(duration, 0.5)
	_recovery_t = _recovery_dur
	_apply_scroll_speed(_scroll_speed_now())
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] stumble recovery ", _recovery_dur, "s @ mul=", recovery_speed_mul)


func _lanes() -> Array[float]:
	var lanes: Array[float] = [-2.0, 0.0, 2.0]
	if _player and "lane_positions" in _player:
		var lp: Variant = _player.lane_positions
		if lp is Array and (lp as Array).size() >= 3:
			lanes = [float(lp[0]), float(lp[1]), float(lp[2])]
	return lanes


func _update_near_miss(delta: float) -> void:
	# Quiet counter + HUD pulse — no SFX/shake/react (those caused ~every-few-seconds glitch feel)
	if _player == null or _obstacles_root == null:
		return
	_near_miss_cd = maxf(_near_miss_cd - delta, 0.0)
	if _near_miss_cd > 0.0:
		return
	var p_floor: int = int(_player.get("floor_level")) if "floor_level" in _player else 0
	var p_lane: int = int(_player.get("lane")) if "lane" in _player else 1
	for child in _scroll_nodes:
		if not is_instance_valid(child) or not (child is Node3D):
			continue
		if child.get_parent() != _obstacles_root:
			continue
		var body := child as Node3D
		var of: int = int(body.get("floor_level")) if "floor_level" in body else 0
		var ol: int = int(body.get("lane")) if "lane" in body else -1
		if of != p_floor:
			continue
		var dz: float = body.global_position.z - _player.global_position.z
		if dz > 0.2 and dz < 2.2:
			var same_lane: bool = ol == p_lane
			var adj: bool = abs(ol - p_lane) == 1
			if same_lane or adj:
				_near_miss_cd = 2.5
				_near_miss_count += 1
				_show_sync_hud("NEAR MISS")
				return


func _player_floor() -> int:
	if _player == null:
		return 0
	return int(_player.floor_level)


func _ug_floor_y() -> float:
	if _player != null and "floor_y_underground" in _player:
		return float(_player.floor_y_underground)
	if _road != null and "underground_y" in _road:
		return float(_road.underground_y)
	return -8.5


func _pick_spawn_floor(_force_lower: bool = false) -> int:
	# Prefer player's current floor so pickups stay reachable
	if _force_lower:
		return 0
	var fl: int = _player_floor()
	if fl == -1:
		return -1
	if fl == 2:
		return 2 # sky glass
	if fl == 1:
		return 1 # truck top
	return 0


func _play_go_sequence() -> void:
	if _player and _player.has_method("trigger_cam_push"):
		_player.trigger_cam_push(0.8)
	if _player and _player.has_method("add_camera_shake"):
		_player.add_camera_shake(0.06)
	# Quiet start — no GO / tutorial banner spam


func _spawn_floating_text(text: String, color: Color = Color(0.4, 1.0, 0.95)) -> void:
	# Intentionally quiet by default — only rare events should call this
	var ui := get_node_or_null("UI") as CanvasLayer
	if ui == null:
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.2, 0.9))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.position = Vector2(260, 430)
	lbl.size = Vector2(200, 36)
	ui.add_child(lbl)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 50.0, 0.4)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.4)
	tw.set_parallel(false)
	tw.tween_callback(lbl.queue_free)


func _banner_msg(text: String) -> void:
	# HUD pulse — keep copy off the mesh (SYNC / DROPZONE / SKY PATH leftovers)
	_show_sync_hud(text)


func _show_sync_hud(text: String) -> void:
	if _sync_label == null:
		return
	if _sync_tween != null and _sync_tween.is_valid():
		_sync_tween.kill()
	_sync_label.text = text
	# Same HUD slot; DROPZONE magenta, SURFACING amber, SYNC/NEAR MISS gold
	var upper := text.to_upper()
	var hold: float = 1.4
	if upper.begins_with("DROPZONE"):
		_sync_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.7))
		hold = 1.7
	elif upper.begins_with("SURFACING"):
		_sync_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.32))
		hold = 2.65
	else:
		_sync_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
	_sync_label.visible = true
	# Punch portal beats on-screen immediately so QA/event shots catch the cue
	var punch: bool = upper.begins_with("DROPZONE") or upper.begins_with("SURFACING")
	_sync_label.modulate.a = 1.0 if punch else 0.0
	_sync_tween = create_tween()
	if not punch:
		_sync_tween.tween_property(_sync_label, "modulate:a", 1.0, 0.22)
	_sync_tween.tween_interval(hold)
	_sync_tween.tween_property(_sync_label, "modulate:a", 0.0, 0.28)
	_sync_tween.tween_callback(func () -> void:
		if is_instance_valid(_sync_label):
			_sync_label.visible = false
	)


func _hide_sync_hud() -> void:
	if _sync_tween != null and _sync_tween.is_valid():
		_sync_tween.kill()
	_sync_tween = null
	if _sync_label:
		_sync_label.visible = false
		_sync_label.modulate.a = 0.0
		_sync_label.text = ""


func _banner_level(level: int) -> void:
	if _level_banner and _level_banner.has_method("show_level"):
		_level_banner.show_level(level)


func _spawn_intro_pack() -> void:
	_spawn_src = "spawn_intro_pack"
	## Fair open: short welcome batteries + gold shop-coins (distinct lanes)
	_prewarm_battery_pool()
	_prewarm_heavy_pools()
	_spawn_coin_line(1, -8.0, 2, 1.45, 0)
	_spawn_coin_line(0, -11.5, 5, 1.4, 0, 1, "coin")
	_spawn_obstacle_at(0, 0, _scene_low, -22.0)
	_spawn_obstacle_at(2, 0, _scene_high, -30.0)
	# Success line after the first jump — open left lane, not a wall
	_spawn_coin_line(0, -28.0, 2, 1.4, 0)
	_spawn_coin_line(2, -32.0, 4, 1.45, 0, 1, "coin")
	_spawn_coin_line(2, -36.0, 2, 1.45, 0)
	# First hyperloop lane-block (center) — clearly long, readable from start
	_spawn_obstacle_at_exact(1, 0, _scene_full, -40.0, 4.5)
	_hyperloops_spawned += 1
	_spawn_coin_line_elevated(1, -40.0, 2, 1.35, 2.5, 2.5)
	if _scene_ramp and _portals_root:
		# Ramp first, medium hyperloop further ahead
		_place_ramp(2, -58.0, 0)
		_ramps_spawned += 1
		_spawn_obstacle_at_exact(2, 0, _scene_full, -66.0, 3.5)
		_hyperloops_spawned += 1
		_spawn_coin_ramp_to_truck(2, -57.0, -66.0)
	if _qa_god:
		_qa_probe_revive_pads()
		# Long FULL in a side lane (not player start) so 90 s AFK shots show a shutdown tube.
		var start_lane: int = 1
		if _player and "lane" in _player:
			start_lane = clampi(int(_player.lane), 0, 2)
		var shut: int = 0 if start_lane != 0 else 2
		_spawn_long_full_shutdown(5.0, shut, -84.0)
		_qa_script_intro_floors()
	# Breathing room: let the seeded stretch play before regular density
	if _is_hardcore:
		_spawn_obs_cd = maxf(_spawn_obs_cd, 5.0)
		_spawn_sequence_cd = maxf(_spawn_sequence_cd, 11.0)
		_spawn_ramp_cd = maxf(_spawn_ramp_cd, 7.5)
		_spawn_jump_chain_cd = maxf(_spawn_jump_chain_cd, 13.0)
		_spawn_coin_cd = minf(_spawn_coin_cd, 0.45)
		_next_hyperloop_dist = maxf(_next_hyperloop_dist, maxf(world_speed, 8.0) * 14.0)
	else:
		_spawn_obs_cd = maxf(_spawn_obs_cd, 8.5)
		_spawn_sequence_cd = maxf(_spawn_sequence_cd, 22.0)
		_spawn_ramp_cd = maxf(_spawn_ramp_cd, 12.0)
		_spawn_jump_chain_cd = maxf(_spawn_jump_chain_cd, 20.0)
		_spawn_coin_cd = minf(_spawn_coin_cd, 0.35)
		_next_hyperloop_dist = maxf(_next_hyperloop_dist, maxf(world_speed, 8.0) * 24.0)
	_apply_world_speed()
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] intro pack — coin lines + ramp/truck trail")


func _boost_pad_half_z() -> float:
	return 1.7 # FloorRamp3D hit ~3.4 deep


## Jump-boost placement: ≥1s after previous obstacle ends, ≥0.3s before next starts.
## Prefer a dedicated package (boost + optional train) so pads never spawn inside hazards.
func _find_boost_clear_z(lane: int, preferred_z: float, pad_half: float, package_ahead_half: float = 0.0) -> float:
	var spd: float = maxf(world_speed, 6.0)
	var gap_after: float = spd * maxf(boost_clear_after_seconds, 0.5) # after prev obs
	var gap_before: float = spd * maxf(boost_clear_before_seconds, 0.2) # before next obs
	var z: float = preferred_z
	var pack_half: float = pad_half + package_ahead_half
	for _i in range(40):
		if _boost_slot_ok(lane, z, pad_half, pack_half, gap_after, gap_before):
			return z
		z -= gap_after * 0.35 + pad_half * 0.2
	return z


func _boost_slot_ok(
	lane: int, boost_z: float, pad_half: float, pack_half: float,
	gap_after: float, gap_before: float
) -> bool:
	## Package occupies [boost_z - pack_half, boost_z + pad_half] roughly
	var boost_lead: float = boost_z + pad_half # closer to player (hit first on pad)
	var boost_trail: float = boost_z - pack_half # further ahead (end of package)
	if _obstacles_root == null:
		return true
	for child in _obstacles_root.get_children():
		if not is_instance_valid(child) or not (child is Node3D):
			continue
		if child.is_in_group("sky_platforms"):
			continue
		if child.get("lane") == null or int(child.lane) != lane:
			continue
		var cfl: int = int(child.get("floor_level")) if child.get("floor_level") != null else 0
		if cfl != 0:
			continue
		var eh: float = _obstacle_instance_half_z(child)
		var ez: float = (child as Node3D).global_position.z
		var o_lead: float = ez + eh # closer edge
		var o_trail: float = ez - eh # further edge
		# Obstacle closer to player than boost → must fully end ≥ gap_after before boost starts
		if ez > boost_z - 0.01:
			# last contact o_trail, first boost contact boost_lead
			if boost_lead > o_trail - gap_after:
				return false
		else:
			# Obstacle further ahead → must start ≥ gap_before after package ends
			if o_lead > boost_trail - gap_before:
				return false
	for job in _pending_spawns:
		if str(job.get("kind", "")) != "full":
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		if int(job.get("floor", 0)) != 0:
			continue
		var ph: float = float(job.get("half", 0.55))
		var pz: float = float(job.get("z", 0.0))
		var p_lead: float = pz + ph
		var p_trail: float = pz - ph
		if pz > boost_z - 0.01:
			if boost_lead > p_trail - gap_after:
				return false
		else:
			if p_lead > boost_trail - gap_before:
				return false
	# Not on top of another pad / ramp or a UG drop hole in this lane (the hole needs a clear run-up)
	if _portals_root != null:
		for p in _portals_root.get_children():
			if not is_instance_valid(p) or not (p is Node3D) or p.get("lane") == null or int(p.lane) != lane:
				continue
			if p.get("_active") == false or p.get("portal_kind") == null:
				continue
			var ph2: float = float(p.boost_hit_half_z()) if p.has_method("boost_hit_half_z") else 1.8
			var mg: float = 3.0 if int(p.get("portal_kind")) == 3 else 0.8
			var pz2: float = (p as Node3D).global_position.z
			if pz2 + ph2 + mg > boost_trail and pz2 - ph2 - mg < boost_lead:
				return false
	# The pad itself must not land on run-height pickups
	if _ground_pickups_in(lane, boost_z - pad_half - 0.5, boost_z + pad_half + 0.5):
		return false
	return true


func _spawn_ramp() -> void:
	_spawn_src = "spawn_ramp"
	if _portals_root == null or _scene_ramp == null or _in_level_break:
		return
	var lane: int = randi() % 3
	# Always a real hyperloop after ramp (not a tiny cube)
	var train_mul: float = _pick_hyperloop_mul()
	if randf() < 0.35:
		train_mul = clampf(train_mul * 0.75, 3.0, 6.0) # slightly shorter after boost
	var train_half: float = _estimate_obstacle_half_z(_scene_full, train_mul)
	var pad_half: float = _boost_pad_half_z()
	# Encounter order: ramp first (higher Z), then train further ahead (more −Z)
	var ramp_to_train: float = pad_half + 1.0 + train_half
	var pack_ahead: float = ramp_to_train + train_half
	var ramp_z: float = _find_boost_clear_z(lane, obstacle_spawn_z - 2.0, pad_half, pack_ahead)
	var train_z: float = ramp_z - ramp_to_train # train further down the track
	if not _boost_slot_ok(
		lane, ramp_z, pad_half, pack_ahead,
		maxf(world_speed, 6.0) * boost_clear_after_seconds,
		maxf(world_speed, 6.0) * boost_clear_before_seconds
	):
		ramp_z = _find_boost_clear_z(lane, ramp_z - 10.0, pad_half, pack_ahead)
		train_z = ramp_z - ramp_to_train
	# Placed exactly (no gap search), so make sure it does not swallow queued / live pickups
	var shifts: int = 0
	while shifts < 3 and _pickups_hit_obstacle(lane, 0, train_z, train_half, 2):
		ramp_z = _find_boost_clear_z(lane, ramp_z - 10.0, pad_half, pack_ahead)
		train_z = ramp_z - ramp_to_train
		shifts += 1
	if _pickups_hit_obstacle(lane, 0, train_z, train_half, 2) or not _boost_slot_ok(
		lane, ramp_z, pad_half, pack_ahead,
		maxf(world_speed, 6.0) * boost_clear_after_seconds,
		maxf(world_speed, 6.0) * boost_clear_before_seconds
	):
		return

	_place_ramp(lane, ramp_z, 0)
	_ramps_spawned += 1
	# Exact place — do not let gap-search pull train into the pad
	_spawn_obstacle_at_exact(lane, 0, _scene_full, train_z, train_mul)
	_hyperloops_spawned += 1
	_spawn_coin_ramp_to_truck(lane, ramp_z + 1.0, train_z)
	# Gold shop-coins on the deck, behind the three roof batteries of the ramp trail
	var gold_n: int = clampi(int((train_half - 4.2) / 1.4) + 1, 0, 3)
	if gold_n > 0:
		_spawn_coin_line_elevated(lane, train_z - 4.2, gold_n, 1.4, 2.5, 2.5, 1, false, "coin")
	_spawn_obs_cd = maxf(_spawn_obs_cd, train_mul * 0.32 + boost_clear_after_seconds)


func _spawn_sky_ramp() -> void:
	_spawn_src = "spawn_sky_ramp"
	## Jump-box only when a real sky path follows it (pad + continuous glass on same lane).
	if _portals_root == null or _scene_ramp == null or _in_level_break:
		return
	if _underground_active:
		return
	if _post_revive_pressure_t > 0.0:
		return
	if _ramps_spawned < 1:
		return
	if randf() > 0.35 and _sky_ramps_spawned > 0:
		return
	var lane: int = randi() % 3
	var pad_half: float = _boost_pad_half_z()
	var pieces: int = 8 + randi() % 3
	var piece_len: float = 5.2
	var gap: float = 0.12
	var glass_span: float = 3.5 + float(pieces) * (piece_len + gap)
	var ramp_z: float = _find_boost_clear_z(lane, obstacle_spawn_z - 1.0, pad_half, glass_span)
	var first_plat_z: float = ramp_z - 2.8
	for i in range(pieces):
		var z: float = first_plat_z - float(i) * (piece_len + gap)
		_spawn_sky_platform(lane, z, piece_len)
	_place_ramp(lane, ramp_z, 5) # Kind.SKY_RAMP
	_sky_ramps_spawned += 1
	_spawn_coins_sky_ramp(lane, ramp_z, first_plat_z)
	# Sometimes LOW/HIGH on the glass (skip the first two pads)
	if randf() < 0.55:
		var obs_n: int = 2 + randi() % 2
		for k in range(obs_n):
			var idx: int = 3 + k * 2
			if idx >= pieces:
				break
			var oz: float = first_plat_z - float(idx) * (piece_len + gap)
			var sc: PackedScene = _scene_low if randf() < 0.6 else _scene_high
			_spawn_obstacle_at_exact(lane, 2, sc, oz)
			_spawn_obstacle_reward(lane, 2, sc, oz)
	if _sky_ramps_spawned <= 2:
		_banner_msg("SKY PATH")
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] sky stretch lane=", lane, " pieces=", pieces, " ramp_z=", ramp_z)


func _spawn_sky_platform(lane: int, spawn_z: float, length: float = 5.0, p_y: float = -999.0, chain_step: int = 0) -> void:
	var job := {
		"kind": "sky",
		"lane": lane,
		"z": spawn_z,
		"length": length,
		"y": p_y,
		"chain_step": chain_step,
		"speed": world_speed,
		"paused": _world_paused,
	}
	# Lime jump-chain pads were a 43–63 ms burst. Spread those.
	# Sky glass is a cheap shared box — building 8 at once is still under the cap
	# of spreading them into extra 33 ms frames.
	if chain_step > 0:
		_enqueue_or_build(job)
	else:
		_realize_sky(job)


func _realize_sky(job: Dictionary) -> void:
	var plat: Node = SkyPlatform3DScript.new()
	if _obstacles_root:
		_obstacles_root.add_child(plat)
	else:
		add_child(plat)
	var lanes := _lanes()
	if "lane_positions" in plat:
		plat.lane_positions = lanes
	if plat.has_method("setup"):
		plat.setup(
			int(job.get("lane", 1)),
			float(job.get("z", 0.0)),
			float(job.get("speed", world_speed)),
			float(job.get("length", 5.0)),
			float(job.get("y", -999.0)),
			int(job.get("chain_step", 0))
		)
	_hold_if_world_paused(plat)


## Four synced jump pads. Dwell ≥0.7 s each; gap shorter than a full jump so you land on the next pad.
func _spawn_jump_chain() -> void:
	_spawn_src = "spawn_jump_chain"
	if _underground_active or _in_level_break:
		return
	if _post_revive_pressure_t > 0.0:
		return
	var lane: int = randi() % 3
	var spd: float = maxf(world_speed, 8.0)
	var air: float = _jump_air_time(1.0)
	var jump_dist: float = spd * air
	# At least 0.7 s of runway after landing before the next takeoff
	var pad_len: float = spd * 0.75
	var gap: float = jump_dist * 0.50
	var step_z: float = pad_len + gap
	var pack_len: float = step_z * 3.0 + pad_len
	var z0: float = _find_boost_clear_z(lane, obstacle_spawn_z - 2.0, pad_len * 0.5, pack_len)
	_spawn_jump_chain_at(lane, z0, pad_len, gap)


## Adjacent steps stay ±1 lane so a jump + lane-change can still land.
func _jump_chain_step_lanes(start_lane: int, steps: int = 4) -> Array[int]:
	var out: Array[int] = []
	var cur: int = clampi(start_lane, 0, 2)
	for i in range(steps):
		if i > 0:
			# Prefer a different lane; QA always switches so screenshots show lane changes.
			var do_switch: bool = _qa_god or randf() < 0.78
			if do_switch:
				var dir: int = 1 if cur == 0 else (-1 if cur == 2 else (1 if randf() < 0.5 else -1))
				cur = clampi(cur + dir, 0, 2)
		out.append(cur)
	if steps >= 2:
		var all_same: bool = true
		for i in range(1, steps):
			if out[i] != out[0]:
				all_same = false
				break
		if all_same:
			out[1] = clampi(out[0] + (1 if out[0] < 2 else -1), 0, 2)
	return out


## Lime neon steps: 1 chain-step peak (lift) + landings spread on that step's lane.
## NEON_STEP_BATTERY_COUNT per step (was 2). Lane zigzag is unchanged.
## Batteries and the pad coin share the cap (max 2 built this frame, rest queued).
func _spawn_jump_chain_at(lane: int, z0: float, pad_len: float, gap: float) -> void:
	var heights: Array[float] = [1.45, 3.15, 4.90, 6.70]
	var step_z: float = pad_len + gap
	var hover: float = 0.55
	var step_lanes: Array[int] = _jump_chain_step_lanes(lane, 4)
	_jump_chain_hits = 0
	var per_step: Array[int] = []
	var before_all: int = _batteries_spawned
	for i in range(4):
		var z: float = z0 - float(i) * step_z
		var y: float = heights[i]
		var step_lane: int = step_lanes[i]
		_spawn_sky_platform(step_lane, z, pad_len, y, i + 1)
		var prev_y: float = 0.0 if i == 0 else heights[i - 1]
		var peak_y: float = prev_y + _jump_peak_height(1.0) * 0.82
		var peak_z: float = z + gap * 0.55 + pad_len * 0.25
		var before_step: int = _batteries_spawned
		# One chain_step peak — extra pickups must not stack jump-chain boost.
		_spawn_one_coin_at_y(step_lane, peak_z, peak_y, 2, i + 1)
		var land_y: float = y + hover
		var landing_zs: Array[float] = _neon_step_landing_zs(
			step_lane, z, pad_len, peak_z, z, land_y, NEON_STEP_BATTERY_COUNT - 1
		)
		for lz in landing_zs:
			_spawn_one_coin_at_y(step_lane, lz, land_y, 1, 0, true)
		per_step.append(_batteries_spawned - before_step)
		# Extra gold shop-coin on the pad (not chain_step — no boost stack).
		_spawn_one_coin_at_y(step_lane, z, land_y, 1, 0, true, "coin")
	_spawn_obs_cd = maxf(_spawn_obs_cd, 2.2)
	_banner_msg("JUMP CHAIN")
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] neon bridge batteries per_step=", per_step,
			" total=", _batteries_spawned - before_all,
			" was_per_step=2 lanes=", step_lanes,
			" pad=", "%.1f" % pad_len, " gap=", "%.1f" % gap)


## Even landing slots on one neon step. One pickup walk, then a handful of
## obstacle/rival checks — not a per-sample scan (that spiked the chain frame).
func _neon_step_landing_zs(
	lane: int, center_z: float, pad_len: float, peak_z: float, coin_z: float,
	world_y: float, want: int
) -> Array[float]:
	var out: Array[float] = []
	if want <= 0 or pad_len < 1.0:
		return out
	var sep: float = _pickup_slot_z_near() + 0.08
	var half: float = pad_len * 0.5
	var inset: float = minf(0.35, half * 0.12)
	var pad_a: float = center_z - half + inset
	var pad_b: float = center_z + half - inset
	if pad_b - pad_a <= sep:
		return out
	var blocked: Array[float] = [coin_z, peak_z]
	for oz in _lane_pickup_zs(lane):
		if oz < pad_a - sep or oz > pad_b + sep:
			continue
		blocked.append(oz)
	blocked.sort()
	var gap_a: Array[float] = []
	var gap_b: Array[float] = []
	var cursor: float = pad_a
	for bz in blocked:
		var b0: float = bz - sep
		if b0 > cursor:
			var g1: float = minf(b0, pad_b)
			if g1 - cursor >= sep * 0.45:
				gap_a.append(cursor)
				gap_b.append(g1)
		cursor = maxf(cursor, bz + sep)
	if pad_b - cursor >= sep * 0.45:
		gap_a.append(cursor)
		gap_b.append(pad_b)
	var total: float = 0.0
	for i in range(gap_a.size()):
		total += gap_b[i] - gap_a[i]
	if total <= 0.0:
		return out
	var fl: int = _pickup_floor_from_y(world_y)
	var left: int = want
	for gi in range(gap_a.size()):
		if left <= 0:
			break
		var glen: float = gap_b[gi] - gap_a[gi]
		var n: int = left if gi == gap_a.size() - 1 else mini(left, int(round(float(want) * glen / total)))
		while n > 1 and float(n - 1) * sep > glen + 0.001:
			n -= 1
		if n <= 0:
			continue
		for k in range(n):
			if left <= 0:
				break
			var z: float = (gap_a[gi] + gap_b[gi]) * 0.5 if n == 1 else gap_a[gi] + glen * float(k) / float(n - 1)
			if not _neon_landing_slot_ok(lane, z, world_y, fl, sep, out):
				continue
			out.append(z)
			left -= 1
	if left <= 0:
		return out
	for gi in range(gap_a.size()):
		var z2: float = gap_a[gi]
		while z2 <= gap_b[gi] + 0.001 and left > 0:
			if _neon_landing_slot_ok(lane, z2, world_y, fl, sep, out):
				out.append(z2)
				left -= 1
			z2 += sep
	return out


func _neon_landing_slot_ok(lane: int, z: float, world_y: float, fl: int, sep: float, chosen: Array[float]) -> bool:
	for prev in chosen:
		if absf(z - prev) < sep:
			return false
	if _pickup_blocked_by_obstacle(lane, z, world_y, fl):
		return false
	return not _pickup_rival_occupies_slot(lane, z, "battery")


func _lane_pickup_zs(lane: int) -> Array[float]:
	var zs: Array[float] = []
	if _coins_root != null:
		for child in _coins_root.get_children():
			if not is_instance_valid(child) or not (child is Node3D):
				continue
			if child.has_method("is_active") and not bool(child.is_active()):
				continue
			if child.get("lane") == null or int(child.lane) != lane:
				continue
			zs.append((child as Node3D).global_position.z)
	for job in _pending_spawns:
		var jk := str(job.get("kind", ""))
		if jk != "battery" and jk != "battery_y" and jk != "coin" and jk != "coin_y":
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		zs.append(float(job.get("z", 0.0)))
	return zs


## Returns the Z the gate was really placed at, or INF when it was dropped (pushed too far).
func _spawn_obstacle_at(lane: int, floor_lv: int, scene: PackedScene, spawn_z: float, length_mul: float = 1.0) -> float:
	if _obstacles_root == null or scene == null:
		return INF
	var half_z: float = _estimate_obstacle_half_z(scene, length_mul)
	_gap_ot = 2 if scene == _scene_full else (1 if scene == _scene_high else 0)
	var safe_z: float = _find_safe_lane_spawn_z(lane, floor_lv, spawn_z, half_z)
	_gap_ot = -1
	# Also stay clear of jump-boost pads on this lane. Street pads are not on the UG floor:
	# before Fas 56 a pad in the same lane pushed UG gates to z -150..-280 (empty start).
	if floor_lv != -1:
		safe_z = _nudge_clear_of_boosts(lane, safe_z, half_z)
		if safe_z < spawn_z - OBSTACLE_MAX_PUSH:
			return INF
	_spawn_obstacle_at_exact(lane, floor_lv, scene, safe_z, length_mul)
	_spawn_obstacle_reward(lane, floor_lv, scene, safe_z)
	return safe_z


## Reward group on the path that clears a gate: jump arc over a LOW barrier, run-height pickups
## under a HIGH one. About 70 % of gates. FULL hulls get their roof lines from their own spawners,
## UG gold has its own scheduler. Everything goes through the normal no-overlap checks.
func _spawn_obstacle_reward(lane: int, floor_lv: int, scene: PackedScene, z: float) -> void:
	if floor_lv == -1 or _ug_pre_building or _in_level_break or scene == _scene_full:
		return
	if randf() >= OBSTACLE_REWARD_CHANCE:
		return
	var kind: String = "coin" if randf() < 0.5 else "battery"
	if scene == _scene_low:
		var span: float = maxf(world_speed, 8.0) * _jump_air_time(1.0)
		_spawn_coin_line_jump_arc(lane, z + span * 0.5, 3, floor_lv, 1.0, 1, kind)
	else:
		for i in 3:
			_spawn_one_coin(lane, z + 1.3 - 1.3 * float(i), floor_lv, 1, false, kind)


func _physics_process(delta: float) -> void:
	# Same +Z step Obstacle3D / Coin3D / FloorPortal3D take while this job is not a node yet.
	if _pending_spawns.is_empty():
		return
	for i in _pending_spawns.size():
		var job := _pending_spawns[i]
		if bool(job.get("paused", false)) or bool(job.get("ug_hold", false)):
			continue
		var speed := float(job.get("speed", 0.0))
		if speed <= 0.0:
			continue
		job["z"] = float(job.get("z", 0.0)) + speed * delta
		_pending_spawns[i] = job


func _heavy_cost(job: Dictionary) -> int:
	match str(job.get("kind", "")):
		"full", "ramp":
			return HEAVY_SPAWN_CAP
		_:
			return 1


func _heavy_budget_ok(cost: int = 1) -> bool:
	var frame := Engine.get_process_frames()
	if frame != _heavy_built_frame:
		_heavy_built_frame = frame
		_heavy_built_count = 0
	if _heavy_built_count + cost > HEAVY_SPAWN_CAP:
		return false
	_heavy_built_count += cost
	return true


func _drain_heavy_spawns() -> void:
	while not _pending_spawns.is_empty():
		var cost: int = _heavy_cost(_pending_spawns[0])
		if not _heavy_budget_ok(cost):
			break
		var job: Dictionary = _pending_spawns.pop_front()
		_realize_spawn(job)


## QA diagnostics: which spawner created a node (meta "src"), read by LayoutAudit.
var _spawn_src: String = ""
var _cur_src: String = ""


func _realize_spawn(job: Dictionary) -> void:
	_ug_cur_hold = bool(job.get("ug_hold", false))
	_cur_src = str(job.get("src", ""))
	match str(job.get("kind", "")):
		"full":
			_realize_full(job)
		"ramp":
			_realize_ramp(job)
		"sky":
			_realize_sky(job)
		"battery":
			_realize_battery(job)
		"battery_y":
			_realize_battery_y(job)
		"coin":
			_realize_coin(job)
		"coin_y":
			_realize_coin_y(job)
		"boost":
			_realize_speedboost(job)
	_ug_cur_hold = false


## Budget allows an immediate build. Otherwise the job waits and its Z keeps scrolling.
## Ramp and FULL always wait for the drain, so a ramp package cannot build both
## (or their coin burst) on the decision frame. Each still costs the whole cap.
func _enqueue_or_build(job: Dictionary) -> void:
	job["src"] = _spawn_src
	if _ug_pre_building:
		job["ug_hold"] = true
	var kind := str(job.get("kind", ""))
	if kind == "full" or kind == "ramp" or not _heavy_budget_ok(_heavy_cost(job)):
		_pending_spawns.append(job)
		return
	_realize_spawn(job)


## UG discs wait on the cap but stay in front of battery GLBs, so a bridge
## backlog cannot hold them until they have scrolled into view.
func _queue_coin_ahead(job: Dictionary) -> void:
	job["src"] = _spawn_src
	if _ug_pre_building:
		job["ug_hold"] = true
	var at := 0
	while at < _pending_spawns.size():
		var jk := str(_pending_spawns[at].get("kind", ""))
		if jk != "coin" and jk != "coin_y":
			break
		at += 1
	_pending_spawns.insert(at, job)


## Collision half-Z after Obstacle3D.apply_length_multiplier (mesh base 3.5, +0.10 forgiveness).
func _queued_full_half(length_mul: float) -> float:
	var mul := clampf(length_mul, 1.0, 10.0)
	var body_z := maxf(3.5 * mul, 4.0)
	return body_z * 0.5 + 0.10


func _hold_if_world_paused(node: Node) -> void:
	if node == null:
		return
	# UG preload: held nodes wait (paused) until the drop lands. See _ug_pre_release().
	if (_ug_pre_building or _ug_cur_hold) and node.has_method("set_paused"):
		node.set_paused(true)
		node.set_meta("ug_hold", true)
		return
	if node.has_meta("ug_hold"):
		node.remove_meta("ug_hold")
	if _world_paused and node.has_method("set_paused"):
		node.set_paused(true)


func _emit_obstacle_now(scene: PackedScene, lane: int, floor_lv: int, spawn_z: float, length_mul: float, speed: float) -> void:
	if _obstacles_root == null or scene == null:
		return
	var obs: Node = scene.instantiate()
	_obstacles_root.add_child(obs)
	var lanes := _lanes()
	if "lane_positions" in obs:
		obs.lane_positions = lanes
	if obs.has_method("setup"):
		obs.setup(lane, spawn_z, speed, floor_lv, length_mul)
	obs.set_meta("src", _spawn_src)
	_hold_if_world_paused(obs)


func _realize_full(job: Dictionary) -> void:
	if _obstacles_root == null or _scene_full == null:
		return
	var obs: Node = _claim_full_node()
	if obs == null:
		return
	var lanes := _lanes()
	if "lane_positions" in obs:
		obs.lane_positions = lanes
	if obs.has_method("setup"):
		obs.setup(
			int(job.get("lane", 1)),
			float(job.get("z", obstacle_spawn_z)),
			float(job.get("speed", world_speed)),
			int(job.get("floor", 0)),
			float(job.get("mul", 1.0))
		)
	obs.set_meta("src", _cur_src)
	_hold_if_world_paused(obs)


func _place_ramp(lane: int, spawn_z: float, portal_kind: int, groups: Array = []) -> void:
	if _portals_root == null or _scene_ramp == null:
		return
	var job := {
		"kind": "ramp",
		"lane": lane,
		"z": spawn_z,
		"portal_kind": portal_kind,
		"groups": groups.duplicate(),
		"src": _spawn_src,
		"speed": world_speed,
		"paused": _world_paused,
	}
	_enqueue_or_build(job)


func _realize_ramp(job: Dictionary) -> void:
	if _portals_root == null or _scene_ramp == null:
		return
	var portal: Node = _claim_ramp_node()
	if portal == null:
		return
	var lanes := _lanes()
	if "lane_positions" in portal:
		portal.lane_positions = lanes
	if portal.has_method("setup"):
		portal.setup(int(job.get("lane", 1)), float(job.get("z", 0.0)), float(job.get("speed", world_speed)), int(job.get("portal_kind", 0)))
	portal.set_meta("src", str(job.get("src", "")))
	var groups: Variant = job.get("groups", [])
	if groups is Array:
		for g in groups:
			portal.add_to_group(str(g))
	_hold_if_world_paused(portal)


func _prewarm_heavy_pools() -> void:
	if _heavies_prewarmed:
		return
	_heavies_prewarmed = true
	if _obstacles_root != null and _scene_full != null:
		for _i in FULL_POOL_WARM:
			var obs := _scene_full.instantiate()
			if obs.has_method("set_pooled"):
				obs.set_pooled(true)
			_obstacles_root.add_child(obs)
			if obs.has_signal("despawned") and not obs.despawned.is_connected(_on_pooled_full_despawned):
				obs.despawned.connect(_on_pooled_full_despawned.bind(obs))
			# Build the tube once under the loading hold. Later spawns only resize it.
			if obs.has_method("setup"):
				obs.setup(1, 40.0, 0.0, 0, 6.0)
			if obs is Node3D:
				(obs as Node3D).global_position = Vector3(0.0, -420.0, 40.0)
			if obs.has_method("deactivate"):
				obs.deactivate()
			elif not _full_pool.has(obs):
				_full_pool.append(obs)
	if _portals_root != null and _scene_ramp != null:
		for _j in RAMP_POOL_WARM:
			var portal := _scene_ramp.instantiate()
			if portal.has_method("set_pooled"):
				portal.set_pooled(true)
			_portals_root.add_child(portal)
			if portal.has_signal("despawned") and not portal.despawned.is_connected(_on_pooled_ramp_despawned):
				portal.despawned.connect(_on_pooled_ramp_despawned.bind(portal))
			if portal is Node3D:
				(portal as Node3D).global_position = Vector3(0.0, -420.0, 40.0)
			if portal.has_method("deactivate"):
				portal.deactivate()
			elif not _ramp_pool.has(portal):
				_ramp_pool.append(portal)


func _on_pooled_full_despawned(obs: Node) -> void:
	if obs == null or not is_instance_valid(obs):
		return
	if obs.get("_pooled") != true:
		return
	if not _full_pool.has(obs):
		_full_pool.append(obs)
	obs.visible = false
	if obs is Node3D:
		(obs as Node3D).global_position = Vector3(0.0, -420.0, 40.0)


func _on_pooled_ramp_despawned(portal: Node) -> void:
	if portal == null or not is_instance_valid(portal):
		return
	if portal.get("_pooled") != true:
		return
	if not _ramp_pool.has(portal):
		_ramp_pool.append(portal)
	portal.visible = false
	if portal is Node3D:
		(portal as Node3D).global_position = Vector3(0.0, -420.0, 40.0)


func _claim_full_node() -> Node:
	while not _full_pool.is_empty():
		var pooled: Node = _full_pool.pop_back()
		if is_instance_valid(pooled):
			return pooled
	var obs := _scene_full.instantiate()
	if obs.has_method("set_pooled"):
		obs.set_pooled(true)
	_obstacles_root.add_child(obs)
	if obs.has_signal("despawned") and not obs.despawned.is_connected(_on_pooled_full_despawned):
		obs.despawned.connect(_on_pooled_full_despawned.bind(obs))
	return obs


func _claim_ramp_node() -> Node:
	while not _ramp_pool.is_empty():
		var pooled: Node = _ramp_pool.pop_back()
		if is_instance_valid(pooled):
			return pooled
	var portal := _scene_ramp.instantiate()
	if portal.has_method("set_pooled"):
		portal.set_pooled(true)
	_portals_root.add_child(portal)
	if portal.has_signal("despawned") and not portal.despawned.is_connected(_on_pooled_ramp_despawned):
		portal.despawned.connect(_on_pooled_ramp_despawned.bind(portal))
	return portal


func _prewarm_battery_pool() -> void:
	if _batteries_prewarmed or _coins_root == null or _scene_coin == null:
		return
	_batteries_prewarmed = true
	for _i in BATTERY_POOL_WARM:
		var coin := _scene_coin.instantiate()
		if "pickup_kind" in coin:
			coin.pickup_kind = "battery"
		if coin.has_method("set_pooled"):
			coin.set_pooled(true)
		_coins_root.add_child(coin)
		_wire_coin_collected(coin)
		if coin.has_signal("despawned") and not coin.despawned.is_connected(_on_pooled_coin_despawned):
			coin.despawned.connect(_on_pooled_coin_despawned.bind(coin))
		if coin is Node3D:
			(coin as Node3D).global_position = Vector3(0.0, -420.0, 40.0)
		if coin.has_method("deactivate"):
			coin.deactivate()
		else:
			coin.visible = false
			if not _battery_pool.has(coin):
				_battery_pool.append(coin)


func _on_pooled_coin_despawned(coin: Node) -> void:
	if coin == null or not is_instance_valid(coin):
		return
	if coin.get("_pooled") != true:
		return
	if not _battery_pool.has(coin):
		_battery_pool.append(coin)
	coin.visible = false
	if coin is Node3D:
		(coin as Node3D).global_position = Vector3(0.0, -420.0, 40.0)


func _claim_battery_node() -> Node:
	while not _battery_pool.is_empty():
		var pooled: Node = _battery_pool.pop_back()
		if is_instance_valid(pooled):
			if "pickup_kind" in pooled:
				pooled.pickup_kind = "battery"
			return pooled
	var coin := _scene_coin.instantiate()
	if "pickup_kind" in coin:
		coin.pickup_kind = "battery"
	if coin.has_method("set_pooled"):
		coin.set_pooled(true)
	_coins_root.add_child(coin)
	_wire_coin_collected(coin)
	if coin.has_signal("despawned") and not coin.despawned.is_connected(_on_pooled_coin_despawned):
		coin.despawned.connect(_on_pooled_coin_despawned.bind(coin))
	return coin


func _wire_coin_collected(coin: Node) -> void:
	if coin != null:
		coin.set_meta("src", _cur_src)
	if coin == null or coin.has_meta("collect_wired"):
		return
	coin.set_meta("collect_wired", true)
	if coin.has_signal("collected"):
		coin.collected.connect(func(amt: int) -> void: _on_coin_collected(amt, coin))


func _realize_battery(job: Dictionary) -> void:
	if _coins_root == null or _scene_coin == null:
		return
	var kind := str(job.get("pickup", "battery"))
	var lane := int(job.get("lane", 1))
	var spawn_z := float(job.get("z", 0.0))
	var floor_lv := int(job.get("floor", 0))
	var value := int(job.get("value", 1))
	var high_value := bool(job.get("high", false))
	var speed := float(job.get("speed", world_speed))
	var coin: Node = _claim_battery_node()
	if "pickup_kind" in coin:
		coin.pickup_kind = kind
	var lanes := _lanes()
	if "lane_positions" in coin:
		coin.lane_positions = lanes
	if coin.has_method("setup"):
		coin.setup(lane, spawn_z, speed, floor_lv)
	if high_value and coin.has_method("configure_high_value"):
		coin.configure_high_value(maxi(value, 5))
	elif value > 1:
		if "coin_value" in coin:
			coin.coin_value = value
		if coin.has_method("_apply_value_look"):
			coin._apply_value_look()
	elif floor_lv == -1:
		if "coin_value" in coin:
			coin.coin_value = 2
		if coin.has_method("_apply_value_look"):
			coin._apply_value_look()
	_wire_coin_collected(coin)
	if _powerups and _powerups.has_method("on_coin_spawned"):
		_powerups.on_coin_spawned(coin)
	_hold_if_world_paused(coin)


func _realize_battery_y(job: Dictionary) -> void:
	if _coins_root == null or _scene_coin == null:
		return
	var kind := str(job.get("pickup", "battery"))
	var lane := int(job.get("lane", 1))
	var spawn_z := float(job.get("z", 0.0))
	var world_y := float(job.get("y", 0.55))
	var value := int(job.get("value", 1))
	var chain_step := int(job.get("chain", 0))
	var speed := float(job.get("speed", world_speed))
	var coin: Node = _claim_battery_node()
	if "pickup_kind" in coin:
		coin.pickup_kind = kind
	var lanes := _lanes()
	if "lane_positions" in coin:
		coin.lane_positions = lanes
	if coin.has_method("setup"):
		coin.setup(lane, spawn_z, speed, 0)
	coin.global_position.y = world_y
	if "hover_height" in coin:
		coin.hover_height = 0.0
	if chain_step > 0 and "jump_chain_step" in coin:
		coin.jump_chain_step = chain_step
	if value > 1 and "coin_value" in coin:
		coin.coin_value = value
		if coin.has_method("_apply_value_look"):
			coin._apply_value_look()
	_wire_coin_collected(coin)
	if _powerups and _powerups.has_method("on_coin_spawned"):
		_powerups.on_coin_spawned(coin)
	_hold_if_world_paused(coin)


func _realize_coin(job: Dictionary) -> void:
	if _coins_root == null or _scene_coin == null:
		return
	var kind := str(job.get("pickup", "coin"))
	var lane := int(job.get("lane", 1))
	var spawn_z := float(job.get("z", 0.0))
	var floor_lv := int(job.get("floor", 0))
	var value := int(job.get("value", 1))
	var speed := float(job.get("speed", world_speed))
	if floor_lv == -1 and OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[UGCoin] realized z=%.1f lane=%d obstacle_spawn_z=%.1f" % [spawn_z, lane, obstacle_spawn_z])
	var coin: Node = _scene_coin.instantiate()
	if "pickup_kind" in coin:
		coin.pickup_kind = kind
	_coins_root.add_child(coin)
	var lanes := _lanes()
	if "lane_positions" in coin:
		coin.lane_positions = lanes
	if coin.has_method("setup"):
		coin.setup(lane, spawn_z, speed, floor_lv)
	if coin.has_method("configure_as_gold_coin"):
		coin.configure_as_gold_coin(maxi(value, 1))
	elif "coin_value" in coin:
		coin.coin_value = maxi(value, 1)
		if coin.has_method("_apply_value_look"):
			coin._apply_value_look()
	if coin.has_signal("collected"):
		coin.collected.connect(func(amt: int) -> void: _on_coin_collected(amt, coin))
	if _powerups and _powerups.has_method("on_coin_spawned"):
		_powerups.on_coin_spawned(coin)
	_hold_if_world_paused(coin)


func _realize_coin_y(job: Dictionary) -> void:
	if _coins_root == null or _scene_coin == null:
		return
	var kind := str(job.get("pickup", "coin"))
	var lane := int(job.get("lane", 1))
	var spawn_z := float(job.get("z", 0.0))
	var world_y := float(job.get("y", 0.55))
	var value := int(job.get("value", 1))
	var chain_step := int(job.get("chain", 0))
	var speed := float(job.get("speed", world_speed))
	var coin: Node = _scene_coin.instantiate()
	if "pickup_kind" in coin:
		coin.pickup_kind = kind
	_coins_root.add_child(coin)
	var lanes := _lanes()
	if "lane_positions" in coin:
		coin.lane_positions = lanes
	if coin.has_method("setup"):
		coin.setup(lane, spawn_z, speed, 0)
	coin.global_position.y = world_y
	if "hover_height" in coin:
		coin.hover_height = 0.0
	if chain_step > 0 and "jump_chain_step" in coin:
		coin.jump_chain_step = chain_step
	if coin.has_method("configure_as_gold_coin"):
		coin.configure_as_gold_coin(maxi(value, 1))
	elif value > 1 and "coin_value" in coin:
		coin.coin_value = value
		if coin.has_method("_apply_value_look"):
			coin._apply_value_look()
	if coin.has_signal("collected"):
		coin.collected.connect(func(amt: int) -> void: _on_coin_collected(amt, coin))
	if _powerups and _powerups.has_method("on_coin_spawned"):
		_powerups.on_coin_spawned(coin)
	_hold_if_world_paused(coin)


func _realize_speedboost(job: Dictionary) -> void:
	if _powerups_root == null or _scene_speedboost == null:
		return
	var lane := int(job.get("lane", 1))
	var fl := int(job.get("floor", 0))
	var pu: Node = _scene_speedboost.instantiate()
	_powerups_root.add_child(pu)
	var lanes := _lanes()
	if "lane_positions" in pu:
		pu.lane_positions = lanes
	if "powerup_type" in pu:
		pu.powerup_type = int(PowerUp.Type.SPEEDBOOST)
	if "duration" in pu:
		pu.duration = 10.0
	if pu.has_method("setup"):
		pu.setup(lane, float(job.get("z", powerup_spawn_z)), float(job.get("speed", world_speed)), fl)
	if pu.has_signal("collected"):
		pu.collected.connect(_on_powerup_collected)
	_hold_if_world_paused(pu)
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] speedboost spawned lane=", lane, " floor=", fl)


## Place without gap search (used for ramp→train package).
func _spawn_obstacle_at_exact(lane: int, floor_lv: int, scene: PackedScene, spawn_z: float, length_mul: float = 1.0) -> void:
	if _obstacles_root == null or scene == null:
		return
	if floor_lv == -1 and OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[UGObs] decided z=%.1f lane=%d obstacle_spawn_z=%.1f" % [spawn_z, lane, obstacle_spawn_z])
	# FULL rebuilds a hyperloop tube. Spread those; LOW/HIGH stay immediate.
	if scene == _scene_full:
		var job := {
			"kind": "full",
			"lane": lane,
			"floor": floor_lv,
			"z": spawn_z,
			"mul": length_mul,
			"half": _queued_full_half(length_mul),
			"speed": world_speed,
			"paused": _world_paused,
		}
		_enqueue_or_build(job)
		return
	_emit_obstacle_now(scene, lane, floor_lv, spawn_z, length_mul, world_speed)


## Keep new obstacles out of boost pads (1s after / 0.3s before rules, inverted).
func _nudge_clear_of_boosts(lane: int, spawn_z: float, half_z: float) -> float:
	if _portals_root == null:
		return spawn_z
	var spd: float = maxf(world_speed, 6.0)
	var gap_after: float = spd * maxf(boost_clear_after_seconds, 0.5)
	var gap_before: float = spd * maxf(boost_clear_before_seconds, 0.2)
	var pad_half: float = _boost_pad_half_z()
	var z: float = spawn_z
	for _i in range(24):
		var ok: bool = true
		for p in _portals_root.get_children():
			if not is_instance_valid(p) or not (p is Node3D):
				continue
			if p.get("lane") == null or int(p.lane) != lane:
				continue
			var kind: int = int(p.get("portal_kind")) if p.get("portal_kind") != null else 0
			# Jump boosts (RAMP_UP=0, SKY_RAMP=5) and the UG drop hole (3): gates keep off the hole
			if kind == 3:
				var hz3: float = (p as Node3D).global_position.z
				if absf(hz3 - z) < half_z + 2.0 + 2.5:
					ok = false
					break
				continue
			if kind != 0 and kind != 5:
				continue
			var bz: float = (p as Node3D).global_position.z
			var b_lead: float = bz + pad_half
			var b_trail: float = bz - pad_half
			var o_lead: float = z + half_z
			var o_trail: float = z - half_z
			# Obstacle after boost (closer): need gap_before between boost end and obs start
			if z > bz:
				if o_lead > b_trail - gap_before:
					ok = false
					break
			else:
				# Obstacle before boost (further): need gap_after between obs end and boost start
				if b_lead > o_trail - gap_after:
					ok = false
					break
		if ok and _pending_ramp_blocks(lane, z, half_z, gap_after, gap_before, pad_half):
			ok = false
		if ok:
			return z
		z -= gap_after * 0.4 + half_z * 0.15
	return z


func _pending_ramp_blocks(lane: int, z: float, half_z: float, gap_after: float, gap_before: float, pad_half: float) -> bool:
	for job in _pending_spawns:
		if str(job.get("kind", "")) != "ramp":
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		var kind: int = int(job.get("portal_kind", 0))
		if kind != 0 and kind != 5:
			continue
		var bz: float = float(job.get("z", 0.0))
		var b_lead: float = bz + pad_half
		var b_trail: float = bz - pad_half
		var o_lead: float = z + half_z
		var o_trail: float = z - half_z
		if z > bz:
			if o_lead > b_trail - gap_before:
				return true
		else:
			if b_lead > o_trail - gap_after:
				return true
	return false


## Half-depth along Z for spacing (matches Obstacle3D hit box roughly).
func _estimate_obstacle_half_z(scene: PackedScene, length_mul: float = 1.0) -> float:
	if scene == _scene_full:
		# Same value the queued job and the collision box use (was 1.55 * mul: pads / pods /
		# pickups were placed up to 0.3 * mul m inside the hull).
		return _queued_full_half(length_mul)
	if scene == _scene_high:
		return 0.55
	if scene == _scene_low:
		return 0.48
	return 0.55


func _obstacle_instance_half_z(obs: Node) -> float:
	if obs == null:
		return 0.55
	if obs.has_method("_hit_z_half_extent"):
		return maxf(float(obs.call("_hit_z_half_extent")), 0.35)
	var mul: float = float(obs.get("length_multiplier")) if obs.get("length_multiplier") != null else 1.0
	var ot: int = int(obs.get("obstacle_type")) if obs.get("obstacle_type") != null else 0
	if ot == 2: # FULL
		return 1.55 * maxf(mul, 1.0)
	return 0.55


## Obstacle type being placed by _spawn_obstacle_at (0 LOW, 1 HIGH, 2 FULL), -1 otherwise.
var _gap_ot: int = -1
## A gate pushed further than this behind its wanted Z is dropped instead of floating alone.
const OBSTACLE_MAX_PUSH: float = 45.0
## Share of LOW / HIGH gates that get a reward group on the path that clears them.
const OBSTACLE_REWARD_CHANCE: float = 0.7


## True if [center±half] on this lane/floor has ≥ gap_seconds clear of other obstacles.
func _lane_gap_ok(lane: int, floor_lv: int, center_z: float, half_z: float, min_gap: float) -> bool:
	if _obstacles_root == null:
		return true
	var new_min: float = center_z - half_z
	var new_max: float = center_z + half_z
	for child in _obstacles_root.get_children():
		if not is_instance_valid(child) or not (child is Node3D):
			continue
		# Sky platforms are not street obstacles
		if child.is_in_group("sky_platforms"):
			continue
		if child.get("lane") == null:
			continue
		if int(child.lane) != lane:
			continue
		var cfl: int = int(child.get("floor_level")) if child.get("floor_level") != null else 0
		if cfl != floor_lv:
			continue
		var eh: float = _obstacle_instance_half_z(child)
		var ez: float = (child as Node3D).global_position.z
		var e_min: float = ez - eh
		var e_max: float = ez + eh
		# Overlap
		if new_max >= e_min and new_min <= e_max:
			return false
		# Gap between segments along Z
		if new_max < e_min:
			if e_min - new_max < min_gap:
				return false
		elif e_max < new_min:
			if new_min - e_max < min_gap:
				return false
	for job in _pending_spawns:
		if str(job.get("kind", "")) != "full":
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		if int(job.get("floor", 0)) != floor_lv:
			continue
		var ph: float = float(job.get("half", 0.55))
		var pz: float = float(job.get("z", 0.0))
		var p_min: float = pz - ph
		var p_max: float = pz + ph
		if new_max >= p_min and new_min <= p_max:
			return false
		if new_max < p_min:
			if p_min - new_max < min_gap:
				return false
		elif p_max < new_min:
			if new_min - p_max < min_gap:
				return false
	if _gap_ot >= 0 and _pickups_hit_obstacle(lane, floor_lv, center_z, half_z, _gap_ot):
		return false
	return true


## Push spawn further ahead (−Z) until same-lane gap ≥ same_lane_gap_seconds.
func _find_safe_lane_spawn_z(lane: int, floor_lv: int, preferred_z: float, half_z: float) -> float:
	var min_gap: float = maxf(world_speed, 6.0) * maxf(same_lane_gap_seconds, 0.15)
	var z: float = preferred_z
	for _i in range(32):
		if _lane_gap_ok(lane, floor_lv, z, half_z, min_gap):
			return z
		# Nudge further down the track (more negative)
		z -= min_gap * 0.55 + half_z * 0.15
	return z


## Hyperloop lengths (multiples of ~3.5 m base): short pod / medium / long / mega
func _pick_hyperloop_mul() -> float:
	var r: float = randf()
	if _is_hardcore:
		if r < 0.25:
			return 3.5 + randf() * 1.5 # 3.5–5
		if r < 0.65:
			return 5.5 + randf() * 2.0 # 5.5–7.5
		return 8.0 + randf() * 2.0 # 8–10
	# Casual: still clearly long (never tiny cube)
	if r < 0.35:
		return 3.0 + randf() * 1.2 # 3–4.2
	if r < 0.75:
		return 4.5 + randf() * 2.0 # 4.5–6.5
	return 6.5 + randf() * 2.0 # 6.5–8.5


func _pick_long_full_mul() -> float:
	return _pick_hyperloop_mul()


var _hyperloops_spawned: int = 0
## Next distance (meters) when we strongly prefer a hyperloop lane-block
var _next_hyperloop_dist: float = 28.0


## Lane-block hyperloop: shuts one street lane; roof is the escape.
## force_lane < 0 = random. force_z ≈ 0 = use obstacle_spawn_z.
func _spawn_long_full_shutdown(force_mul: float = -1.0, force_lane: int = -1, force_z: float = 0.0) -> void:
	_spawn_src = "spawn_long_full_shutdown"
	if _scene_full == null:
		return
	var shut_lane: int = force_lane if force_lane >= 0 and force_lane <= 2 else randi() % 3
	var free_lane: int = (shut_lane + 1 + randi() % 2) % 3
	if free_lane == shut_lane:
		free_lane = (shut_lane + 1) % 3
	var mul: float = force_mul if force_mul >= 2.5 else _pick_hyperloop_mul()
	var z0: float = obstacle_spawn_z if is_zero_approx(force_z) else force_z
	var tz: float = _spawn_obstacle_at(shut_lane, 0, _scene_full, z0, mul)
	if is_inf(tz):
		_spawn_obs_cd = maxf(_spawn_obs_cd, 0.8)
		return
	z0 = tz # roof lines and the open-lane line follow the hull, not the wanted Z
	_hyperloops_spawned += 1
	# Roof coins along the loop
	var half_body: float = 1.75 * mul
	var coin_n: int = clampi(2 + int(mul * 0.25), 2, 4)
	var spacing: float = maxf((half_body * 1.5) / float(maxi(coin_n - 1, 1)), 1.15)
	_spawn_coin_line_elevated(
		shut_lane, z0, coin_n, spacing,
		2.5, 2.5
	)
	_spawn_coin_line(free_lane, z0 - 2.0, 2, 1.45, 0)
	var third: int = 3 - shut_lane - free_lane
	# Skip extra 3rd-lane pressure when Z is forced (QA intro placement)
	if is_zero_approx(force_z) and third >= 0 and third <= 2 and randf() < (0.4 if _is_hardcore else 0.22):
		_spawn_obstacle_at(third, 0, _scene_low if randf() < 0.65 else _scene_high, z0 - 3.0)
	var breath: float = mul * (0.28 if _is_hardcore else 0.38) + (1.0 if _is_hardcore else 1.5)
	_spawn_obs_cd = maxf(_spawn_obs_cd, breath)
	_spawn_sequence_cd = maxf(_spawn_sequence_cd, breath * 0.8)
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] HYPERLOOP lane=", shut_lane, " mul=", "%.1f" % mul, " free=", free_lane)


func _spawn_obstacle() -> void:
	_spawn_src = "spawn_obstacle"
	if _is_game_over or _is_dying:
		return
	if _obstacles_root == null or _in_level_break:
		return
	var fl: int = -1 if _player_floor() == -1 else 0
	if fl == -1:
		_spawn_underground_obstacle_cluster()
		return
	# Frequent hyperloop lane-blocks (QA: players never saw long trucks)
	var long_chance: float = _full_shutdown_chance()
	if not _in_retention_intro():
		if _hyperloops_spawned <= 1 and _distance > 18.0:
			long_chance = 1.0
		elif _distance >= _next_hyperloop_dist:
			long_chance = maxf(long_chance, 0.72)
	if randf() < long_chance and _scene_full:
		_spawn_long_full_shutdown()
		_next_hyperloop_dist = _distance + maxf(world_speed, 8.0) * (6.5 if _is_hardcore else 9.0)
		return
	var pattern: int = randi() % 5
	if _in_retention_intro():
		# Casual: single barrier + coins. Hardcore: 0–2 still leave a free lane.
		pattern = (randi() % 3) if _is_hardcore else 1
	match pattern:
		0:
			var free_lane: int = randi() % 3
			for L in range(3):
				if L == free_lane:
					continue
				var sc: PackedScene = _scene_low if randf() < 0.55 else _scene_high
				_spawn_obstacle_at(L, 0, sc, obstacle_spawn_z - float(L) * 0.4)
			_spawn_coin_line(free_lane, obstacle_spawn_z - 2.0, 2, 1.4, 0)
		1:
			# Single barrier OR short hyperloop pod
			var block_lane: int = randi() % 3
			if randf() < 0.45 and _scene_full:
				_spawn_obstacle_at(block_lane, 0, _scene_full, obstacle_spawn_z, 2.8 + randf() * 1.2)
				_hyperloops_spawned += 1
			else:
				_spawn_obstacle_at(block_lane, 0, _scene_low if randf() < 0.5 else _scene_high, obstacle_spawn_z)
			var safe: int = (block_lane + 1) % 3
			_spawn_coin_line(safe, obstacle_spawn_z - 1.0, 2, 1.4, 0)
		2:
			_spawn_obstacle_at(0, 0, _scene_low, obstacle_spawn_z)
			_spawn_obstacle_at(2, 0, _scene_high, obstacle_spawn_z - 3.2)
			_spawn_obstacle_at(1, 0, _scene_low, obstacle_spawn_z - 6.4)
			_spawn_coin_line(1, obstacle_spawn_z - 1.5, 2, 1.45, 0)
		3:
			# Hyperloop + roof coins (always long enough to read as a loop)
			var train_lane: int = randi() % 3
			var mul: float = _pick_hyperloop_mul()
			var tz3: float = _spawn_obstacle_at(train_lane, 0, _scene_full, obstacle_spawn_z, mul)
			if not is_inf(tz3):
				_hyperloops_spawned += 1
				_spawn_coin_line_elevated(train_lane, tz3, 3, 1.3, 2.5, 2.5)
			# Approach coins on an open lane — street-height on the FULL hull is unreachable
			var approach: int = _pick_reachable_pickup_lane(
				obstacle_spawn_z - 6.0, _pickup_y_for_floor(0), 0, train_lane
			)
			if approach >= 0:
				_spawn_coin_line(approach, obstacle_spawn_z - 6.0, 1, 1.45, 0)
			_spawn_obs_cd = maxf(_spawn_obs_cd, mul * 0.3 + 1.0)
		_:
			# Prefer hyperloop over tiny full cubes
			var scene: PackedScene = _pick_weighted([
				[_scene_low, weight_low],
				[_scene_high, weight_high],
				[_scene_full, weight_full * 1.4],
			])
			if scene == null:
				return
			var lane: int = randi() % 3
			if scene == _scene_full:
				var m: float = _pick_hyperloop_mul()
				var tzm: float = _spawn_obstacle_at(lane, 0, scene, obstacle_spawn_z, m)
				if not is_inf(tzm):
					_hyperloops_spawned += 1
					_spawn_coin_line_elevated(lane, tzm, 2, 1.3, 2.5, 2.5)
			else:
				_spawn_obstacle_at(lane, 0, scene, obstacle_spawn_z)
			if randf() < 0.3 * _density_scale:
				var other: int = (lane + 1 + randi() % 2) % 3
				_spawn_obstacle_at(other, 0, _scene_low if randf() < 0.6 else _scene_high, obstacle_spawn_z - 1.2)


func _spawn_obstacle_twin(lane: int, floor_lv: int) -> void:
	_spawn_src = "spawn_obstacle_twin"
	if _obstacles_root == null:
		return
	var scene: PackedScene = _pick_weighted([
		[_scene_low, weight_low], [_scene_full, weight_full * 0.7],
	])
	if scene == null:
		return
	_spawn_obstacle_at_exact(lane, floor_lv, scene, obstacle_spawn_z - 1.5, 1.0)


## First ~26 s Casual / ~16 s Hardcore — generous readable stretch.
func _in_retention_intro() -> bool:
	var t: float = _distance / maxf(world_speed, 8.0)
	return t < (16.0 if _is_hardcore else 26.0)


## 3–5 obstacle sequence: optional elevated path OR required path
func _spawn_obstacle_sequence() -> void:
	_spawn_src = "spawn_obstacle_sequence"
	if _obstacles_root == null or _in_level_break:
		return
	if _in_retention_intro() and not _is_hardcore:
		return
	var count: int = 3 + randi() % 3 # 3–5
	var path_lane: int = randi() % 3
	# Hardcore → more required; Casual → more optional
	var required: bool = randf() < (0.55 if _is_hardcore else 0.28)
	if _in_retention_intro():
		required = false
	var spacing: float = 2.6 if _is_hardcore else 3.2
	var z0: float = obstacle_spawn_z

	if required:
		# Other lanes blocked — player must take path_lane (trains)
		for i in range(count):
			var z: float = z0 - float(i) * spacing
			# Blockers follow the pod's real Z (the gap rules push pods apart; a fixed Z left
			# blockers hundreds of metres away from their pod).
			var pz: float = _spawn_obstacle_at(path_lane, 0, _scene_full, z)
			if is_inf(pz):
				continue
			for L in range(3):
				if L == path_lane:
					continue
				var block: PackedScene = _scene_full if randf() < 0.55 else _scene_low
				_spawn_obstacle_at(L, 0, block, pz - 0.4)
		# Breathing room after required path (casual more open)
		var breath: float = 2.4 if _is_hardcore else 3.6
		_spawn_obs_cd = maxf(_spawn_obs_cd, float(count) * 0.55 + breath)
		_spawn_coin_line(path_lane, z0 - float(count) * spacing - 2.0, 2, 1.4, 0)
	else:
		# Optional elevated only — never stack with required on same stretch
		var near_pod_z: float = -1.0e9
		for i in range(count):
			var z: float = z0 - float(i) * spacing
			var pz2: float = _spawn_obstacle_at(path_lane, 0, _scene_full, z)
			if is_inf(pz2):
				continue
			near_pod_z = maxf(near_pod_z, pz2)
			if randf() < (0.35 if not _is_hardcore else 0.5):
				var L2: int = (path_lane + 1 + randi() % 2) % 3
				_spawn_obstacle_at(L2, 0, _scene_low if randf() < 0.65 else _scene_high, pz2 - 1.2)
		if near_pod_z > -1.0e8 and _scene_ramp and _portals_root and randf() < 0.7:
			# Pad in front of the nearest pod: pod front + the clear gap + the pad itself
			var spd_b: float = maxf(world_speed, 6.0)
			var rz: float = near_pod_z + _estimate_obstacle_half_z(_scene_full) + spd_b * boost_clear_before_seconds \
				+ _boost_pad_half_z() + 0.3
			if _boost_slot_ok(path_lane, rz, _boost_pad_half_z(), _boost_pad_half_z(),
					spd_b * boost_clear_after_seconds, spd_b * boost_clear_before_seconds):
				_place_ramp(path_lane, rz, 0)
		_spawn_obs_cd = maxf(_spawn_obs_cd, float(count) * 0.55 + (1.2 if _is_hardcore else 2.0))
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] sequence count=", count, " required=", required, " lane=", path_lane)


func _spawn_underground_entrance(level: int, force_lane: int = -1, force_z: float = 0.0) -> Node:
	if _portals_root == null or _scene_hole == null:
		return null
	_underground_spawned_level = level
	var lane: int = force_lane if force_lane >= 0 and force_lane <= 2 else randi() % 3
	var spawn_z: float = obstacle_spawn_z - 4.0 if is_zero_approx(force_z) else force_z
	if force_lane < 0 or force_lane > 2:
		# Prefer a lane whose street stretch at the hole is free of gates and pads
		for off in 3:
			var cand: int = (lane + off) % 3
			if _hole_lane_clear(cand, spawn_z):
				lane = cand
				break
	var lanes := _lanes()
	# Reuse hole scene with UNDERGROUND_DROP kind (enum 3)
	var portal: Node = _scene_hole.instantiate()
	_portals_root.add_child(portal)
	if "lane_positions" in portal:
		portal.lane_positions = lanes
	if portal.has_method("setup"):
		portal.setup(lane, spawn_z, world_speed, 3) # Kind.UNDERGROUND_DROP
	if portal.has_signal("approaching") and not portal.approaching.is_connected(_on_ug_portal_approaching):
		portal.approaching.connect(_on_ug_portal_approaching)
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] underground entrance L", level, " lane=", lane)
	return portal


## True when no street obstacle (live or queued) or jump pad overlaps the hole's footprint + run-up.
func _hole_lane_clear(lane: int, z: float) -> bool:
	if _obstacles_root != null:
		for child in _obstacles_root.get_children():
			if not is_instance_valid(child) or not (child is Node3D) or child.is_in_group("sky_platforms"):
				continue
			if child.get("lane") == null or int(child.lane) != lane:
				continue
			if (int(child.get("floor_level")) if child.get("floor_level") != null else 0) != 0:
				continue
			if absf((child as Node3D).global_position.z - z) < _obstacle_instance_half_z(child) + 4.5:
				return false
	for job in _pending_spawns:
		var jk := str(job.get("kind", ""))
		if (jk == "full" or jk == "ramp") and int(job.get("lane", -1)) == lane and int(job.get("floor", 0)) == 0 \
				and absf(float(job.get("z", 0.0)) - z) < float(job.get("half", 1.8)) + 4.5:
			return false
	if _portals_root != null:
		for p in _portals_root.get_children():
			if is_instance_valid(p) and p is Node3D and p.get("lane") != null and int(p.lane) == lane \
					and absf((p as Node3D).global_position.z - z) < 6.0:
				return false
	return true


func _on_ug_portal_approaching(kind: int) -> void:
	# Banner + sting when the hole is in frame — not when it spawns 80 m out
	if kind != 3:
		return
	_banner_msg("DROPZONE")
	_audio_dropzone()
	_shots_meta_now()
	_shots_event("ug_enter")


func _on_underground_entered() -> void:
	_underground_active = true
	_underground_exit_spawned = false
	_underground_exit_warned = false
	_underground_timer = underground_stretch_seconds
	var preloaded: bool = _ug_pre_active
	_ug_entry_preloaded = preloaded
	_ug_entry_clock = 0.0
	_ug_first_obs_t = -1.0
	_ug_first_coin_t = -1.0
	var dm_ug := get_node_or_null("/root/DailyMissionsManager")
	if dm_ug and dm_ug.has_method("on_run_visited_underground"):
		dm_ug.on_run_visited_underground()
	if not preloaded:
		_ug_visit_coin_base = _ug_coins_spawned
		_ug_pattern_i = 0
	_ug_coin_cd = 0.0
	if not preloaded:
		_ug_visit_full_logged = false
	_ug_audit_hits = 0
	_ug_audit_checks = 0
	# Hide street mesh so jump camera never looks through the road slab
	if _road and _road.has_method("set_street_layer_visible"):
		_road.set_street_layer_visible(false)
	if preloaded:
		_ug_pre_release()
	else:
		# No hole was seen coming (resume / odd entry): the old build-at-drop path.
		_spawn_underground_reward_pack()
		# Two lines inside the zone the entry gates occupy (first seconds), then timed
		# waves from obstacle_spawn_z. Coins never appear closer than this.
		_spawn_ug_visit_wave(-40.0)
		_spawn_ug_visit_wave(-62.0)
	_ug_coin_cd = _ug_next_coin_gap()
	_audio_drop_underground()
	_banner_msg("DROPZONE")
	_analytics_event("underground_enter", {})
	_shots_meta_now()
	_shots_event("ug_enter")
	if _qa_god:
		_qa_saw_alt = true
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] underground start — max ", underground_stretch_seconds, "s")
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] UG drain=0")
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] UG batteries spawned=%d UG coins spawned=%d" % [_ug_batteries_spawned, _ug_coins_spawned])


func _on_underground_exited() -> void:
	_underground_active = false
	_underground_timer = 0.0
	_underground_exit_spawned = true
	if _road and _road.has_method("set_street_layer_visible"):
		_road.set_street_layer_visible(true)
	_audio_exit_underground()
	_analytics_event("underground_exit", {})
	_shots_meta_now()
	_shots_event("ug_exit")
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] underground exit")
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] UG drain=0")
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] UG visit coins spawned=%d target=%d" % [_ug_visit_have(), UG_VISIT_COIN_TARGET])
		Log.p("[UGAudit] coin-in-obstacle hits=%d checks=%d" % [_ug_audit_hits, _ug_audit_checks])
		Log.p("[UGPreload] visit summary first_obstacle=%.2fs first_coin=%.2fs (-1 = none reached) preloaded=%s coins=%d" % [
			_ug_first_obs_t, _ug_first_coin_t, str(_ug_entry_preloaded), _ug_visit_have()])
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] UG batteries spawned=%d UG coins spawned=%d" % [_ug_batteries_spawned, _ug_coins_spawned])


func _spawn_underground_reward_pack() -> void:
	_spawn_src = "spawn_underground_reward_pack"
	if _coins_root == null or _scene_coin == null:
		return
	# Obstacles only (unchanged). Visit gold is _tick_ug_visit_coins, value 2.
	# Near LOW / HIGH / FULL, staggered Z — never three-lane walls
	_spawn_obstacle_at(0, -1, _ug_typed_scene(0), -16.0)
	_spawn_obstacle_at(2, -1, _ug_typed_scene(1), -26.0)
	_spawn_obstacle_at(0, -1, _ug_typed_scene(2), -38.0)
	_spawn_obstacle_at(2, -1, _ug_typed_scene(0), -50.0)
	if _is_hardcore:
		_spawn_obstacle_at(0, -1, _ug_typed_scene(1), -58.0)
	# Far pack so the rest of the 15 s stay filled until auto-surface
	_spawn_obstacle_at(0, -1, _ug_typed_scene(0), obstacle_spawn_z)
	_spawn_obstacle_at(2, -1, _ug_typed_scene(1), obstacle_spawn_z - 10.0)
	_spawn_obstacle_at(1, -1, _ug_typed_scene(2), obstacle_spawn_z - 22.0)


# ---------------------------------------------------------------------------
# Fas 56: UG preload. The obstacles and gold of a UG visit are built while the player is on the
# street and the drop hole is approaching, then held (paused, not scrolling) until the drop lands.
# The first obstacle / disc is placed UG_FIRST_HIT_S x speed ahead, so it reaches the player about
# 2.5 s after the drop. Steps are spread over frames and share HEAVY_SPAWN_CAP.
# ---------------------------------------------------------------------------
const UG_FIRST_HIT_S: float = 2.5
var _ug_pre_active: bool = false
var _ug_pre_portal: Node = null
var _ug_pre_plan: Array = []
var _ug_pre_building: bool = false
var _ug_cur_hold: bool = false
var _ug_pre_scan_t: float = 0.0
var _ug_pre_t: float = 0.0
var _ug_pre_frames: int = 0
var _ug_entry_clock: float = -1.0
var _ug_first_obs_t: float = -1.0
var _ug_first_coin_t: float = -1.0
var _ug_entry_preloaded: bool = false


func _ug_pre_reset() -> void:
	_ug_pre_active = false
	_ug_pre_portal = null
	_ug_pre_plan.clear()
	_ug_pre_building = false
	_ug_cur_hold = false
	_ug_pre_scan_t = 0.0
	_ug_entry_clock = -1.0


func _tick_ug_preload(delta: float) -> void:
	if _boot_hold or _player == null or _portals_root == null:
		return
	if _underground_active:
		_ug_track_first_hits(delta)
		return
	if _ug_pre_active:
		_ug_pre_t += delta
		if _ug_pre_should_cancel():
			_ug_pre_cancel()
			return
		_ug_pre_step()
		return
	_ug_pre_scan_t -= delta
	if _ug_pre_scan_t > 0.0:
		return
	_ug_pre_scan_t = 0.2
	if _player_floor() != 0:
		return
	if OS.is_debug_build() and _cli_flag("--qa-ug-nopreload"):
		return # QA only: the 0.2.11 build-at-drop path, for before/after timing
	for p in _portals_root.get_children():
		if not is_instance_valid(p) or not (p is Node3D) or p.has_meta("ug_pre"):
			continue
		if p.get("portal_kind") == null or int(p.get("portal_kind")) != 3:
			continue
		var pz: float = (p as Node3D).global_position.z
		if pz < -130.0 or pz > -6.0:
			continue
		p.set_meta("ug_pre", true)
		_ug_pre_begin(p)
		return


func _ug_pre_begin(portal: Node) -> void:
	var spd: float = maxf(world_speed, 8.0)
	var d0: float = maxf(UG_FIRST_HIT_S * spd, 24.0)
	var shift: float = d0 - 16.0 # the old entry pack started 16 m ahead
	_ug_pre_portal = portal
	_ug_pre_active = true
	_ug_pre_t = 0.0
	_ug_pre_frames = 0
	_ug_pre_plan.clear()
	_ug_visit_coin_base = _ug_coins_spawned
	_ug_pattern_i = 0
	_ug_visit_full_logged = false
	var near: Array = [[0, 0, 16.0], [2, 1, 26.0], [0, 2, 38.0], [2, 0, 50.0]]
	if _is_hardcore:
		near.append([0, 1, 58.0])
	var last_near: float = 0.0
	for o in near:
		last_near = float(o[2]) + shift
		_ug_pre_plan.append({"t": "obs", "lane": int(o[0]), "i": int(o[1]), "z": -last_near})
	var far: float = maxf(absf(obstacle_spawn_z), last_near + 14.0)
	_ug_pre_plan.append({"t": "obs", "lane": 0, "i": 0, "z": -far})
	_ug_pre_plan.append({"t": "obs", "lane": 2, "i": 1, "z": -(far + 10.0)})
	_ug_pre_plan.append({"t": "obs", "lane": 1, "i": 2, "z": -(far + 22.0)})
	_ug_pre_plan.append({"t": "wave", "z": -(d0 + 1.0)})
	_ug_pre_plan.append({"t": "wave", "z": -(d0 + 24.0)})
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[UGPreload] begin hole_z=%.1f speed=%.1f first_item_z=%.1f steps=%d" % [
			(portal as Node3D).global_position.z, spd, -d0, _ug_pre_plan.size()])


func _ug_pre_step() -> void:
	if _ug_pre_plan.is_empty():
		return
	var st: Dictionary = _ug_pre_plan[0]
	if str(st["t"]) == "obs":
		if not _heavy_budget_ok(1):
			return
		_ug_pre_plan.pop_front()
		_ug_pre_building = true
		_spawn_obstacle_at(int(st["lane"]), -1, _ug_typed_scene(int(st["i"])), float(st["z"]))
		_ug_pre_building = false
	else:
		_ug_pre_plan.pop_front()
		_ug_pre_building = true
		_spawn_ug_visit_wave(float(st["z"]))
		_ug_pre_building = false
	_ug_pre_frames += 1


func _ug_pre_should_cancel() -> bool:
	if _player.get("is_changing_floor") == true or _player_floor() == -1:
		return false
	if _ug_pre_portal == null or not is_instance_valid(_ug_pre_portal):
		return true
	return (_ug_pre_portal as Node3D).global_position.z > 14.0


func _ug_pre_held_nodes() -> Array:
	var out: Array = []
	for root in [_obstacles_root, _coins_root]:
		if root == null:
			continue
		for child in root.get_children():
			if is_instance_valid(child) and child.has_meta("ug_hold"):
				out.append(child)
	return out


func _ug_pre_unhold_jobs() -> void:
	for i in _pending_spawns.size():
		var job: Dictionary = _pending_spawns[i]
		if job.has("ug_hold"):
			job.erase("ug_hold")
			_pending_spawns[i] = job


## Hole passed without a drop: the held content must not stay in the world.
func _ug_pre_cancel() -> void:
	var dropped: int = 0
	var keep: Array[Dictionary] = []
	for job in _pending_spawns:
		if job.has("ug_hold"):
			dropped += 1
		else:
			keep.append(job)
	_pending_spawns = keep
	for n in _ug_pre_held_nodes():
		n.remove_meta("ug_hold")
		if n.has_method("set_paused"):
			n.set_paused(false)
		(n as Node3D).global_position.z = 30.0 # behind the player: its own despawn recycles it
		dropped += 1
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[UGPreload] cancelled (no drop), removed=%d" % dropped)
	_ug_pre_reset()


## Drop landed: held content starts scrolling; steps that are still unbuilt are built now.
func _ug_pre_release() -> void:
	_ug_pre_unhold_jobs()
	var released: int = 0
	for n in _ug_pre_held_nodes():
		n.remove_meta("ug_hold")
		if n.has_method("set_paused"):
			n.set_paused(_world_paused)
		released += 1
	var left: int = _ug_pre_plan.size()
	while not _ug_pre_plan.is_empty():
		var st: Dictionary = _ug_pre_plan.pop_front()
		if str(st["t"]) == "obs":
			_spawn_obstacle_at(int(st["lane"]), -1, _ug_typed_scene(int(st["i"])), float(st["z"]))
		else:
			_spawn_ug_visit_wave(float(st["z"]))
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[UGPreload] release at drop: held_nodes=%d pending_jobs=%d unbuilt_steps=%d built_over=%d frames, %.2fs before the drop" % [
			released, _pending_spawns.size(), left, _ug_pre_frames, _ug_pre_t])
	_ug_pre_active = false
	_ug_pre_portal = null


## Debug builds only: time from UG entry until the first obstacle / disc reaches the player.
func _ug_track_first_hits(delta: float) -> void:
	if not OS.is_debug_build() or OS.get_cmdline_user_args().has("--perf") or _ug_entry_clock < 0.0:
		return
	_ug_entry_clock += delta
	if _ug_first_obs_t < 0.0 and _obstacles_root != null:
		for child in _obstacles_root.get_children():
			if not is_instance_valid(child) or not (child is Node3D) or child.is_in_group("sky_platforms"):
				continue
			if child.get("lane") == null or child.get("floor_level") == null or int(child.get("floor_level")) != -1:
				continue
			if child.get("_active") == false:
				continue
			if (child as Node3D).global_position.z + _obstacle_instance_half_z(child) >= 0.0:
				_ug_first_obs_t = _ug_entry_clock
				Log.p("[UGPreload] first obstacle reached the player t=%.2fs speed=%.1f target=%.1fs preloaded=%s" % [
					_ug_first_obs_t, world_speed, UG_FIRST_HIT_S, str(_ug_entry_preloaded)])
				break
	if _ug_first_coin_t < 0.0 and _coins_root != null:
		for child in _coins_root.get_children():
			if not is_instance_valid(child) or not (child is Node3D) or child.get("floor_level") == null:
				continue
			if int(child.get("floor_level")) != -1 or child.get("_active") == false:
				continue
			var cz: float = (child as Node3D).global_position.z
			if cz >= -0.85 and cz <= 3.0:
				_ug_first_coin_t = _ug_entry_clock
				Log.p("[UGPreload] first coin reached the player t=%.2fs speed=%.1f target=%.1fs preloaded=%s" % [
					_ug_first_coin_t, world_speed, UG_FIRST_HIT_S, str(_ug_entry_preloaded)])
				break


func _ug_visit_have() -> int:
	return maxi(_ug_coins_spawned - _ug_visit_coin_base, 0)


## Metres of track still runnable before auto-surface. Coins past this are not catchable.
func _ug_travel_left() -> float:
	var spd := maxf(world_speed, 8.0)
	# Preload runs on the street: the visit has not started, so the whole stretch is ahead.
	var left_t: float = _underground_timer if _underground_active else underground_stretch_seconds
	return spd * maxf(left_t - 0.45, 0.55)


## UG gold is decided at the obstacle spawn distance, so it scrolls in from the
## same far zone as the gates and is visible long before the player reaches it.
func _ug_coin_lead() -> float:
	return absf(obstacle_spawn_z)


func _ug_lane_switch_gap() -> float:
	# Longer than Player3D.lane_change_duration (0.11 s) so the next lane's coin is reachable.
	return maxf(maxf(world_speed, 8.0) * 0.28, 3.2)


func _ug_next_coin_gap() -> float:
	var remain_n := UG_VISIT_COIN_TARGET - _ug_visit_have()
	if remain_n <= 0:
		return 10.0
	# Coins start at obstacle_spawn_z, so only waves decided while the player can still
	# reach them (travel time to that Z) count. Seeds at entry cover the first seconds.
	var reach_t := _ug_coin_lead() / maxf(world_speed, 8.0)
	var remain_t := maxf(_underground_timer - 0.45 - reach_t, 0.35)
	var waves := maxi(int(ceil(float(remain_n) / 3.0)), 1)
	return clampf(remain_t / float(waves), 0.32, 1.45)


## Debug builds only (not --perf): counts live UG gold that sits inside an obstacle.
var _ug_audit_t: float = 0.0
var _ug_audit_hits: int = 0
var _ug_audit_checks: int = 0


func _ug_overlap_audit(delta: float) -> void:
	if not OS.is_debug_build() or OS.get_cmdline_user_args().has("--perf") or _coins_root == null:
		return
	_ug_audit_t -= delta
	if _ug_audit_t > 0.0:
		return
	_ug_audit_t = 0.2
	for child in _coins_root.get_children():
		if not is_instance_valid(child) or not (child is Node3D) or child.get("lane") == null:
			continue
		var gold := false
		if child.has_method("is_gold_coin"):
			gold = bool(child.is_gold_coin())
		elif "pickup_kind" in child:
			gold = str(child.pickup_kind) == "coin"
		if not gold:
			continue
		_ug_audit_checks += 1
		if _ug_obstacle_overlaps(int(child.lane), (child as Node3D).global_position.z, 0.0):
			_ug_audit_hits += 1


func _tick_ug_visit_coins(delta: float) -> void:
	if not _underground_active:
		return
	_ug_overlap_audit(delta)
	if _ug_visit_have() >= UG_VISIT_COIN_TARGET:
		return
	if _underground_timer <= 0.45:
		return
	_ug_coin_cd -= delta
	if _ug_coin_cd > 0.0:
		return
	_spawn_ug_visit_wave()
	_ug_coin_cd = _ug_next_coin_gap()


## Lines, lane arcs, and one jump arc. Spread across the 15 s, not one burst.
## Each disc joins HEAVY_SPAWN_CAP (max 2/frame) and keeps its decided Z while queued.
func _spawn_ug_visit_wave(z0_in: float = 0.0) -> void:
	_spawn_src = "spawn_ug_visit_wave"
	if _coins_root == null or _scene_coin == null:
		return
	if _ug_visit_have() >= UG_VISIT_COIN_TARGET:
		return
	var prefer := 1
	if _player != null and "lane" in _player:
		prefer = clampi(int(_player.lane), 0, 2)
	var z0 := z0_in if z0_in < 0.0 else -_ug_coin_lead()
	var remain := UG_VISIT_COIN_TARGET - _ug_visit_have()
	var kind := _ug_pattern_i % 4
	_ug_pattern_i += 1
	match kind:
		1:
			_spawn_ug_cross_arc(prefer, z0, mini(5, remain))
		2:
			var before := _ug_visit_have()
			_spawn_ug_jump_arc(prefer, z0)
			if _ug_visit_have() == before:
				_spawn_ug_line(prefer, z0, mini(4, UG_VISIT_COIN_TARGET - _ug_visit_have()))
		_:
			var lane := prefer if kind == 0 else (prefer + 1) % 3
			_spawn_ug_line(lane, z0, mini(4, remain))


func _spawn_ug_line(prefer: int, z0: float, count: int) -> void:
	var z := z0
	var placed := 0
	var guard := 0
	while placed < count and guard < count + 8:
		guard += 1
		if _ug_visit_have() >= UG_VISIT_COIN_TARGET:
			return
		if _place_ug_run_coin(prefer, z):
			placed += 1
		z -= 1.4


func _spawn_ug_cross_arc(prefer: int, z0: float, count: int) -> void:
	var dir := 1 if prefer < 2 else -1
	if (_ug_pattern_i % 2) == 0 and prefer > 0:
		dir = -1
	var lane := prefer
	var z := z0
	var switch_gap := _ug_lane_switch_gap()
	for i in count:
		if _ug_visit_have() >= UG_VISIT_COIN_TARGET:
			return
		if i > 0:
			var next := lane
			if i % 2 == 0:
				next = clampi(lane + dir, 0, 2)
			var step := 1.4 if next == lane else switch_gap
			z -= step
			lane = next
		_place_ug_run_coin(lane, z)


func _spawn_ug_jump_arc(prefer: int, z0: float) -> void:
	var y_run := _pickup_y_for_floor(-1)
	var lane := _pick_reachable_pickup_lane(z0, y_run, -1, prefer)
	if lane < 0:
		lane = prefer
	var span := maxf(world_speed, 8.0) * _jump_air_time(1.0)
	# Run, jump peak, run — same heights as _spawn_coin_line_jump_arc, one lane.
	_try_ug_coin(lane, z0, false)
	_try_ug_coin(lane, z0 - span * 0.5, true)
	_try_ug_coin(lane, z0 - span, false)


func _place_ug_run_coin(lane: int, z: float) -> bool:
	if _try_ug_coin(lane, z, false):
		return true
	var y := _pickup_y_for_floor(-1)
	var alt := _pick_reachable_pickup_lane(z, y, -1, (lane + 1) % 3)
	if alt < 0 or alt == lane:
		return false
	return _try_ug_coin(alt, z - _ug_lane_switch_gap(), false)


## One gold disc. Run height uses floor -1; peak uses the jump window. No lane swap here.
func _try_ug_coin(lane: int, z: float, peak: bool) -> bool:
	if _ug_visit_have() >= UG_VISIT_COIN_TARGET:
		return false
	if _coins_root == null or _scene_coin == null:
		return false
	var travel := _ug_travel_left()
	if z > -3.0 or z < -travel:
		return false
	lane = clampi(lane, 0, 2)
	var y := _pickup_y_for_floor(-1)
	if peak:
		y = _ug_floor_y() + 0.55 + _jump_peak_height(1.0)
	if _ug_gold_near(lane, z) or _pickup_blocked_by_obstacle(lane, z, y, -1):
		return false
	if _ug_obstacle_overlaps(lane, z, 0.7):
		return false
	var before := _ug_coins_spawned
	if peak:
		_spawn_one_coin_at_y(lane, z, y, UG_COIN_VALUE, 0, false, "coin")
	else:
		_spawn_one_coin(lane, z, -1, UG_COIN_VALUE, false, "coin")
	if _ug_coins_spawned <= before:
		return false
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[UGCoin] decided z=%.1f lane=%d obstacle_spawn_z=%.1f timer=%.1f n=%d" % [z, lane, obstacle_spawn_z, _underground_timer, _ug_visit_have()])
	if not _ug_visit_full_logged and _ug_visit_have() >= UG_VISIT_COIN_TARGET:
		_ug_visit_full_logged = true
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("[Game3D] UG visit coins full timer_left=%.2f spawned=%d" % [_underground_timer, _ug_visit_have()])
	return true


## True if a UG obstacle (or a queued FULL hull) covers this lane/Z, with margin.
func _ug_obstacle_overlaps(lane: int, z: float, margin: float = 0.7) -> bool:
	if _obstacles_root != null:
		for child in _obstacles_root.get_children():
			if not is_instance_valid(child) or not (child is Node3D):
				continue
			if child.is_in_group("sky_platforms") or child.get("lane") == null:
				continue
			var cfl: int = int(child.get("floor_level")) if child.get("floor_level") != null else 0
			if cfl != -1 or int(child.lane) != lane:
				continue
			if absf((child as Node3D).global_position.z - z) <= _obstacle_instance_half_z(child) + margin:
				return true
	for job in _pending_spawns:
		if str(job.get("kind", "")) != "full" or int(job.get("floor", 0)) != -1:
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		if absf(float(job.get("z", 0.0)) - z) <= float(job.get("half", 0.55)) + margin:
			return true
	return false


## True per lane if UG gold (live or queued) sits within band of center_z.
## Obstacle clusters use it to leave a coin lane free instead of covering the coins.
func _ug_coin_lanes_near(center_z: float, band: float) -> Array[bool]:
	var near: Array[bool] = [false, false, false]
	if _coins_root != null:
		for child in _coins_root.get_children():
			if not is_instance_valid(child) or not (child is Node3D) or child.get("lane") == null:
				continue
			var gold := false
			if child.has_method("is_gold_coin"):
				gold = bool(child.is_gold_coin())
			elif "pickup_kind" in child:
				gold = str(child.pickup_kind) == "coin"
			if gold and absf((child as Node3D).global_position.z - center_z) <= band:
				near[clampi(int(child.lane), 0, 2)] = true
	for job in _pending_spawns:
		var jk := str(job.get("kind", ""))
		if (jk == "coin" or jk == "coin_y") and int(job.get("floor", 0)) == -1:
			if absf(float(job.get("z", 0.0)) - center_z) <= band:
				near[clampi(int(job.get("lane", 0)), 0, 2)] = true
	return near


func _ug_gold_near(lane: int, z: float) -> bool:
	if _coins_root == null:
		return false
	for child in _coins_root.get_children():
		if not is_instance_valid(child) or not (child is Node3D):
			continue
		if child.has_method("is_active") and not bool(child.is_active()):
			continue
		var other_gold := false
		if child.has_method("is_gold_coin"):
			other_gold = bool(child.is_gold_coin())
		elif "pickup_kind" in child:
			other_gold = str(child.pickup_kind) == "coin"
		if not other_gold:
			continue
		if child.get("lane") == null or int(child.lane) != lane:
			continue
		if absf((child as Node3D).global_position.z - z) <= 1.15:
			return true
	for job in _pending_spawns:
		var jk := str(job.get("kind", ""))
		if jk != "coin" and jk != "coin_y":
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		if absf(float(job.get("z", 0.0)) - z) <= 1.15:
			return true
	return false


func _ug_typed_scene(i: int) -> PackedScene:
	## Existing Obstacle3D types for UG (street colors): LOW / HIGH / FULL.
	match i % 3:
		0:
			return _scene_low if _scene_low else _scene_high
		1:
			return _scene_high
		_:
			return _scene_full if _scene_full else _scene_high


func _pick_ug_play_scene() -> PackedScene:
	## Play UG: roll LOW / HIGH / FULL (not HIGH-only). Same scenes as QA cycle.
	return _ug_typed_scene(randi())


func _ug_lanes_blocked_near(center_z: float, band: float = 5.5) -> Array[bool]:
	## True per lane if an UG obstacle already sits in this Z-band.
	var blocked: Array[bool] = [false, false, false]
	if _obstacles_root == null:
		return blocked
	for child in _obstacles_root.get_children():
		if not is_instance_valid(child) or not (child is Node3D):
			continue
		if child.is_in_group("sky_platforms"):
			continue
		if child.get("lane") == null:
			continue
		var cfl: int = int(child.get("floor_level")) if child.get("floor_level") != null else 0
		if cfl != -1:
			continue
		var lane: int = clampi(int(child.lane), 0, 2)
		var eh: float = _obstacle_instance_half_z(child)
		var ez: float = (child as Node3D).global_position.z
		if absf(ez - center_z) <= band + eh:
			blocked[lane] = true
	for job in _pending_spawns:
		if str(job.get("kind", "")) != "full":
			continue
		if int(job.get("floor", 0)) != -1:
			continue
		var lane_p: int = clampi(int(job.get("lane", 0)), 0, 2)
		var eh_p: float = float(job.get("half", 0.55))
		var ez_p: float = float(job.get("z", 0.0))
		if absf(ez_p - center_z) <= band + eh_p:
			blocked[lane_p] = true
	return blocked


func _spawn_underground_obstacle_cluster() -> void:
	_spawn_src = "spawn_underground_obstacle_cluster"
	## Underground: LOW/HIGH/FULL mix, one free lane (lane change / jump / roll). Jump is on.
	var z0: float = obstacle_spawn_z
	if _scene_high == null and _scene_low == null and _scene_full == null:
		return
	var already: Array[bool] = _ug_lanes_blocked_near(z0, 5.5)
	var open: Array[int] = []
	for L in range(3):
		if not already[L]:
			open.append(L)
	if open.is_empty():
		# This Z-band is full — do not seal the last path
		_spawn_obs_cd = maxf(_spawn_obs_cd, 0.55 if _is_hardcore else 0.75)
		return
	var free_lane: int = open[randi() % open.size()]
	# Gold just decided in this band keeps its lane: no gate is placed over it.
	var coin_near: Array[bool] = _ug_coin_lanes_near(z0, 12.0)
	var coin_open: Array[int] = []
	for L0 in open:
		if coin_near[L0]:
			coin_open.append(L0)
	if not coin_open.is_empty():
		free_lane = coin_open[randi() % coin_open.size()]
	# At most two lanes blocked, same Z-band with clear free path
	var slot: int = 0
	var used_full: bool = false
	var placed: int = 0
	for L in range(3):
		if L == free_lane or already[L] or coin_near[L]:
			continue
		var sc: PackedScene = _ug_typed_scene(slot) if _qa_god else _pick_ug_play_scene()
		slot += 1
		# Never two FULL walls on the same Z (soft-lock)
		if sc == _scene_full and used_full:
			sc = _scene_low if randf() < 0.55 else _scene_high
		if sc == _scene_full:
			used_full = true
		_spawn_obstacle_at(L, -1, sc, z0 - float(abs(L - free_lane)) * 0.4)
		placed += 1
	# Coins on the open path (Hardcore: longer line)
	if randf() < (0.70 if _is_hardcore else 0.55):
		var n: int = (3 + randi() % 2) if _is_hardcore else (2 + randi() % 2)
		_spawn_coin_line(free_lane, z0 - 1.2, n, 1.3, -1, 2)
	# Next wave further ahead (not stacked on the first); keep a free lane there too
	var z2: float = z0 - 14.0
	if placed > 0 and randf() < (0.72 if _is_hardcore else 0.55):
		var band2: Array[bool] = _ug_lanes_blocked_near(z2, 5.5)
		var open2: Array[int] = []
		for L2 in range(3):
			if not band2[L2]:
				open2.append(L2)
		if open2.size() >= 2:
			var mid: int = open2[0]
			for cand in open2:
				if cand != free_lane:
					mid = cand
					break
			var sc2: PackedScene = _ug_typed_scene(2) if _qa_god else _pick_ug_play_scene()
			if sc2 == _scene_full and used_full:
				sc2 = _scene_high if _scene_high else _scene_low
			if not _ug_coin_lanes_near(z2, 12.0)[mid]:
				_spawn_obstacle_at(mid, -1, sc2, z2)
	# Cluster cd is a floor; main loop applies UG density after this returns
	_spawn_obs_cd = maxf(_spawn_obs_cd, 0.55 if _is_hardcore else 0.75)


func _update_underground_env(delta: float) -> void:
	## Floor personality: fog/ambient shift by current floor (cyber identity)
	var env_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node == null or env_node.environment == null:
		return
	var env: Environment = env_node.environment
	var fl: int = _player_floor()
	var fog_col: Color
	var amb_col: Color
	var dens: float
	var amb_e: float
	match fl:
		-1: # Underground — dark red/purple, heavier fog
			fog_col = Color(0.38, 0.04, 0.16)
			amb_col = Color(0.55, 0.12, 0.32)
			dens = 0.02
			amb_e = 0.55
		2: # Sky — cool steel, not a cyan wash
			fog_col = Color(0.22, 0.28, 0.38)
			amb_col = Color(0.4, 0.46, 0.55)
			dens = 0.006
			amb_e = 0.68
		1: # Truck — warmer metallic
			fog_col = Color(0.45, 0.22, 0.35)
			amb_col = Color(0.65, 0.4, 0.55)
			dens = 0.01
			amb_e = 0.62
		_: # Street — cyan/magenta night
			fog_col = Color(0.35, 0.1, 0.45)
			amb_col = Color(0.55, 0.3, 0.75)
			dens = 0.01
			amb_e = 0.65
	if _is_hardcore and fl != -1:
		fog_col = fog_col.lerp(Color(0.3, 0.05, 0.08), 0.35)
		amb_col = amb_col.lerp(Color(0.5, 0.15, 0.2), 0.3)
	var k: float = 1.0 - exp(-2.2 * delta)
	env.fog_enabled = true
	env.fog_light_color = env.fog_light_color.lerp(fog_col, k)
	env.fog_density = lerpf(env.fog_density, dens, k)
	env.ambient_light_color = env.ambient_light_color.lerp(amb_col, k)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, amb_e, k)
	# PlayerKey is parked at street Y; UG is ~5.5 m down (omni range 8) so the
	# metallic runner reads as an unlit box. Follow + existing emission only.
	var ug_sil: bool = fl == -1
	if _player and str(_player.get("floor_transition_kind")) == "underground_drop":
		ug_sil = true
	var key := get_node_or_null("PlayerKey") as OmniLight3D
	if key:
		if ug_sil and _player:
			key.global_position = _player.global_position + Vector3(0.0, 2.4, 1.2)
			# Same energy as deep-night readability in _apply_theme_world_env
			key.light_energy = 2.4
		else:
			key.position = Vector3(0.0, 2.4, 1.2)
			var lvl: int = 1
			if _level_manager and "current_level" in _level_manager:
				lvl = int(_level_manager.current_level)
			key.light_energy = lerpf(1.8, 2.4, _level_darkness(lvl))
	if _player:
		var model: Node = _player.get_node_or_null("Visual/CyberRunnerModel")
		if model and model.has_method("set_emission_boost"):
			model.call("set_emission_boost", 0.9 if ug_sil else 0.4)
		elif model and "emission_boost" in model:
			model.set("emission_boost", 0.9 if ug_sil else 0.4)
		# Fas 60: UG-only soft shadow blob, faded with the same k as fog/ambient (no pop).
		if _player.has_method("update_ug_shadow_blob"):
			_player.update_ug_shadow_blob(fl == -1, k)


func _spawn_coin() -> void:
	_spawn_src = "spawn_coin"
	if _coins_root == null or _scene_coin == null or _in_level_break:
		return
	var fl: int = _pick_spawn_floor()
	if fl == -1:
		# Underground gold is the visit scheduler. Street/truck/sky below are unchanged.
		return
	# Street: 1–2 cells per tick so Casual L1 ~1 cell / 2–3 s
	var y_s: float = _pickup_y_for_floor(fl)
	var pattern: int = randi() % 6
	match pattern:
		0, 1, 2:
			var lane: int = _pick_reachable_pickup_lane(coin_spawn_z, y_s, fl)
			if lane < 0:
				return
			var count: int = 1 + randi() % 2 # 1–2
			_spawn_coin_line(lane, coin_spawn_z, count, 1.45, fl)
		3:
			# Jump-arc (run + peak + run after mid-band filter)
			var lane_j: int = _pick_reachable_pickup_lane(coin_spawn_z, y_s, fl)
			if lane_j < 0:
				return
			_spawn_coin_line_jump_arc(lane_j, coin_spawn_z, 3, fl, 1.0)
		4:
			# Soft curve across lanes
			var start: int = 0 if randf() < 0.5 else 2
			if _pickup_blocked_by_obstacle(start, coin_spawn_z, y_s, fl):
				start = _pick_reachable_pickup_lane(coin_spawn_z, y_s, fl)
			if start < 0:
				return
			var n: int = 2
			for i in range(n):
				var lane: int = start if i < n / 2 else 1
				_spawn_one_coin(lane, coin_spawn_z - float(i) * 1.4, fl)
		_:
			# Single short line (second lane rare)
			var a: int = _pick_reachable_pickup_lane(coin_spawn_z, y_s, fl)
			if a < 0:
				return
			_spawn_coin_line(a, coin_spawn_z, 2, 1.4, fl)
			if randf() < 0.10:
				var b: int = _pick_reachable_pickup_lane(coin_spawn_z - 0.8, y_s, fl, (a + 1) % 3)
				if b >= 0:
					_spawn_one_coin(b, coin_spawn_z - 0.8, fl)


func _spawn_gold_coin() -> void:
	_spawn_src = "spawn_gold_coin"
	if _coins_root == null or _scene_coin == null or _in_level_break:
		return
	var fl: int = _pick_spawn_floor()
	if fl == -1:
		return
	var z: float = gold_coin_spawn_z
	var y: float = _pickup_y_for_floor(fl)
	var value: int = 1
	var pattern: int = randi() % 4
	match pattern:
		0, 1:
			var lane: int = _pick_reachable_pickup_lane(z, y, fl)
			if lane < 0:
				return
			_spawn_coin_line(lane, z, 3 + randi() % 2, 1.5, fl, value, "coin")
		2:
			var lane_j: int = _pick_reachable_pickup_lane(z, y, fl)
			if lane_j < 0:
				return
			_spawn_coin_line_jump_arc(lane_j, z, 4, fl, 1.0, value, "coin")
		_:
			var a: int = _pick_reachable_pickup_lane(z, y, fl)
			if a < 0:
				return
			_spawn_coin_line(a, z, 4, 1.5, fl, value, "coin")


func _spawn_coin_line(lane: int, start_z: float, count: int, spacing: float, floor_lv: int, value: int = 1, kind: String = "battery") -> void:
	for i in range(count):
		var high: bool = kind != "coin" and (value >= 5 or (floor_lv == -1 and i % 4 == 0 and value >= 2))
		var v: int = 5 if high and value < 5 else value
		_spawn_one_coin(lane, start_z - float(i) * spacing, floor_lv, v, high and value >= 5, kind)


## Peak height for a jump with given force multiplier (matches Player3D gravity model).
func _jump_peak_height(force_mul: float = 1.0) -> float:
	var jf: float = 11.5 * maxf(force_mul, 0.5) # Player3D.jump_force
	var g_up: float = 34.0 * 0.9 # rise gravity scale
	return (jf * jf) / maxf(2.0 * g_up, 1.0)


## Full jump air time (seconds) for spacing arcs along the scroll axis.
func _jump_air_time(force_mul: float = 1.0) -> float:
	return clampf(2.0 * 11.5 * maxf(force_mul, 0.5) / 34.0, 0.45, 1.35)


## Coins only at run height and jump peak — skip the awkward mid-air band.
## force_mul: 1.0 normal jump · 1.35 truck ramp boost · 2.15 sky ramp (use sparingly).
func _spawn_coin_line_jump_arc(
	lane: int, start_z: float, count: int, floor_lv: int = 0,
	force_mul: float = 1.0, value: int = 1, kind: String = "battery"
) -> void:
	count = maxi(count, 3)
	var peak: float = _jump_peak_height(force_mul)
	var air: float = _jump_air_time(force_mul)
	var span: float = maxf(world_speed, 8.0) * air
	var spacing: float = span / float(maxi(count - 1, 1))
	var base_y: float = 0.0
	match floor_lv:
		-1:
			base_y = _ug_floor_y()
		1:
			base_y = 1.55
		2:
			base_y = 4.2
		_:
			base_y = 0.0
	var hover: float = 0.55
	for i in range(count):
		var u: float = 0.0 if count <= 1 else float(i) / float(count - 1)
		var h: float = 4.0 * peak * u * (1.0 - u)
		# Keep run-height ends + peak cluster. Drop mid-arc coins.
		var near_peak: bool = absf(u - 0.5) <= 0.14
		var near_run: bool = u <= 0.08 or u >= 0.92
		if not near_peak and not near_run:
			continue
		# Clamp to jump window (run hover or peak) — never float above the arc
		var y: float = base_y + hover + (peak if near_peak else 0.0)
		y = minf(y, base_y + hover + peak)
		_spawn_one_coin_at_y(lane, start_z - float(i) * spacing, y, value, 0, false, kind)


## Coins at custom heights (ramp rise / truck roof). y_start→y_end along the line.
func _spawn_coin_line_elevated(
	lane: int, start_z: float, count: int, spacing: float,
	y_start: float, y_end: float, value: int = 1, allow_mid: bool = false,
	kind: String = "battery"
) -> void:
	for i in range(count):
		var t: float = 0.0 if count <= 1 else float(i) / float(count - 1)
		var y: float = lerpf(y_start, y_end, t)
		_spawn_one_coin_at_y(lane, start_z - float(i) * spacing, y, value, 0, allow_mid, kind)


## Street → ramp rise → truck roof coin trail
func _spawn_coin_ramp_to_truck(lane: int, ramp_z: float, train_z: float) -> void:
	# Approach on street (run height) — short lead-in so the pad still reads as a reward
	_spawn_coin_line(lane, ramp_z + 4.0, 2, 1.15, 0)
	# Forced 1.35× boost: coins follow the jump parabola, then settle on the deck
	# (no street-height floaters under the truck; mid samples sit on the launch path)
	var peak: float = _jump_peak_height(1.35)
	var hover: float = 0.55
	var deck_y: float = 2.5
	var start_z: float = ramp_z + 1.6 # outside the pad footprint
	var end_z: float = train_z + 0.6
	var count: int = 4
	var step: float = (end_z - start_z) / float(maxi(count - 1, 1))
	if absf(step) < 0.95:
		step = -0.95 if step <= 0.0 else 0.95
	# Hull geometry (the caller passes ramp_z + 1 and the hull CENTER): the arc may only dip
	# below the deck while it is still in front of the hull, and it clears the pad box.
	var pad_z: float = ramp_z - 1.0
	var hull_half: float = maxf(ramp_z - 1.0 - train_z - _boost_pad_half_z() - 1.0, 2.0)
	var hull_front: float = train_z + hull_half
	for i in range(count):
		var u: float = 0.0 if count <= 1 else float(i) / float(count - 1)
		var cz: float = start_z + float(i) * step
		var y: float = minf(hover + 4.0 * peak * u * (1.0 - u), hover + peak)
		if cz < hull_front + 0.45:
			y = maxf(y, deck_y)
		elif absf(cz - pad_z) <= _boost_pad_half_z() + 0.6:
			y = maxf(y, 1.5)
		_spawn_one_coin_at_y(lane, cz, y, 1, 0, true)
	# Roof coins sit above the hyperloop deck
	_spawn_coin_line_elevated(
		lane, train_z - 0.7, 3, 1.1,
		2.5, 2.5
	)


## Sky ramp climb (1.52× onto glass) + packed coins on the first pads.
func _spawn_coins_sky_ramp(lane: int, ramp_z: float, first_plat_z: float) -> void:
	var climb_n: int = 6
	var climb_span: float = maxf(world_speed, 8.0) * _jump_air_time(1.52)
	_spawn_coin_line_elevated(
		lane, ramp_z - 3.2, climb_n, climb_span / float(maxi(climb_n - 1, 1)),
		0.55, 4.7, 1, true
	)
	var bridge_n: int = 6 + randi() % 2
	_spawn_coin_line_elevated(lane, first_plat_z - 0.5, bridge_n, 1.45, 4.75, 4.75)
	_spawn_coin_line_elevated(lane, first_plat_z - 1.1, 6, 1.45, 4.75, 4.75, 1, false, "coin")


## UNDER is gold coins only. Street, ramp, train, and sky batteries are unchanged.
func _skip_underground_battery(floor_lv: int, kind: String) -> bool:
	return floor_lv == -1 and kind != "coin"


func _spawn_one_coin(lane: int, spawn_z: float, floor_lv: int, value: int = 1, high_value: bool = false, kind: String = "battery") -> void:
	if _coins_root == null or _scene_coin == null:
		return
	if _skip_underground_battery(floor_lv, kind):
		return
	# Skip street-height coins inside FULL / jump coins on HIGH / sky coins with no pad
	if _pickup_blocked_by_obstacle(lane, spawn_z, _pickup_y_for_floor(floor_lv), floor_lv):
		return
	if _pickup_rival_occupies_slot(lane, spawn_z, kind):
		return
	if _pickup_crowded(lane, spawn_z, _pickup_y_for_floor(floor_lv)):
		return
	if kind != "coin":
		var job := {
			"kind": "battery",
			"lane": lane,
			"z": spawn_z,
			"floor": floor_lv,
			"value": value,
			"high": high_value,
			"pickup": kind,
			"speed": world_speed,
			"paused": _world_paused,
		}
		_count_battery_spawn(kind, floor_lv)
		_enqueue_or_build(job)
		return
	# Gold disc. UG lines are decided 8–15 m ahead and always wait for the cap
	# so the drop frame does not also build the whole wave.
	var coin_job := {
		"kind": "coin",
		"lane": lane,
		"z": spawn_z,
		"floor": floor_lv,
		"value": value,
		"pickup": kind,
		"speed": world_speed,
		"paused": _world_paused,
	}
	_count_battery_spawn(kind, floor_lv)
	if floor_lv == -1:
		_queue_coin_ahead(coin_job)
		return
	_enqueue_or_build(coin_job)


func _spawn_one_coin_at_y(lane: int, spawn_z: float, world_y: float, value: int = 1, chain_step: int = 0, allow_mid: bool = false, kind: String = "battery") -> void:
	if _coins_root == null or _scene_coin == null:
		return
	var floor_lv: int = _pickup_floor_from_y(world_y)
	if _skip_underground_battery(floor_lv, kind):
		return
	if chain_step <= 0 and not allow_mid and not _coin_height_ok(world_y):
		return
	# Ramp / jump-chain trails (allow_mid, chain_step) stay — they are the jump path
	if chain_step <= 0 and not allow_mid and _pickup_blocked_by_obstacle(lane, spawn_z, world_y, _pickup_floor_from_y(world_y)):
		return
	if _pickup_rival_occupies_slot(lane, spawn_z, kind):
		return
	if _pickup_crowded(lane, spawn_z, world_y):
		return
	if kind != "coin":
		var job_y := {
			"kind": "battery_y",
			"lane": lane,
			"z": spawn_z,
			"y": world_y,
			"value": value,
			"chain": chain_step,
			"pickup": kind,
			"floor": _pickup_floor_from_y(world_y),
			"speed": world_speed,
			"paused": _world_paused,
		}
		_count_battery_spawn(kind, int(job_y["floor"]))
		_enqueue_or_build(job_y)
		return
	var coin_y_job := {
		"kind": "coin_y",
		"lane": lane,
		"z": spawn_z,
		"y": world_y,
		"value": value,
		"chain": chain_step,
		"pickup": kind,
		"floor": floor_lv,
		"speed": world_speed,
		"paused": _world_paused,
	}
	_count_battery_spawn(kind, floor_lv)
	if floor_lv == -1:
		_queue_coin_ahead(coin_y_job)
		return
	_enqueue_or_build(coin_y_job)


func _count_battery_spawn(kind: String, floor_lv: int = 0) -> void:
	if kind == "coin":
		if floor_lv == -1:
			_ug_coins_spawned += 1
		return
	_batteries_spawned += 1
	if floor_lv == -1:
		_ug_batteries_spawned += 1


## Currently collectible battery pickups (not gold, not already collected/despawned).
func _live_battery_pickup_count() -> int:
	var n: int = 0
	var tree: SceneTree = get_tree()
	if tree == null:
		return 0
	for node in tree.get_nodes_in_group("batteries"):
		if not is_instance_valid(node):
			continue
		if node.get("_collected") == true:
			continue
		if node.get("_active") == false:
			continue
		n += 1
	return n


## Reachable Y windows (street/UG relative). Magnet must not be the path.
## Blocked: dead band 0.88–1.92 (awkward mid-jump) and floaters above jump that aren't sky.
## Kept: run/roll hover (≤0.88), jump peak / truck roof (1.92–2.90), sky glass (≥3.35).
func _coin_height_ok(world_y: float) -> bool:
	if world_y >= 3.35:
		return true
	var floor_y: float = _ug_floor_y() if world_y < -2.0 else 0.0
	var rel: float = world_y - floor_y
	if rel <= 0.88:
		return true
	if rel >= 1.92 and rel <= 2.90:
		return true
	return false


func _pickup_y_for_floor(floor_lv: int) -> float:
	# Matches Coin3D.setup: floor Y + hover 0.55
	var hover: float = 0.55
	match floor_lv:
		2:
			return 4.2 + hover
		1:
			return 2.45 + hover
		-1:
			return _ug_floor_y() + hover
		_:
			return 0.0 + hover


func _pickup_floor_from_y(world_y: float) -> int:
	if world_y < -2.0:
		return -1
	if world_y >= 3.35:
		return 2
	return 0


## True if this lane/Z/Y cannot be collected by run, roll, jump, or lane-change
## (magnet is not a substitute). Cases blocked:
## 1) Run-height pickup overlapping a FULL hull — no lane-change into the wall,
##    jump path is the roof (Y rel ≥ 2.15), not street coins inside the tube.
## 2) Jump-height pickup overlapping a HIGH — jump hits HIGH; roll stays on the ground.
## 3) Sky-height pickup with no glass/pad on that lane at Z — floating off the path.
## LOW never blocks (jump-over still collects). Roof coins on FULL stay.
func _pickup_blocked_by_obstacle(lane: int, spawn_z: float, world_y: float, floor_lv: int) -> bool:
	var floor_y: float = _ug_floor_y() if floor_lv == -1 or world_y < -2.0 else 0.0
	if world_y >= 3.35:
		if not _sky_pad_covers(lane, spawn_z, world_y):
			return true
		floor_y = 4.2 # glass: gates standing on it block like street ones
	if _obstacles_root == null:
		return false
	var rel: float = world_y - floor_y
	for child in _obstacles_root.get_children():
		if not is_instance_valid(child) or not (child is Node3D):
			continue
		if child.is_in_group("sky_platforms"):
			continue
		if child.get("lane") == null or int(child.lane) != lane:
			continue
		var cfl: int = int(child.get("floor_level")) if child.get("floor_level") != null else 0
		if cfl != floor_lv:
			continue
		var ot: int = int(child.get("obstacle_type")) if child.get("obstacle_type") != null else 0
		var eh: float = _obstacle_instance_half_z(child)
		var ez: float = (child as Node3D).global_position.z
		if absf(ez - spawn_z) > eh + 0.45:
			continue
		# FULL = 2: street/run coins inside the hull are unreachable
		if ot == 2 and rel < 2.15:
			return true
		# HIGH = 1: jump-height coins on a roll-under gate are unreachable
		if ot == 1 and rel > 0.88:
			return true
		# LOW = 0: no pickup inside the barrier itself (jump arcs sit before / above / after it)
		if ot == 0 and rel < 1.1:
			return true
	for job in _pending_spawns:
		if str(job.get("kind", "")) != "full":
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		if int(job.get("floor", 0)) != floor_lv:
			continue
		var ph: float = float(job.get("half", 0.55))
		var pz: float = float(job.get("z", 0.0))
		if absf(pz - spawn_z) > ph + 0.45:
			continue
		# Pending heavies are FULL only (ot == 2).
		if rel < 2.15:
			return true
	# Jump pads / ramps / holes: no run-height pickup inside their footprint
	if floor_lv == 0 and world_y < 1.4 and world_y > -1.0 and _portals_root != null:
		for p in _portals_root.get_children():
			if not is_instance_valid(p) or not (p is Node3D) or p.get("lane") == null or int(p.lane) != lane:
				continue
			if p.get("_active") == false:
				continue
			var phalf: float = float(p.boost_hit_half_z()) if p.has_method("boost_hit_half_z") else 1.7
			if absf((p as Node3D).global_position.z - spawn_z) <= phalf + 0.45:
				return true
		for pj in _pending_spawns:
			if str(pj.get("kind", "")) == "ramp" and int(pj.get("lane", -1)) == lane \
					and absf(float(pj.get("z", 0.0)) - spawn_z) <= _boost_pad_half_z() + 0.45:
				return true
	return false


## Same-kind duplicate guard: a pickup / power-up already sits at this lane, Z and height
## (live or still queued). Stops three spawners stacking pickups on the same truck roof.
func _pickup_crowded(lane: int, z: float, y: float, dz: float = 0.9, dy: float = 0.7) -> bool:
	for root in [_coins_root, _powerups_root]:
		if root == null:
			continue
		for child in root.get_children():
			if not is_instance_valid(child) or not (child is Node3D) or child.get("lane") == null:
				continue
			if int(child.lane) != lane or child.get("_active") == false:
				continue
			if child.has_method("is_active") and not bool(child.is_active()):
				continue
			var p: Vector3 = (child as Node3D).global_position
			if absf(p.z - z) < dz and absf(p.y - y) < dy:
				return true
	for job in _pending_spawns:
		var jk := str(job.get("kind", ""))
		if jk != "battery" and jk != "battery_y" and jk != "coin" and jk != "coin_y":
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		var jy: float = float(job["y"]) if job.has("y") else _pickup_y_for_floor(int(job.get("floor", 0)))
		if absf(float(job.get("z", 0.0)) - z) < dz and absf(jy - y) < dy:
			return true
	return false


## Pickups / power-ups (live or queued) that a new obstacle at center_z would swallow.
## ot: 0 LOW, 1 HIGH, 2 FULL. Roof pickups above a FULL are fine.
func _pickups_hit_obstacle(lane: int, floor_lv: int, center_z: float, half_z: float, ot: int) -> bool:
	var fy: float = _pickup_y_for_floor(floor_lv) - 0.55
	var lo: float = fy
	var hi: float = fy + 0.72
	if ot == 1:
		lo = fy + 0.88
		hi = fy + 2.0
	elif ot == 2:
		hi = fy + 1.8
	for root in [_coins_root, _powerups_root]:
		if root == null:
			continue
		for child in root.get_children():
			if not is_instance_valid(child) or not (child is Node3D) or child.get("lane") == null:
				continue
			if int(child.lane) != lane or child.get("_active") == false:
				continue
			if child.has_method("is_active") and not bool(child.is_active()):
				continue
			var p: Vector3 = (child as Node3D).global_position
			if absf(p.z - center_z) <= half_z + 0.45 and p.y + 0.4 > lo and p.y - 0.4 < hi:
				return true
	for job in _pending_spawns:
		var jk := str(job.get("kind", ""))
		if jk != "battery" and jk != "battery_y" and jk != "coin" and jk != "coin_y":
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		var jy: float = float(job["y"]) if job.has("y") else _pickup_y_for_floor(int(job.get("floor", 0)))
		if absf(float(job.get("z", 0.0)) - center_z) <= half_z + 0.45 and jy + 0.4 > lo and jy - 0.4 < hi:
			return true
	return false


## Run-height pickups (live or queued) inside [z_lo, z_hi] on this lane: a jump pad may not land on them.
func _ground_pickups_in(lane: int, z_lo: float, z_hi: float) -> bool:
	for root in [_coins_root, _powerups_root]:
		if root == null:
			continue
		for child in root.get_children():
			if not is_instance_valid(child) or not (child is Node3D) or child.get("lane") == null:
				continue
			if int(child.lane) != lane or child.get("_active") == false:
				continue
			if child.has_method("is_active") and not bool(child.is_active()):
				continue
			var p: Vector3 = (child as Node3D).global_position
			if p.z >= z_lo and p.z <= z_hi and p.y < 1.4 and p.y > -1.0:
				return true
	for job in _pending_spawns:
		var jk := str(job.get("kind", ""))
		if jk != "battery" and jk != "battery_y" and jk != "coin" and jk != "coin_y":
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		var jy: float = float(job["y"]) if job.has("y") else _pickup_y_for_floor(int(job.get("floor", 0)))
		var jz: float = float(job.get("z", 0.0))
		if jz >= z_lo and jz <= z_hi and jy < 1.4 and jy > -1.0:
			return true
	return false


## Nearby Z = half lane width (~1.0) clamped to one pickup slot (~1.4).
func _pickup_slot_z_near() -> float:
	var lanes := _lanes()
	var half_lane: float = 1.0
	if lanes.size() >= 2:
		half_lane = absf(lanes[1] - lanes[0]) * 0.5
	return clampf(half_lane, 1.0, 1.4)


## Gold coin vs battery: never share the same lane + nearby Z slot.
func _pickup_rival_occupies_slot(lane: int, spawn_z: float, kind: String) -> bool:
	if _coins_root == null:
		return false
	var want_gold: bool = kind == "coin"
	var z_near: float = _pickup_slot_z_near()
	for child in _coins_root.get_children():
		if not is_instance_valid(child) or not (child is Node3D):
			continue
		if child.has_method("is_active") and not bool(child.is_active()):
			continue
		var other_gold: bool = false
		if child.has_method("is_gold_coin"):
			other_gold = bool(child.is_gold_coin())
		elif "pickup_kind" in child:
			other_gold = str(child.pickup_kind) == "coin"
		if other_gold == want_gold:
			continue
		if child.get("lane") == null or int(child.lane) != lane:
			continue
		var oz: float = (child as Node3D).global_position.z
		if absf(oz - spawn_z) <= z_near:
			return true
	for job in _pending_spawns:
		var jk := str(job.get("kind", ""))
		if jk != "battery" and jk != "battery_y" and jk != "coin" and jk != "coin_y":
			continue
		var other_gold: bool = str(job.get("pickup", "battery")) == "coin" or jk == "coin" or jk == "coin_y"
		if other_gold == want_gold:
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		if absf(float(job.get("z", 0.0)) - spawn_z) <= z_near:
			return true
	return false


func _sky_pad_covers(lane: int, spawn_z: float, world_y: float) -> bool:
	if _obstacles_root == null:
		return false
	for child in _obstacles_root.get_children():
		if not is_instance_valid(child) or not (child is Node3D):
			continue
		if not child.is_in_group("sky_platforms"):
			continue
		if child.get("lane") == null or int(child.lane) != lane:
			continue
		var py: float = (child as Node3D).global_position.y
		if absf(py - world_y) > 1.7:
			continue
		var half: float = 2.5
		if child.get("platform_length") != null:
			half = maxf(float(child.platform_length) * 0.5, 1.0)
		if absf((child as Node3D).global_position.z - spawn_z) <= half + 1.2:
			return true
	for job in _pending_spawns:
		if str(job.get("kind", "")) != "sky":
			continue
		if int(job.get("lane", -1)) != lane:
			continue
		var py: float = float(job.get("y", 4.2))
		if py < -900.0:
			py = 4.2
		if absf(py - world_y) > 1.7:
			continue
		var plen: float = float(job.get("length", 5.0))
		var half_p: float = maxf(plen * 0.5, 1.0)
		if absf(float(job.get("z", 0.0)) - spawn_z) <= half_p + 1.2:
			return true
	return false


## Prefer `preferred` when it is open; otherwise snap to another reachable lane.
func _pick_reachable_pickup_lane(spawn_z: float, world_y: float, floor_lv: int, preferred: int = -1) -> int:
	var order: Array[int] = []
	if preferred >= 0 and preferred <= 2:
		order.append(preferred)
	var rest: Array[int] = [0, 1, 2]
	rest.shuffle()
	for L in rest:
		if L != preferred:
			order.append(L)
	for L in order:
		if not _pickup_blocked_by_obstacle(L, spawn_z, world_y, floor_lv):
			return L
	return -1


func _spawn_powerup() -> void:
	_spawn_src = "spawn_powerup"
	if _powerups_root == null or _in_level_break:
		return
	var scene: PackedScene = _pick_weighted([
		[_scene_magnet, weight_magnet], [_scene_shield, weight_shield],
		[_scene_double, weight_double], [_scene_life, weight_life],
	])
	if scene == null:
		return
	var fl: int = _pick_spawn_floor()
	var y_pu: float = _pickup_y_for_floor(fl)
	var lane: int = _pick_reachable_pickup_lane(powerup_spawn_z, y_pu, fl)
	if lane < 0 or _pickup_crowded(lane, powerup_spawn_z, y_pu, 1.6, 1.0):
		return
	var pu: Node = scene.instantiate()
	_powerups_root.add_child(pu)
	var lanes := _lanes()
	if "lane_positions" in pu:
		pu.lane_positions = lanes
	if pu.has_method("setup"):
		pu.setup(lane, powerup_spawn_z, world_speed, fl)
	if pu.has_signal("collected"):
		pu.collected.connect(_on_powerup_collected)


func _speedboost_interval() -> float:
	return speedboost_spawn_interval_hardcore if _is_hardcore else speedboost_spawn_interval


func _try_spawn_speedboost() -> bool:
	_spawn_src = "try_spawn_speedboost"
	if _powerups_root == null or _scene_speedboost == null or _in_level_break:
		return false
	if _powerups and _powerups.has_method("is_active") and _powerups.is_active(PowerUp.Type.SPEEDBOOST):
		return false
	var fl: int = _pick_spawn_floor()
	var y_pu: float = _pickup_y_for_floor(fl)
	var preferred: int = -1
	if _player and "lane" in _player:
		preferred = clampi(int(_player.lane), 0, 2)
	var lane: int = _pick_reachable_pickup_lane(powerup_spawn_z, y_pu, fl, preferred)
	if lane < 0 or _pickup_crowded(lane, powerup_spawn_z, y_pu, 1.6, 1.0):
		return false
	var job := {
		"kind": "boost",
		"lane": lane,
		"z": powerup_spawn_z,
		"floor": fl,
		"speed": world_speed,
		"paused": _world_paused,
	}
	_enqueue_or_build(job)
	return true


func _pick_weighted(pairs: Array) -> PackedScene:
	var options: Array[PackedScene] = []
	var weights: Array[float] = []
	for p in pairs:
		if p[0] != null:
			options.append(p[0] as PackedScene)
			weights.append(maxf(float(p[1]), 0.0))
	if options.is_empty():
		return null
	var total := 0.0
	for w in weights:
		total += w
	if total <= 0.0:
		return options[randi() % options.size()]
	var r := randf() * total
	var acc := 0.0
	for i in options.size():
		acc += weights[i]
		if r <= acc:
			return options[i]
	return options[options.size() - 1]


# ===========================================================================
# Collect
# ===========================================================================

func _on_coin_collected(amount: int, coin: Node = null) -> void:
	var kind: String = "battery"
	if coin != null and is_instance_valid(coin):
		if coin.has_method("is_gold_coin") and bool(coin.is_gold_coin()):
			kind = "coin"
		elif "pickup_kind" in coin:
			kind = str(coin.pickup_kind)
	var fl: int = _player_floor()
	var chain_step: int = 0
	if coin != null and is_instance_valid(coin) and "jump_chain_step" in coin:
		chain_step = int(coin.jump_chain_step)
	if chain_step > 0:
		_apply_jump_chain_hit(chain_step)
	if kind == "coin":
		_collect_gold_coin(amount, fl)
	else:
		_collect_battery_pickup(amount, fl)
	_score_pulse = 1.0
	if _player and _player.has_method("pulse_visor"):
		_player.pulse_visor()
	_coin_combo += 1
	_combo_timer = 1.5
	_audio_coin_combo(_coin_combo, amount >= 3 or fl == -1 or chain_step > 0, kind)
	if _coin_combo == 8 or _coin_combo == 15 or _coin_combo == 25:
		_banner_msg("SYNC x%d" % _coin_combo)
	if _player and _player.has_method("add_camera_shake"):
		_player.add_camera_shake(0.04)


func _collect_gold_coin(amount: int, fl: int) -> void:
	var mult := 1
	if _powerups and _powerups.has_method("get_coin_multiplier"):
		mult = int(_powerups.get_coin_multiplier())
	var floor_bonus: int = 0
	if fl == 1:
		floor_bonus = 1
	elif fl == -1:
		floor_bonus = maxi(amount, 1)
	var gained: int = (maxi(amount, 1) + _coin_pickup_bonus + floor_bonus) * mult
	_run_coins += gained
	_save_add_coins(gained)
	_ach_report_coins(gained)
	if _hud_kit != null:
		_hud_kit.coin(gained)
	_score = _score_now()
	_analytics_event("coin_collected", {"amount": gained, "run_total": _run_coins, "kind": "coin"})


func _collect_battery_pickup(amount: int, fl: int) -> void:
	var floor_bonus: int = 0
	if fl == 1:
		floor_bonus = 1
	elif fl == -1:
		floor_bonus = maxi(amount, 1)
	# Batteries keep score; they do not fill the shop wallet.
	_run_battery_score += (maxi(amount, 1) + floor_bonus) * score_per_coin
	_score = _score_now()
	var recharge: float = battery_recharge + _battery_charge_bonus
	var double_mul := 1.0
	if _powerups and _powerups.has_method("get_double_charge_multiplier"):
		double_mul = float(_powerups.get_double_charge_multiplier())
	# 2× on base + Charge Boost. SpeedBoost's multiplier stays the next line.
	recharge *= double_mul
	if _powerups and _powerups.has_method("get_battery_recharge_multiplier"):
		recharge *= float(_powerups.get_battery_recharge_multiplier())
	_recharge_battery_bank(recharge)
	if _hud_kit != null:
		_hud_kit.battery(recharge)
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		var shown: float = (battery_recharge + _battery_charge_bonus) * double_mul
		Log.p("[Game3D] battery pickup recharge=+%.1f%% double=%s applied=+%.1f" % [
			shown, "on" if double_mul > 1.0 else "off", recharge])
	_analytics_event("battery_collected", {"amount": amount, "battery": int(_battery), "recharge": recharge})


func _apply_jump_chain_hit(step: int) -> void:
	if _player and _player.has_method("apply_jump_chain_boost"):
		_player.apply_jump_chain_boost(2.6 + float(step) * 0.25)
	if step <= _jump_chain_hits:
		return
	if step == _jump_chain_hits + 1:
		_jump_chain_hits = step
	else:
		_jump_chain_hits = 1 if step == 1 else 0
	if _jump_chain_hits >= 4:
		_jump_chain_hits = 0
		_score += 80
		_banner_msg("CHAIN x4")
		_show_sync_hud("JUMP x4")
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("[Game3D] jump chain complete")
	elif _jump_chain_hits > 0:
		_show_sync_hud("JUMP x%d" % _jump_chain_hits)


func _on_powerup_collected(type: int, duration: float, _body: Node3D) -> void:
	if type == PowerUp.Type.EXTRA_LIFE:
		_run_used_any_extra_life = true
	if type == PowerUp.Type.SPEEDBOOST or type == 5:
		_spawn_boost_cd = _speedboost_interval()
		_show_sync_hud("BOOST")
		_banner_msg("BOOST")
	if type == PowerUp.Type.DOUBLE_COINS or type == 2:
		_banner_msg("2× BOOST")
		_notify_game_shot("double_buff")
	if _powerups and _powerups.has_method("activate"):
		_powerups.activate(type, duration)
	_ach_report_powerup(type)
	var dm_pu := get_node_or_null("/root/DailyMissionsManager")
	if dm_pu and dm_pu.has_method("on_run_powerup_used"):
		dm_pu.on_run_powerup_used()
	if _hud_kit != null:
		_hud_kit.power(type)
	# type_name is static on PowerUp — never call has_method on the class (parse error kills whole Game3D)
	var tname: String = PowerUp.type_name(type as PowerUp.Type)
	_analytics_event("powerup_used", {"type": type, "type_name": tname})
	_audio_powerup(type)


func _on_powerup_started(_type: int, _remaining: float) -> void:
	pass


func _on_powerup_ended(type: int) -> void:
	if type == PowerUp.Type.SPEEDBOOST or type == 5:
		_audio_speedboost_end()


func _on_extra_life_used(_remaining: int) -> void:
	_run_used_any_extra_life = true
	_ads_note_revive()
	_analytics_revive("extra_life_powerup")
	# Empty-bank kill() can consume a life — restore a slice so we don't re-die next frame.
	_battery = maxf(_battery, battery_survive_fill)
	_battery_empty_triggered = false
	# Slow world while stumble plays (~1.35s), then ramp back to current level speed
	start_stumble_recovery(1.35)
	# Clear the barrier we just hit so we don't stay stuck inside it
	_clear_imminent_hazards(0.55)


func _on_ramp_used() -> void:
	_audio_ramp()
	_analytics_event("ramp_up", {})
	if _qa_god:
		# Hold lane through take_ramp_up so wander does not step off the roof.
		_qa_floor_lock_t = maxf(_qa_floor_lock_t, 3.5)


func _on_hole_fallen() -> void:
	_analytics_event("hole_down", {})


# ===========================================================================
# Death / ads / restart
# ===========================================================================

func _wire_death_screen() -> void:
	_wire_ad_fullscreen()
	if _death_screen == null:
		return
	_death_screen.hide_screen()
	if _death_screen.has_method("set_menu_enabled"):
		_death_screen.set_menu_enabled(true)
	if _death_screen.has_signal("play_again_pressed") and not _death_screen.play_again_pressed.is_connected(_on_play_again):
		_death_screen.play_again_pressed.connect(_on_play_again)
	if _death_screen.has_signal("menu_pressed") and not _death_screen.menu_pressed.is_connected(_on_menu_pressed):
		_death_screen.menu_pressed.connect(_on_menu_pressed)
	if _death_screen.has_signal("shop_pressed") and not _death_screen.shop_pressed.is_connected(_on_open_shop):
		_death_screen.shop_pressed.connect(_on_open_shop)
	if _death_screen.has_signal("skins_pressed") and not _death_screen.skins_pressed.is_connected(_on_open_skins):
		_death_screen.skins_pressed.connect(_on_open_skins)
	if _death_screen.has_signal("reward_extra_life_requested") and not _death_screen.reward_extra_life_requested.is_connected(_on_reward_extra_life):
		_death_screen.reward_extra_life_requested.connect(_on_reward_extra_life)
	if _death_screen.has_signal("reward_double_coins_requested") and not _death_screen.reward_double_coins_requested.is_connected(_on_reward_double_coins):
		_death_screen.reward_double_coins_requested.connect(_on_reward_double_coins)


func _wire_level_complete() -> void:
	if _level_complete == null:
		return
	_level_complete.hide_screen()
	if _level_complete.has_signal("continue_pressed") and not _level_complete.continue_pressed.is_connected(_on_level_continue):
		_level_complete.continue_pressed.connect(_on_level_continue)
	if _level_complete.has_signal("shop_pressed") and not _level_complete.shop_pressed.is_connected(_on_open_shop):
		_level_complete.shop_pressed.connect(_on_open_shop)
	if _level_complete.has_signal("skins_pressed") and not _level_complete.skins_pressed.is_connected(_on_open_skins):
		_level_complete.skins_pressed.connect(_on_open_skins)
	if _level_complete.has_signal("menu_pressed") and not _level_complete.menu_pressed.is_connected(_on_menu_pressed):
		_level_complete.menu_pressed.connect(_on_menu_pressed)


func _wire_shops() -> void:
	if _upgrade_shop:
		if _upgrade_shop.has_method("hide_shop"):
			_upgrade_shop.hide_shop()
		if _upgrade_shop.has_signal("purchase_made") and not _upgrade_shop.purchase_made.is_connected(_on_upgrade_purchased):
			_upgrade_shop.purchase_made.connect(_on_upgrade_purchased)
		if _upgrade_shop.has_signal("skins_pressed") and not _upgrade_shop.skins_pressed.is_connected(_on_open_skins):
			_upgrade_shop.skins_pressed.connect(_on_open_skins)
	if _skin_select:
		if _skin_select.has_method("hide_select"):
			_skin_select.hide_select()
		if _skin_select.has_signal("skin_changed") and not _skin_select.skin_changed.is_connected(_on_skin_changed):
			_skin_select.skin_changed.connect(_on_skin_changed)


func _on_player_dying() -> void:
	# Freeze world while death animation plays at full speed
	if _is_game_over or _is_dying:
		return
	_is_dying = true
	_recovery_t = 0.0
	_cancel_ramp()
	_in_level_break = false
	Engine.time_scale = 1.0
	_death_slowmo = 0.0
	if _player and _player.has_method("add_camera_shake"):
		_player.add_camera_shake(0.4)
	if _level_manager and _level_manager.has_method("stop_run"):
		_level_manager.stop_run()
	_pause_world(true)
	# Remove nearby hazards so death pose isn't inside a barrier
	_clear_imminent_hazards(0.9)
	# Keep player animating; freeze everything else (no new obstacles)
	if _player:
		_player.process_mode = Node.PROCESS_MODE_ALWAYS
		_player.controls_locked = true
		if _player.has_method("_pin_to_floor"):
			_player.call("_pin_to_floor")
	if _powerups and _powerups.has_method("clear_all"):
		_powerups.clear_all()
	if _hint:
		_hint.visible = false
	_hide_sync_hud()
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] dying — world frozen for death anim")


func _on_player_died() -> void:
	if _is_game_over:
		return
	_is_dying = false
	_is_game_over = true
	_cancel_ramp()
	_in_level_break = false
	_score = _score_now()
	Engine.time_scale = 1.0
	_death_slowmo = 0.0
	_shots_event("death")
	_shots_set_run(false)

	if _level_manager and _level_manager.has_method("stop_run"):
		_level_manager.stop_run()
	_pause_world(true)

	var records: Dictionary = _save_submit_score(_score)
	var is_record: bool = (
		bool(records.get("raw", false))
		or bool(records.get("session", false))
		or bool(records.get("absolute", false))
		or bool(records.get("hardcore", false))
	)
	_pending_death_is_record = is_record

	_ach_report_death()
	_ach_report_run_end(_score, _distance)
	var dm_cause := _pending_death_cause if _pending_death_cause != "" else "unknown"
	_analytics_death(records)
	_analytics_run_end()
	_pending_death_cause = ""
	var dm_end := get_node_or_null("/root/DailyMissionsManager")
	if dm_end and dm_end.has_method("on_run_ended"):
		var dm_lvl: int = int(_level_manager.current_level) if (_level_manager and "current_level" in _level_manager) else 1
		var dm_run_coins: int = maxi(_run_coins - _run_rewarded_bonus_coins, 0)
		dm_end.on_run_ended({"distance": int(_distance), "run_coins": dm_run_coins, "level": dm_lvl, "floor_level": _player_floor(), "cause": dm_cause})

	if _hint:
		_hint.visible = false

	# Game Over UI only after death animation (player delayed `died` signal).
	# Interstitial is no longer shown on death (plan section 2: only at retry/menu).
	_ads_run_finished()
	_show_death_ui()


func _show_death_ui() -> void:
	Engine.time_scale = 1.0
	_death_slowmo = 0.0
	# Per-death: a prior video continue this run must not freeze DeathScreen buttons.
	_ad_continue_used = false
	if _death_screen and _death_screen.has_method("set_hardcore_mode"):
		_death_screen.set_hardcore_mode(_is_hardcore)
	if _death_screen and _death_screen.has_method("show_results"):
		_death_screen.show_results(
			_score, _run_coins, _distance * 10.0,
			_bank_total(), _highscore_best(), _pending_death_is_record
		)
	if _death_screen and _death_screen.has_method("set_extra_stats"):
		_death_screen.set_extra_stats(
			"Max spd %.0f · Close %d · Train %.0fs · Tip: jump trains!" % [
				_max_speed_reached, _near_miss_count, _upper_time_total
			]
		)
	if _pending_death_is_record:
		if _level_banner and _level_banner.has_method("show_message"):
			_level_banner.show_message("NEW BEST")
		if _player and _player.has_method("play_victory_pose"):
			_player.play_victory_pose()
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] death score=", _score, " coins=", _run_coins, " battery=", int(_battery))


func _on_play_again() -> void:
	if _ads_iv_busy:
		return
	_ads_iv_busy = true
	await _ads_maybe_interstitial()
	_ads_iv_busy = false
	_analytics_event("play_again", {})
	_start_run()


func _on_menu_pressed() -> void:
	if _ads_iv_busy:
		return
	_ads_iv_busy = true
	await _ads_maybe_interstitial()
	_ads_iv_busy = false
	var qp := {"from": "game3d"}
	var an_q := get_node_or_null("/root/AnalyticsManager")
	if _retention_on() and an_q:
		var rk: String = str(an_q.get_current_run_key())
		if rk != "":
			qp["run_id"] = rk
		an_q.clear_current_run()
	_analytics_event("quit_to_menu", qp)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_menu_music"):
		am.play_menu_music()
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_open_shop() -> void:
	if _skin_select and _skin_select.has_method("is_open") and _skin_select.is_open():
		_skin_select.hide_select()
	if _upgrade_shop and _upgrade_shop.has_method("show_shop"):
		_upgrade_shop.show_shop()


func _on_open_skins() -> void:
	if _upgrade_shop and _upgrade_shop.has_method("is_open") and _upgrade_shop.is_open():
		_upgrade_shop.hide_shop()
	if _skin_select and _skin_select.has_method("show_select"):
		_skin_select.show_select()


func _on_upgrade_purchased(_id: String, _lvl: int) -> void:
	_apply_upgrades_from_save()


func _on_skin_changed(skin_id: String) -> void:
	if _player and _player.has_method("apply_skin"):
		_player.apply_skin(skin_id)


# --- AdManager glue (plan section 2) ---
func _ads_call_int(method: String) -> int:
	var am := get_node_or_null("/root/AdManager")
	if am and am.has_method(method):
		return int(am.call(method))
	return 0


## Exactly once per run (AdManager guards by run id, K3).
func _ads_run_finished() -> void:
	var am := get_node_or_null("/root/AdManager")
	if am and am.has_method("on_run_finished"):
		am.on_run_finished(_ads_run_id)


## K1: every revive restarts the 180 s interstitial gap.
func _ads_note_revive() -> void:
	var am := get_node_or_null("/root/AdManager")
	if am and am.has_method("note_revive"):
		am.note_revive()


## Retry/menu: interstitial only if AdManager's rules allow it; never blocks otherwise.
func _ads_maybe_interstitial() -> void:
	var am := get_node_or_null("/root/AdManager")
	if am == null or not am.has_method("maybe_show_interstitial"):
		return
	_ads_run_finished()
	if am.maybe_show_interstitial():
		await am.interstitial_finished


func _wire_ad_fullscreen() -> void:
	var am := get_node_or_null("/root/AdManager")
	if am == null or not am.has_signal("fullscreen_started"):
		return
	if not am.fullscreen_started.is_connected(_on_ad_fullscreen_started):
		am.fullscreen_started.connect(_on_ad_fullscreen_started)
	if not am.fullscreen_finished.is_connected(_on_ad_fullscreen_finished):
		am.fullscreen_finished.connect(_on_ad_fullscreen_finished)


## Real fullscreen ad: pause the tree + mute Master; restore the previous state after.
func _on_ad_fullscreen_started(_format: StringName) -> void:
	if _ads_paused_by_ad:
		return
	_ads_paused_by_ad = true
	_ads_prev_paused = get_tree().paused
	var bus := AudioServer.get_bus_index("Master")
	_ads_prev_master_mute = AudioServer.is_bus_mute(bus)
	get_tree().paused = true
	AudioServer.set_bus_mute(bus, true)


func _on_ad_fullscreen_finished(_format: StringName) -> void:
	if not _ads_paused_by_ad:
		return
	_ads_paused_by_ad = false
	get_tree().paused = _ads_prev_paused
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), _ads_prev_master_mute)


# --- Rewarded ads (mock AdManager) ---
func _on_reward_extra_life() -> void:
	# Hardcore: never revive via video
	if _is_hardcore:
		if _death_screen and _death_screen.has_method("set_reward_busy"):
			_death_screen.set_reward_busy(false)
		return
	var am := get_node_or_null("/root/AdManager")
	if am == null or not am.has_method("show_rewarded_extra_life"):
		if _death_screen and _death_screen.has_method("set_reward_busy"):
			_death_screen.set_reward_busy(false)
		return
	# Longer ads the more video continues used this run
	am.show_rewarded_extra_life(
		Callable(self, "_on_rewarded_life_earned"),
		Callable(self, "_on_rewarded_closed"),
		_video_continues_this_run
	)


func _on_reward_double_coins() -> void:
	var am := get_node_or_null("/root/AdManager")
	if am == null or not am.has_method("show_rewarded_double_coins"):
		if _death_screen and _death_screen.has_method("set_reward_busy"):
			_death_screen.set_reward_busy(false)
		return
	am.show_rewarded_double_coins(
		Callable(self, "_on_rewarded_coins_earned"),
		Callable(self, "_on_rewarded_closed")
	)


func _on_rewarded_life_earned(_t: String, _a: int) -> void:
	_ad_continue_used = true
	_run_used_any_extra_life = true
	_video_continues_this_run += 1
	if _death_screen and _death_screen.has_method("mark_extra_life_claimed"):
		_death_screen.mark_extra_life_claimed()
	_continue_after_rewarded()


func _on_rewarded_coins_earned(_t: String, _a: int) -> void:
	var bonus: int = _run_coins
	if bonus > 0:
		_save_add_coins(bonus)
		_run_coins += bonus
		_run_rewarded_bonus_coins += bonus
		_score = _score_now()
		var an_dc := get_node_or_null("/root/AnalyticsManager")
		if _retention_on() and an_dc:
			an_dc.log_double_coins_claimed(_run_coins, bonus, _bank_total())
	if _death_screen and _death_screen.has_method("mark_double_coins_claimed"):
		_death_screen.mark_double_coins_claimed(_run_coins, _bank_total())
	_update_hud()


func _on_rewarded_closed() -> void:
	# Extra-life already resumed the run — do not re-enable DeathScreen.
	if not _is_game_over:
		return
	if _death_screen and _death_screen.has_method("set_reward_busy"):
		_death_screen.set_reward_busy(false)


func _continue_after_rewarded() -> void:
	_is_game_over = false
	_is_dying = false
	_in_level_break = false
	_boot_hold = false
	_recovery_t = 0.0
	_post_revive_pressure_t = 0.0
	_battery = battery_start
	_battery_empty_triggered = false
	_battery_low_armed = true
	_cancel_ramp()
	Engine.time_scale = 1.0
	_death_slowmo = 0.0
	if _death_screen and _death_screen.has_method("hide_screen"):
		_death_screen.hide_screen()
	_shots_set_run(true)
	_shots_event("continue")
	# Wipe old clutter, then reseed with normal density (same feel as a regular stretch)
	var from_ug: bool = _resume_was_underground()
	_clear_world_pickups()
	# Same reset as play-again, plus brief invuln so continue is playable.
	_reset_player()
	# UG death + watch continue: always snap to Street (no half-UG geometry/env/Y).
	if from_ug:
		_force_surface_to_street()
	if _player:
		if _player.has_method("start_invulnerability"):
			_player.start_invulnerability(2.0)
		if "controls_locked" in _player:
			_player.controls_locked = false
	if _level_manager and _level_manager.has_method("resume_run"):
		_level_manager.resume_run()
		if _level_manager.has_method("get_current_speed"):
			world_speed = float(_level_manager.get_current_speed())
	_pause_world(false)
	_apply_world_speed()
	_spawn_continue_pack()
	# Keep run music at the same track + time (no restart from intro)
	var am_music := get_node_or_null("/root/AudioManager")
	if am_music:
		if am_music.has_method("resume_run_music"):
			am_music.resume_run_music()
		elif am_music.has_method("unduck_music"):
			am_music.unduck_music(0.4)
		# Re-assert stem for current level without seeking (set_game_music is idempotent)
		if am_music.has_method("set_game_music"):
			var lvl_c: int = 1
			if _level_manager and "current_level" in _level_manager:
				lvl_c = int(_level_manager.current_level)
			am_music.set_game_music(lvl_c, false)
	# Normal spawn rhythm — same as a fair mid-run, not a denser "pressure" mode
	_post_revive_pressure_t = 0.0
	_spawn_obs_cd = first_obstacle_delay
	_spawn_coin_cd = 0.9
	_spawn_pu_cd = 3.5
	_spawn_ramp_cd = first_ramp_delay
	_spawn_sequence_cd = first_ramp_delay + 5.0
	_spawn_sky_ramp_cd = maxf(first_sky_ramp_delay, 10.0)
	_analytics_event("ad_continue", {"video_n": _video_continues_this_run})
	_ads_note_revive()
	var dm_resume := get_node_or_null("/root/DailyMissionsManager")
	if dm_resume and dm_resume.has_method("on_run_resumed"):
		dm_resume.on_run_resumed()
	_pending_death_cause = ""
	var am_rv := get_node_or_null("/root/AdManager")
	var instant: bool = am_rv != null and am_rv.has_method("is_release_ui") and bool(am_rv.is_release_ui())
	_analytics_revive("instant_release" if instant else "rewarded_continue")
	var an_rv := get_node_or_null("/root/AnalyticsManager")
	if _retention_on() and an_rv:
		an_rv.log_run_start({"mode": "3d", "game_mode": _game_mode_name()}, str(an_rv.get_last_run_key()))
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] continue after ad — normal density reseed")


func _resume_was_underground() -> bool:
	if _underground_active:
		return true
	if _player == null:
		return false
	if "floor_level" in _player and int(_player.floor_level) == -1:
		return true
	var kind: String = str(_player.get("floor_transition_kind"))
	return kind.begins_with("underground")


func _clear_underground_world_flags() -> void:
	_underground_active = false
	_underground_timer = 0.0
	_underground_exit_spawned = false
	_underground_exit_warned = false
	if _road and _road.has_method("set_street_layer_visible"):
		_road.set_street_layer_visible(true)


## Watch/ad continue from UG: snap world+env+Y to Street (do not keep a half-UG run).
func _force_surface_to_street() -> void:
	_clear_underground_world_flags()
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("set_underground"):
		am.set_underground(false)
	if _player:
		if "floor_level" in _player:
			_player.floor_level = 0
		if "is_changing_floor" in _player:
			_player.is_changing_floor = false
		if "floor_transition_kind" in _player:
			_player.floor_transition_kind = "none"
		if "_floor_y" in _player:
			var fy: float = float(_player.get("floor_y_lower")) if "floor_y_lower" in _player else 0.0
			_player._floor_y = fy
		if "collision_mask" in _player:
			_player.collision_mask = 4
		var mid_x: float = _player.global_position.x
		if "lane" in _player and "lane_positions" in _player and _player.lane_positions.size() > 0:
			var ln: int = clampi(int(_player.lane), 0, _player.lane_positions.size() - 1)
			mid_x = float(_player.lane_positions[ln])
			if "_lane_x" in _player:
				_player._lane_x = mid_x
		_player.global_position = Vector3(mid_x, 0.12, 0.0)
		if "velocity" in _player:
			_player.velocity = Vector3.ZERO
		if _player.has_method("_snap_camera_to_street"):
			_player.call("_snap_camera_to_street")
		if _player.has_method("_clear_portal_bursts"):
			_player.call("_clear_portal_bursts")
	_hide_sync_hud()
	# Reuse floor-personality helper with a large dt so fog/key light snap off UG.
	_update_underground_env(10.0)
	Log.p("[Game3D] continue force STREET — ug_active=", _underground_active,
		" floor=", _player_floor(), " exit_spawned=", _underground_exit_spawned,
		" exit_warned=", _underground_exit_warned, " street_layer=on")


## Fair reseed after video revive: readable stretch, normal spacing (not a dense wall).
func _spawn_continue_pack() -> void:
	_spawn_src = "spawn_continue_pack"
	# Short safe gap so invuln matters, then same density as intro / normal track
	_spawn_coin_line(1, -8.0, 5, 1.4, 0)
	_spawn_coin_line(0, -10.5, 4, 1.4, 0, 1, "coin")
	_spawn_obstacle_at(0, 0, _scene_low, -18.0)
	_spawn_obstacle_at(2, 0, _scene_high, -26.0)
	_spawn_coin_line(1, -24.0, 5, 1.35, 0)
	_spawn_obstacle_at(1, 0, _scene_low if randf() < 0.55 else _scene_high, -34.0)
	_spawn_coin_line(0, -38.0, 4, 1.4, 0)
	# One truck + ramp route (optional, not a wall)
	if _scene_full:
		_spawn_obstacle_at(2, 0, _scene_full, -48.0)
		_spawn_coin_line_elevated(2, -47.0, 4, 1.25, 2.5, 2.5)
	if _scene_ramp and _portals_root:
		_place_ramp(2, -52.0, 0)
		_ramps_spawned += 1
		_spawn_obstacle_at(2, 0, _scene_full if _scene_full else _scene_low, -48.0)
		_spawn_coin_ramp_to_truck(2, -52.0, -48.0)
	# Far horizon so the road is not empty after the near stretch
	_spawn_obstacle_at(0, 0, _scene_high if _scene_high else _scene_low, -68.0)
	_spawn_obstacle_at(1, 0, _scene_low, -74.0)
	_spawn_coin_line(1, -72.0, 6, 1.35, 0)
	_apply_world_speed()


# ===========================================================================
# Battery bank (run energy)
# ===========================================================================

func _battery_drain_rate() -> float:
	# UNDER pauses the bank. Street / train / sky keep the level formula.
	if _player_floor() == -1:
		return 0.0
	var level: int = 1
	if _level_manager and "current_level" in _level_manager:
		level = int(_level_manager.current_level)
	return _battery_drain_rate_for_level(level)


func _battery_drain_rate_for_level(level: int) -> float:
	var base: float = battery_drain_hardcore if _is_hardcore else battery_drain_casual
	# Additive +5% of base per level after L1. L1=1.00×, L2=1.05×, L10=1.45×.
	# Shop upgrade is a separate multiplier (does not rewrite the per-level term).
	return base * (1.0 + battery_drain_per_level * float(maxi(level, 1) - 1)) * _battery_drain_upgrade_mul


func _update_battery_bank(delta: float) -> void:
	if _boot_hold or _is_game_over or _is_dying or _in_level_break:
		return
	# Floor UNDER: drain stays 0 (bank frozen). Empty-bank death stays off this floor.
	if _player_floor() == -1:
		return
	var drain: float = _battery_drain_rate()
	var drain_amt: float = drain * delta
	if _battery_bonus_buffer > 0.0:
		var used: float = minf(_battery_bonus_buffer, drain_amt)
		_battery_bonus_buffer -= used
		drain_amt -= used
	if drain_amt > 0.0:
		_battery = maxf(_battery - drain_amt, 0.0)
	if _battery <= 0.0:
		_battery = 0.0
		_trigger_battery_empty_death()


func _recharge_battery_bank(amount: float) -> void:
	if amount <= 0.0:
		return
	_battery = minf(_battery + amount, battery_max)
	if _battery > 0.0:
		_battery_empty_triggered = false
	if _battery > 30.0:
		_battery_low_armed = true


func _trigger_battery_empty_death() -> void:
	if _battery_empty_triggered:
		return
	if _is_game_over or _is_dying:
		return
	_battery_empty_triggered = true
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] battery empty — death path (same as obstacle hit)")
	_analytics_event("battery_empty", {"score": _score, "distance": int(_distance)})
	# QA god: hits do not kill; keep the empty bar visible for shots.
	if _qa_god:
		return
	if _player and _player.has_method("kill"):
		_pending_death_cause = "battery_empty"
		_player.kill()
	# Shield / extra life can eat kill() — restore a slice so we don't re-trigger every frame.
	if not _is_dying and not _is_game_over:
		_pending_death_cause = ""
		_battery = maxf(_battery, battery_survive_fill)
		_battery_empty_triggered = false


func _ensure_battery_hud() -> void:
	var ui := get_node_or_null("UI") as CanvasLayer
	if ui == null:
		return
	if _battery_label == null or not is_instance_valid(_battery_label):
		var lbl := Label.new()
		lbl.name = "BatteryLabel"
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.offset_left = 12.0
		lbl.offset_top = 34.0
		lbl.offset_right = 240.0
		lbl.offset_bottom = 54.0
		lbl.text = "BATTERY  100%"
		ui.add_child(lbl)
		_battery_label = lbl
	if _battery_bar == null or not is_instance_valid(_battery_bar):
		var bar := ProgressBar.new()
		bar.name = "BatteryBar"
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.offset_left = 12.0
		bar.offset_top = 52.0
		bar.offset_right = 188.0
		bar.offset_bottom = 64.0
		bar.min_value = 0.0
		bar.max_value = battery_max
		bar.value = battery_start
		bar.show_percentage = false
		ui.add_child(bar)
		_battery_bar = bar
	if _sync_label and _sync_label.offset_top < 68.0:
		var drop: float = 68.0 - _sync_label.offset_top
		_sync_label.offset_top += drop
		_sync_label.offset_bottom += drop
	Log.p("[Game3D] battery HUD ready — drain casual=", battery_drain_casual,
		" hardcore=", battery_drain_hardcore,
		" +", int(round(battery_drain_per_level * 100.0)), "% of base/level (additive)",
		" recharge=+", battery_recharge, " charge_boost step=+", battery_charge_boost_per_level)


func _update_battery_hud() -> void:
	var pct: int = int(round(_battery + _battery_bonus_buffer))
	if _battery_label:
		var battery_txt := "%d%%" % pct
		if battery_txt != _hud_battery_txt:
			_hud_battery_txt = battery_txt
			_battery_label.text = battery_txt
	if _hud_kit != null:
		_hud_kit.set_battery(_battery, battery_max)
	_maybe_battery_low_warn()


func _maybe_battery_low_warn() -> void:
	if _boot_hold or _is_game_over or _is_dying:
		return
	if _battery <= 20.0:
		if not _battery_low_armed:
			return
		_battery_low_armed = false
		var am := get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_battery_low_warn"):
			am.play_battery_low_warn()
	elif _battery > 30.0:
		_battery_low_armed = true


# ===========================================================================
# Mode / density / environments
# ===========================================================================

func _apply_mode_from_autoload() -> void:
	var gm := get_node_or_null("/root/GameMode")
	_is_hardcore = gm != null and gm.has_method("is_hardcore") and bool(gm.is_hardcore())
	# Defaults before upgrades layer on top
	var speed_base: float = base_world_speed
	var step: float = 1.2
	weight_life = _base_weight_life
	if _is_hardcore:
		speed_base = base_world_speed + 2.5
		step = 1.55
		weight_life = 0.06 # much rarer extra lives
		first_obstacle_delay = 0.85 # still fair open
		obstacle_spawn_interval = maxf(_base_obs_interval * 0.8, 1.05)
		ramp_spawn_interval = _base_ramp_interval * 1.35
		hole_spawn_interval = _base_hole_interval * 0.85
		first_ramp_delay = 3.2
		upper_floor_spawn_chance = 0.35
		# Tighter sequences + more required paths
		sequence_spawn_interval = _base_sequence_interval * 0.75
		sequence_chance = minf(_base_sequence_chance + 0.18, 0.7)
	else:
		first_obstacle_delay = 0.9
		obstacle_spawn_interval = _base_obs_interval
		ramp_spawn_interval = _base_ramp_interval * 0.85
		hole_spawn_interval = _base_hole_interval
		first_ramp_delay = 2.4
		upper_floor_spawn_chance = 0.42
		# Safer spacing, more optional routes
		sequence_spawn_interval = _base_sequence_interval * 1.1
		sequence_chance = _base_sequence_chance
	if _level_manager:
		if "base_speed" in _level_manager:
			_level_manager.base_speed = speed_base
		if "speed_step_per_level" in _level_manager:
			_level_manager.speed_step_per_level = step
		if _level_manager.has_method("set_hardcore"):
			_level_manager.set_hardcore(_is_hardcore)
	_apply_hardcore_visuals()
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] mode=", "hardcore" if _is_hardcore else "casual", " base=", speed_base)


func _apply_hardcore_visuals() -> void:
	var env_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node == null:
		return
	var env: Environment = env_node.environment
	if env == null:
		return
	if _is_hardcore:
		# izawZ: dark rainy red cyber
		env.background_color = Color(0.04, 0.03, 0.07)
		env.ambient_light_color = Color(0.45, 0.18, 0.28)
		env.ambient_light_energy = 0.48
		env.fog_enabled = true
		env.fog_light_color = Color(0.25, 0.06, 0.1)
		env.fog_density = 0.012
		env.glow_intensity = 0.45
		env.glow_bloom = 0.14
		var sun := get_node_or_null("Sun") as DirectionalLight3D
		if sun:
			sun.light_color = Color(1.0, 0.55, 0.6)
			sun.light_energy = 0.9
		var fill := get_node_or_null("FillLight") as DirectionalLight3D
		if fill:
			fill.light_color = Color(0.9, 0.2, 0.35)
			fill.light_energy = 0.55
	else:
		# Dense neon night — no empty blue void
		env.background_color = Color(0.05, 0.04, 0.1)
		env.ambient_light_color = Color(0.4, 0.48, 0.75)
		env.ambient_light_energy = 0.75
		env.fog_enabled = true
		env.fog_light_color = Color(0.22, 0.18, 0.38)
		env.fog_density = 0.008
		env.glow_intensity = 0.45
		env.glow_bloom = 0.14
		var sun2 := get_node_or_null("Sun") as DirectionalLight3D
		if sun2:
			sun2.light_color = Color(1.0, 0.95, 0.9)
			sun2.light_energy = 1.55
		var fill2 := get_node_or_null("FillLight") as DirectionalLight3D
		if fill2:
			fill2.light_color = Color(0.45, 0.75, 1.0)
			fill2.light_energy = 0.65


func _density_for_level(level: int) -> float:
	# L1 = 1.00 → L15 = 1.28 Casual / 1.38 Hardcore, then existing post-15 ceiling.
	var lvl: int = maxi(level, 1)
	var cap15: float = 1.38 if _is_hardcore else 1.28
	if lvl <= 15:
		return lerpf(1.0, cap15, float(lvl - 1) / 14.0)
	var over: int = lvl - 15
	var ramp: float = cap15 + float(over) * (0.055 if _is_hardcore else 0.04)
	return minf(ramp, 1.85 if _is_hardcore else 1.65)


func _full_shutdown_chance() -> float:
	# Intro stays generous; after that FULL chance tracks density (capped — always a free lane).
	if _in_retention_intro():
		return 0.16 if _is_hardcore else 0.0
	var base: float = 0.42 if _is_hardcore else 0.34
	return clampf(base * maxf(_density_scale, 0.5), 0.0, 0.62)


func _preview_spawn_cd(speed: float, dens: float, intro: bool) -> float:
	var min_gap: float = 0.55 if _is_hardcore else 0.7
	var cd: float = obstacle_spawn_interval * (12.0 / maxf(speed, 6.0)) / maxf(dens, 0.5)
	if intro:
		cd *= (1.25 if _is_hardcore else 1.55)
		min_gap = 1.05 if _is_hardcore else 1.5
	return maxf(cd, min_gap)


func _log_difficulty_curve(level: int) -> void:
	var spd: float = world_speed
	if _level_manager and _level_manager.has_method("get_speed_for_level"):
		spd = float(_level_manager.get_speed_for_level(level))
	var dens: float = _density_for_level(level)
	var intro: bool = level <= 1
	var full: float = 0.16 if _is_hardcore else 0.0
	if not intro:
		full = clampf((0.42 if _is_hardcore else 0.34) * dens, 0.0, 0.62)
	var cd: float = _preview_spawn_cd(spd, dens, intro)
	if not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] curve L", level,
		" speed=", "%.1f" % spd,
		" dens=", "%.2f" % dens,
		" full=", "%.2f" % full,
		" spawn_cd=", "%.2fs" % cd,
		" drain=", "%.3f" % _battery_drain_rate_for_level(level), "/s",
		" ", ("hardcore" if _is_hardcore else "casual"))
	if level == 1:
		_log_difficulty_curve_table()


func _log_difficulty_curve_table() -> void:
	Log.p("[Game3D] difficulty curve (", "hardcore" if _is_hardcore else "casual",
		") knobs increase L1->L15->elite; intro CD extra; min_gap keeps one path")
	for lvl in [1, 2, 5, 10, 15, 20]:
		var spd: float = world_speed
		if _level_manager and _level_manager.has_method("get_speed_for_level"):
			spd = float(_level_manager.get_speed_for_level(lvl))
		var dens: float = _density_for_level(lvl)
		var intro: bool = lvl <= 1
		var full: float = 0.16 if _is_hardcore else 0.0
		if not intro:
			full = clampf((0.42 if _is_hardcore else 0.34) * dens, 0.0, 0.62)
		var cd: float = _preview_spawn_cd(spd, dens, intro)
		Log.p("[Game3D] curve table L", lvl,
			" speed=", "%.1f" % spd,
			" dens=", "%.2f" % dens,
			" full=", "%.2f" % full,
			" spawn_cd=", "%.2fs" % cd,
			" drain=", "%.3f" % _battery_drain_rate_for_level(lvl), "/s")


func _update_post15_density(level: int) -> void:
	# Gradual density L1→L15 (was flat 1.0), then existing post-15 ceiling.
	_density_scale = _density_for_level(level)
	if level > 15:
		# Slightly fewer ramps at elite density so floors stay meaningful
		ramp_spawn_interval = (_base_ramp_interval * (1.45 if _is_hardcore else 0.9)) * (1.0 + (_density_scale - 1.0) * 0.25)
		hole_spawn_interval = (_base_hole_interval * (0.85 if _is_hardcore else 1.0)) * maxf(0.75, 1.15 - (_density_scale - 1.0) * 0.2)
	_log_difficulty_curve(level)


## 0 at L1 → 1 at L30+ (progression darkening).
func _level_darkness(level: int) -> float:
	return clampf(float(maxi(level, 1) - 1) / 29.0, 0.0, 1.0)


func _apply_environment_for_level(level: int) -> void:
	if _road == null:
		return
	var theme_id := "city"
	if _road.has_method("theme_for_level"):
		theme_id = str(_road.theme_for_level(level))
	var dark: float = _level_darkness(level)
	var theme_changed: bool = theme_id != _current_theme or level <= 1
	_current_theme = theme_id
	if _road.has_method("set_environment_theme"):
		_road.set_environment_theme(theme_id, _is_hardcore, dark)
	_apply_theme_world_env(theme_id, level)
	if theme_changed and level > 1:
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("[Game3D] env theme=", theme_id, " L", level, " dark=", "%.2f" % dark)


func _apply_theme_world_env(theme_id: String, level: int = 1) -> void:
	var dark: float = _level_darkness(level)
	var env_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node == null or env_node.environment == null:
		return
	var env: Environment = env_node.environment
	# Base palette by theme (late ids = darker bases)
	var bg: Color
	var amb: Color
	var fog: Color
	var dens: float
	var amb_e: float
	match theme_id:
		"tunnel", "ember":
			bg = Color(0.12, 0.1, 0.08)
			amb = Color(0.7, 0.5, 0.3)
			fog = Color(0.4, 0.28, 0.15)
			dens = 0.007
			amb_e = 0.7
		"cyber", "abyss":
			bg = Color(0.05, 0.06, 0.16)
			amb = Color(0.4, 0.35, 0.75)
			fog = Color(0.25, 0.2, 0.5)
			dens = 0.006
			amb_e = 0.65
		"void":
			bg = Color(0.04, 0.04, 0.1)
			amb = Color(0.3, 0.35, 0.55)
			fog = Color(0.2, 0.15, 0.35)
			dens = 0.008
			amb_e = 0.5
		_:
			bg = Color(0.1, 0.12, 0.28)
			amb = Color(0.45, 0.55, 0.85)
			fog = Color(0.35, 0.45, 0.7)
			dens = 0.004
			amb_e = 0.75
	if _is_hardcore:
		bg = bg.lerp(Color(0.04, 0.02, 0.05), 0.45)
		amb = amb.lerp(Color(0.5, 0.15, 0.22), 0.4)
		fog = fog.lerp(Color(0.3, 0.05, 0.1), 0.4)
		amb_e *= 0.85
	# Progressive night: near L30 the district is almost black
	var deep: Color = Color(0.015, 0.01, 0.02)
	env.background_color = bg.lerp(deep, dark * 0.92)
	env.ambient_light_color = amb.lerp(Color(0.12, 0.08, 0.14), dark * 0.85)
	env.fog_enabled = true
	env.fog_light_color = fog.lerp(Color(0.06, 0.03, 0.08), dark * 0.9)
	env.fog_density = lerpf(dens, dens + 0.02, dark)
	env.ambient_light_energy = lerpf(amb_e, 0.18, dark)
	# Mid-range FPS: bloom is the cheap post-process cap (neon emission still reads).
	env.glow_intensity = lerpf(0.48, 0.32, dark)
	env.glow_bloom = lerpf(0.14, 0.08, dark)
	# Dim key lights with level
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.light_energy = lerpf(1.55 if not _is_hardcore else 0.9, 0.28, dark)
		sun.light_color = sun.light_color.lerp(Color(0.55, 0.5, 0.65), dark * 0.6)
	var fill := get_node_or_null("FillLight") as DirectionalLight3D
	if fill:
		fill.light_energy = lerpf(0.75 if not _is_hardcore else 0.55, 0.12, dark)
	var rim := get_node_or_null("RimLight") as DirectionalLight3D
	if rim:
		rim.light_energy = lerpf(0.7, 0.15, dark)
	var key := get_node_or_null("PlayerKey") as OmniLight3D
	if key:
		# Character still readable in deep night
		key.light_energy = lerpf(1.8, 2.4, dark)


# ===========================================================================
# Meta: upgrades / skins / settings
# ===========================================================================

func _apply_upgrades_from_save() -> void:
	var sm := _save()
	var lv_speed := 0
	var lv_magnet := 0
	var lv_shield := 0
	var lv_coin := 0
	var lv_drain := 0
	var lv_charge := 0
	var lv_boost := 0
	if sm and sm.has_method("get_upgrade_level"):
		lv_speed = int(sm.get_upgrade_level("run_speed"))
		lv_magnet = int(sm.get_upgrade_level("magnet_duration"))
		lv_shield = int(sm.get_upgrade_level("shield_duration"))
		lv_coin = int(sm.get_upgrade_level("coin_value"))
		lv_drain = int(sm.get_upgrade_level("slower_battery_drain"))
		lv_charge = int(sm.get_upgrade_level("battery_charge_boost"))
		lv_boost = int(sm.get_upgrade_level("speedboost_duration"))

	# Recompute from mode base so mid-run shop purchases don't stack
	var mode_base: float = base_world_speed + (2.5 if _is_hardcore else 0.0)
	if _level_manager and "base_speed" in _level_manager:
		_level_manager.base_speed = mode_base + float(lv_speed) * 0.8

	if _powerups:
		if "default_magnet_duration" in _powerups:
			_powerups.default_magnet_duration = 8.0 + float(lv_magnet) * 1.5
		if "default_shield_duration" in _powerups:
			_powerups.default_shield_duration = 9.0 + float(lv_shield) * 1.5
		if "default_speedboost_duration" in _powerups:
			_powerups.default_speedboost_duration = 10.0 + float(lv_boost)

	_coin_pickup_bonus = lv_coin
	_battery_drain_upgrade_mul = maxf(1.0 - 0.04 * float(lv_drain), 0.70)
	_battery_charge_bonus = battery_charge_boost_per_level * float(lv_charge)
	Log.p("[Game3D] upgrades speed+", lv_speed, " magnet+", lv_magnet, " shield+", lv_shield,
		" coin+", lv_coin, " drain-", lv_drain, " charge+", lv_charge, " boost+", lv_boost)


func _apply_settings_from_save() -> void:
	var sm := _save()
	if sm and sm.has_method("apply_settings"):
		sm.apply_settings()
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("set_enabled") and sm and sm.has_method("is_sound_enabled"):
		am.set_enabled(bool(sm.is_sound_enabled()))


func _control_type() -> String:
	var sm := _save()
	if sm and sm.has_method("get_control_type"):
		return str(sm.get_control_type())
	return "swipe"


func _equipped_skin_id() -> String:
	var sm := _save()
	if sm and sm.has_method("get_equipped_skin"):
		return str(sm.get_equipped_skin())
	if sm and "equipped_skin" in sm:
		return str(sm.equipped_skin)
	return "default"


# ===========================================================================
# HUD
# ===========================================================================

func _apply_safe_area_hud() -> void:
	# Bottom hint/status stay inside the display insets; the top HUD is laid out by HudKit from the top inset.
	var ins: Vector4 = _SafeArea.insets(self)
	if OS.is_debug_build():
		for arg in OS.get_cmdline_user_args():
			if str(arg).begins_with("--qa-inset="):
				ins.y = maxf(ins.y, float(str(arg).substr(11)))
	_SafeArea.pad_controls([_hint, _status], ins)
	_build_hud_kit(ins.y)


func _build_hud_kit(top: float) -> void:
	var ui := get_node_or_null("UI") as CanvasLayer
	if ui == null or (_hud_kit != null and is_instance_valid(_hud_kit)):
		return
	var kit: Control = _HudKit.new()
	ui.add_child(kit)
	kit.setup(ui, {
		"score": _score_label, "battery": _battery_label, "coins": _coins_label,
		"level": _level_label, "sync": _sync_label, "bank": _bank_label, "powerup": _powerup_label,
	}, top, get_viewport().get_visible_rect().size.x)
	if _battery_bar:
		_battery_bar.visible = false
	_hud_kit = kit
	var dm_toast := get_node_or_null("/root/DailyMissionsManager")
	if dm_toast and dm_toast.has_signal("mission_toast_requested") and not dm_toast.mission_toast_requested.is_connected(_on_daily_mission_toast):
		dm_toast.mission_toast_requested.connect(_on_daily_mission_toast)


func _on_daily_mission_toast(text: String) -> void:
	if _hud_kit != null and _hud_kit.has_method("mission_toast"):
		_hud_kit.mission_toast(text)


func _style_premium_hud() -> void:
	# Clean hierarchy: score dominant, meta secondary
	if _score_label:
		_score_label.add_theme_font_size_override("font_size", 30)
		_score_label.add_theme_color_override("font_color", Color(0.55, 0.98, 1.0))
		_score_label.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.25, 0.95))
		_score_label.add_theme_constant_override("outline_size", 5)
	if _sync_label:
		_sync_label.add_theme_font_size_override("font_size", 22)
		_sync_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
		_sync_label.add_theme_color_override("font_outline_color", Color(0.15, 0.05, 0.35, 0.95))
		_sync_label.add_theme_constant_override("outline_size", 6)
	if _coins_label:
		_coins_label.visible = true
		_coins_label.add_theme_font_size_override("font_size", 20)
		_coins_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.28))
		_coins_label.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.02, 0.95))
		_coins_label.add_theme_constant_override("outline_size", 4)
	if _battery_label:
		_battery_label.add_theme_font_size_override("font_size", 16)
		_battery_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.78))
		_battery_label.add_theme_color_override("font_outline_color", Color(0.04, 0.12, 0.16, 0.95))
		_battery_label.add_theme_constant_override("outline_size", 4)
	if _bank_label:
		_bank_label.visible = false
	if _level_label:
		_level_label.add_theme_font_size_override("font_size", 16)
		_level_label.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0, 0.95))
	if _powerup_label:
		_powerup_label.add_theme_font_size_override("font_size", 18)
		_powerup_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.75))
	if _hint:
		_hint.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0, 0.9))
		_hint.add_theme_constant_override("outline_size", 3)


func _notify_game_shot(tag: String) -> void:
	var sc := get_node_or_null("/root/ScreenshotCapture")
	if sc and sc.has_method("is_enabled") and bool(sc.is_enabled()) and sc.has_method("notify_event"):
		sc.notify_event(tag)


func _update_hud() -> void:
	if _score_label:
		var combo_sfx := ""
		if _coin_combo >= 3:
			combo_sfx = " x%d" % _coin_combo
		var score_txt := "%d%s" % [int(_displayed_score), combo_sfx]
		if score_txt != _hud_score_txt:
			_hud_score_txt = score_txt
			_score_label.text = score_txt
		# Subtle pulse on score gains
		var sc: float = 1.0 + _score_pulse * 0.08
		if not is_equal_approx(sc, _hud_score_scale):
			_hud_score_scale = sc
			_score_label.scale = Vector2(sc, sc)
	_update_battery_hud()
	if _coins_label:
		_coins_label.visible = true
		var coins_txt := "%d" % _bank_total()
		if coins_txt != _hud_coins_txt:
			_hud_coins_txt = coins_txt
			_coins_label.text = coins_txt
	if _bank_label:
		_bank_label.visible = false
	var level_now := 1
	var progress := 0.0
	if _level_manager:
		if "current_level" in _level_manager:
			level_now = int(_level_manager.current_level)
		if _level_manager.has_method("get_level_progress"):
			progress = float(_level_manager.get_level_progress())
	if _level_label:
		var mode_tag := "HC" if _is_hardcore else "CAS"
		var level_txt := ""
		if _is_ramping:
			level_txt = "L%d RAMP" % level_now
		elif _in_level_break:
			level_txt = "L%d PAUSE" % level_now
		else:
			level_txt = "L%d %s" % [level_now, mode_tag]
		if level_txt != _hud_level_txt:
			_hud_level_txt = level_txt
			_level_label.text = level_txt
	if _hud_kit != null:
		_hud_kit.powerups = _powerups
		_hud_kit.set_level_progress(progress)
	if _status and _player:
		var lane_names := ["Left", "Center", "Right"]
		var lane: int = int(_player.get("lane")) if "lane" in _player else 1
		var fl: int = _player_floor()
		var floor_name := "▼ STREET"
		match fl:
			-1:
				floor_name = "◆ UNDER"
			1:
				floor_name = "▲ TRAIN"
			2:
				floor_name = "☁ SKY"
		var state := "run"
		if _is_game_over:
			state = "DEAD"
		elif _in_level_break:
			state = "BREAK"
		elif _is_ramping:
			state = "RAMP"
		elif _player.get("is_changing_floor"):
			state = "floor"
		elif _player.get("is_jumping"):
			state = "jump"
		elif _player.get("is_rolling"):
			state = "roll"
		var status_line := "L%d | %s | %s | %s | spd %.0f | %s" % [
			level_now, lane_names[clampi(lane, 0, 2)], floor_name, state, world_speed, _current_theme,
		]
		if _powerups and _powerups.has_method("is_active") and _powerups.is_active(PowerUp.Type.SPEEDBOOST):
			status_line += " | BOOST"
		if _qa_god:
			status_line += " | QA GOD"
			if not _is_game_over and not _is_dying:
				status_line += " | QA WANDER"
		if status_line != _hud_status_txt:
			_hud_status_txt = status_line
			_status.text = status_line
		# Keep screenshot meta fresh for auto captures
		if Engine.get_process_frames() % 30 == 0:
			_shots_meta_now()


## Fas 56: the magnet's range and pull follow the level (PowerUpController3D.magnet_scale()).
func _push_magnet_level(level: int) -> void:
	if _powerups == null or not _powerups.has_method("set_magnet_level"):
		return
	if OS.is_debug_build() and "magnet_legacy" in _powerups:
		_powerups.magnet_legacy = _cli_flag("--qa-magnet-legacy")
	_powerups.set_magnet_level(level)


## --qa --qa-magnet-test: every ~9 s on the street, 12 gold coins / batteries are put 2-7.5 m BEHIND the
## player, the magnet is switched on and the pickups that reach the player within 3 s are counted.
var _qa_mt_state: int = 0 # 0 idle, 1 wait build, 2 measuring
var _qa_mt_t: float = 6.0
var _qa_mt_set: Array = []
var _qa_mt_got: Array = [0, 0]
var _qa_mt_pre: Dictionary = {}
var _qa_mt_cycles: int = 0


func _qa_magnet_test_tick(delta: float) -> void:
	if not _qa_god or _powerups == null or _player == null or not _cli_flag("--qa-magnet-test"):
		return
	if _in_level_break or _boot_hold or _player_floor() != 0:
		return
	_qa_mt_t -= delta
	match _qa_mt_state:
		0:
			if _qa_mt_t > 0.0:
				return
			_qa_mt_pre.clear()
			for c in _coins_root.get_children():
				if c.has_method("is_active") and c.is_active():
					_qa_mt_pre[c.get_instance_id()] = true
			for i in 12:
				_spawn_one_coin(i % 3, -40.0 - 4.0 * float(i), 0, 1, false, "coin" if i % 2 == 0 else "battery")
			_qa_mt_state = 1
			_qa_mt_t = 0.5
		1:
			if _qa_mt_t > 0.0:
				return
			_qa_mt_set.clear()
			_qa_mt_got = [0, 0]
			var offs: Array = [2.0, 4.0, 6.0, 7.5]
			var idx: int = 0
			for c in _coins_root.get_children():
				if _qa_mt_pre.has(c.get_instance_id()) or not c.has_method("is_gold_coin") or not c.is_active():
					continue
				if c.global_position.y > 2.0:
					continue
				c.global_position.z = _player.global_position.z + float(offs[idx % 4])
				idx += 1
				var gold: bool = c.is_gold_coin()
				_qa_mt_set.append(c)
				c.collected.connect(func(_a: int) -> void: _qa_mt_got[0 if gold else 1] += 1, CONNECT_ONE_SHOT)
			var gold_n: int = 0
			for c in _qa_mt_set:
				if c.is_gold_coin():
					gold_n += 1
			_qa_mt_pre["gold"] = gold_n
			_qa_mt_pre["bat"] = _qa_mt_set.size() - gold_n
			if _powerups.has_method("activate"):
				_powerups.activate(PowerUp.Type.MAGNET, 8.0)
			_qa_mt_state = 2
			_qa_mt_t = 3.0
		2:
			if _qa_mt_t > 0.0:
				return
			var lv: int = int(_level_manager.current_level) if _level_manager and "current_level" in _level_manager else 1
			var sc: float = _powerups.magnet_scale() if _powerups.has_method("magnet_scale") else 1.0
			Log.p("[MagnetTest] level=", lv, " speed=", "%.1f" % world_speed, " scale=", "%.2f" % sc,
				" radius=", "%.1f" % (8.0 * sc), " pull=", "%.1f" % (18.0 * sc),
				" legacy=", _powerups.get("magnet_legacy"),
				" placed_behind=", _qa_mt_set.size(), " gold=", _qa_mt_got[0], "/", _qa_mt_pre.get("gold", 0),
				" battery=", _qa_mt_got[1], "/", _qa_mt_pre.get("bat", 0),
				" reached=", _qa_mt_got[0] + _qa_mt_got[1], "/", _qa_mt_set.size())
			# A pickup that is still alive near the player is a real miss. Pooled batteries that were
			# collected and re-issued far ahead are not.
			var missed: int = 0
			for c in _qa_mt_set:
				if is_instance_valid(c) and c.is_active() and absf(c.global_position.z - _player.global_position.z) < 20.0:
					missed += 1
					Log.p("[MagnetTest] MISSED ", "gold" if c.is_gold_coin() else "battery", " pos=", c.global_position,
						" player=", _player.global_position, " target=", c.magnet_target != null)
			Log.p("[MagnetTest] level=", lv, " legacy=", _powerups.get("magnet_legacy"), " still_behind_player=", missed)
			_qa_mt_cycles += 1
			_qa_mt_state = 0
			_qa_mt_t = 6.0


func _cli_wants_qa() -> bool:
	return _cli_flag("--qa") or _cli_flag("--god")


func _cli_flag(flag: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if str(arg).strip_edges().to_lower() == flag:
			return true
	return false


## --qa --qa-hud-demo: every 2.2 s a scripted pickup (coins, batteries, then each power-up) so the
## HUD toasts / slots appear in the screenshots. QA god only; changes nothing else.
var _qa_hd_t: float = 0.0
var _qa_hd_step: int = 0


func _qa_hud_demo_tick(delta: float) -> void:
	if not _qa_hud_demo or _hud_kit == null or _boot_hold or _powerups == null:
		return
	_qa_hd_t += delta
	if _qa_hd_t < 2.2:
		return
	_qa_hd_t = 0.0
	match _qa_hd_step % 8:
		0:
			_hud_kit.coin(1)
			_hud_kit.coin(2)
		1:
			_hud_kit.battery(1.25)
			_hud_kit.battery(1.25)
		2:
			_powerups.activate(PowerUp.Type.MAGNET, 12.0)
			_hud_kit.power(int(PowerUp.Type.MAGNET))
		3:
			_powerups.activate(PowerUp.Type.SHIELD, 12.0)
			_hud_kit.power(int(PowerUp.Type.SHIELD))
		4:
			_powerups.activate(PowerUp.Type.DOUBLE_COINS, 14.0)
			_hud_kit.power(int(PowerUp.Type.DOUBLE_COINS))
		5:
			_powerups.activate(PowerUp.Type.SPEEDBOOST, 16.0)
			_hud_kit.power(int(PowerUp.Type.SPEEDBOOST))
		6:
			_powerups.activate(PowerUp.Type.EXTRA_LIFE, 0.0)
			_hud_kit.power(int(PowerUp.Type.EXTRA_LIFE))
		7:
			_hud_kit.coin(5)
			_hud_kit.battery(2.5)
	_qa_hd_step += 1


## --qa --qa-hud-audit: projects every obstacle's mesh bounds to the screen and counts overlaps with the
## HUD zones (panel / sync line / toast column / power-up slots) every 0.25 s. Logs "[HudAudit]" lines.
var _qa_ha_t: float = 0.0
var _qa_ha_n: int = 0
var _qa_ha_zone_ticks: int = 0
var _qa_ha_log_t: float = 0.0
var _qa_ha_hits: Dictionary = {"panel": 0, "sync": 0, "toasts": 0, "slots": 0, "visible": 0}
var _qa_ha_maxrect: Dictionary = {}
var _qa_ha_seen: Dictionary = {}
var _qa_ha_mintop: float = 99999.0


func _qa_hud_audit_tick(delta: float) -> void:
	if not _qa_hud_audit or _hud_kit == null or _boot_hold or _obstacles_root == null:
		return
	_qa_ha_t += delta
	if _qa_ha_t < 0.25:
		return
	_qa_ha_t = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var zones: Dictionary = _hud_kit.zones()
	var vis: Array[Rect2] = _hud_kit.visible_rects()
	var obs_n: int = 0
	var min_top: float = 99999.0
	for child in _obstacles_root.get_children():
		var n3 := child as Node3D
		if n3 == null or not n3.visible or n3.global_position.z < -100.0 or n3.global_position.z > -3.0:
			continue
		# only obstacles on the floor the player is on (+-2.5 m); other floors are not 'in the way'
		if _player != null and absf(n3.global_position.y - _player.global_position.y) > 2.5:
			continue
		var r: Rect2 = _qa_screen_rect(n3, cam)
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		# only things on screen
		if r.end.y < 0.0 or r.position.y > 1280.0 or r.end.x < 0.0 or r.position.x > 720.0:
			continue
		obs_n += 1
		min_top = minf(min_top, r.position.y)
		_qa_ha_mintop = minf(_qa_ha_mintop, r.position.y)
		for k in ["panel", "sync", "toasts", "slots"]:
			if r.intersects(zones[k]):
				_qa_ha_hits[k] = int(_qa_ha_hits[k]) + 1
				var inter: Rect2 = r.intersection(zones[k])
				var key: String = "%s|%s" % [k, n3.name.rstrip("0123456789@")]
				if not _qa_ha_seen.has(key) and _qa_ha_seen.size() < 24:
					_qa_ha_seen[key] = true
					Log.p("[HudAudit] HIT ", k, " by ", n3.name, " scene=", n3.scene_file_path.get_file(), " rect=", r, " z=", snappedf(n3.global_position.z, 0.1), " y=", snappedf(n3.global_position.y, 0.1))
				_qa_ha_maxrect[k] = maxf(float(_qa_ha_maxrect.get(k, 0.0)), inter.get_area())
		for vr in vis:
			if r.intersects(vr):
				_qa_ha_hits["visible"] = int(_qa_ha_hits["visible"]) + 1
	_qa_ha_n += 1
	_qa_ha_log_t += 0.25
	if _qa_ha_log_t >= 2.0:
		_qa_ha_log_t = 0.0
		Log.p("[HudAudit] ticks=", _qa_ha_n, " obstacles_on_screen=", obs_n, " highest_obstacle_top_y=", int(min_top), " run_min_top_y=", int(_qa_ha_mintop),
			" hits(panel/sync/toasts/slots/visible)=", _qa_ha_hits["panel"], "/", _qa_ha_hits["sync"], "/",
			_qa_ha_hits["toasts"], "/", _qa_ha_hits["slots"], "/", _qa_ha_hits["visible"],
			" max_overlap_px2=", _qa_ha_maxrect, " zones=", zones, " vp=", get_viewport().get_visible_rect().size)


## Screen rect of the obstacle's FRONT face (the end nearest the camera = what the player has to read).
## Long blocks would otherwise report a rect that spans the whole road.
func _qa_screen_rect(n: Node3D, cam: Camera3D) -> Rect2:
	var pts: Array[Vector3] = []
	var zmax: float = -1.0e9
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		var mi := c as MeshInstance3D
		if mi != null and mi.is_visible_in_tree():
			var bb: AABB = mi.get_aabb()
			for k in 8:
				var wp: Vector3 = mi.global_transform * bb.get_endpoint(k)
				pts.append(wp)
				zmax = maxf(zmax, wp.z)
		for ch in c.get_children():
			stack.append(ch)
	var lo := Vector2(1.0e9, 1.0e9)
	var hi := Vector2(-1.0e9, -1.0e9)
	var any: bool = false
	for wp in pts:
		if wp.z < zmax - 0.6 or cam.is_position_behind(wp):
			continue
		var sp: Vector2 = cam.unproject_position(wp)
		lo = Vector2(minf(lo.x, sp.x), minf(lo.y, sp.y))
		hi = Vector2(maxf(hi.x, sp.x), maxf(hi.y, sp.y))
		any = true
	if not any:
		return Rect2()
	return Rect2(lo, hi - lo)


func _tick_selftest_hit(delta: float) -> void:
	if _boot_hold or _player == null or _obstacles_root == null:
		return
	if _selftest_t < 0.0:
		var obs := _scene_low.instantiate()
		_obstacles_root.add_child(obs)
		var lane := 1
		if "lane" in _player:
			lane = int(_player.lane)
		if obs.has_method("setup"):
			obs.setup(lane, 0.0, world_speed, 0)
		_selftest_t = 0.0
		return
	_selftest_t += delta
	var dead: bool = _player.get("is_dead") == true or _is_dying or _is_game_over
	if dead:
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("SELFTEST_HIT_OK")
		get_tree().quit(0)
		return
	if _selftest_t > 2.5:
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("SELFTEST_HIT_FAIL")
		get_tree().quit(1)


## --selftest-retention (debug only, no --qa, test save via SaveManager --selftest*): drives the 0.2.16
## retention events through the real code paths, then quits. Phases: failed + real upgrade buy ->
## LOW hit (obstacle death) -> DeathScreen extra life (revive) -> empty bank (battery death) ->
## DeathScreen double coins -> play again -> extra-life power-up eaten by LOW -> quit to menu mid-run.
## Hardcore (--hardcore): obstacle death, the revive button is a no-op, then quit.
func _tick_selftest_retention(delta: float) -> void:
	if _player == null or _sr_phase >= 99:
		return
	_sr_t += delta
	_sr_total += delta
	if _sr_total > 150.0:
		Log.p("SELFTEST_RETENTION_TIMEOUT phase=", _sr_phase)
		_sr_phase = 99
		get_tree().quit(1)
		return
	match _sr_phase:
		0:
			if _boot_hold:
				return
			_sr_buy_upgrade()
			_sr_next(1)
		1:
			if _sr_t > 1.0:
				_sr_spawn_low()
				_sr_next(2)
		2:
			if not _sr_death_open():
				_sr_t = 0.0
				return
			if _sr_t > 1.0:
				Log.p("[SelftestRet] death 1 -> reward_extra_life")
				_death_screen._on_reward_extra_life()
				_sr_next(9 if _is_hardcore else 3)
		3:
			if _is_game_over or _is_dying:
				_sr_t = 0.0
				return
			if _sr_t > 3.0:
				# Mirrors a banked pickup so DeathScreen offers double coins.
				_run_coins += 5
				_save_add_coins(5)
				_battery = 0.0
				Log.p("[SelftestRet] continued -> bank emptied")
				_sr_next(4)
		4:
			if not _sr_death_open():
				_sr_t = 0.0
				return
			if _sr_t > 1.0:
				Log.p("[SelftestRet] death 2 -> reward_double_coins")
				_death_screen._on_reward_double_coins()
				_sr_next(5)
		5:
			if _sr_t > 2.0:
				Log.p("[SelftestRet] play again")
				_death_screen._on_play_again()
				_sr_next(6)
		6:
			if _boot_hold or _is_game_over:
				_sr_t = 0.0
				return
			if _sr_t > 1.0:
				# Same handler a real pickup calls (logs powerup_used + activates).
				_on_powerup_collected(PowerUp.Type.EXTRA_LIFE, 0.0, null)
				_sr_next(7)
		7:
			if _sr_t > 1.0:
				_sr_spawn_low()
				_sr_next(8)
		8:
			if _sr_t > 3.0:
				Log.p("SELFTEST_RETENTION_DONE")
				_sr_quit_soon()
				# Deferred like a real button press: change_scene must not run mid-_process.
				_on_menu_pressed.call_deferred()
		9:
			if _sr_t > 2.0:
				Log.p("SELFTEST_RETENTION_DONE hardcore")
				_sr_quit_soon()


func _sr_next(phase: int) -> void:
	_sr_phase = phase
	_sr_t = 0.0


func _sr_quit_soon() -> void:
	_sr_phase = 99
	var tree := get_tree()
	tree.create_timer(2.5).timeout.connect(tree.quit.bind(0))


func _sr_death_open() -> bool:
	return _is_game_over and _death_screen != null and _death_screen.has_method("is_open") and _death_screen.is_open()


func _sr_spawn_low() -> void:
	if _obstacles_root == null:
		return
	var obs := _scene_low.instantiate()
	_obstacles_root.add_child(obs)
	var lane := 1
	if "lane" in _player:
		lane = int(_player.lane)
	if obs.has_method("setup"):
		obs.setup(lane, 0.0, world_speed, 0)


func _sr_buy_upgrade() -> void:
	var sm := _save()
	if sm == null or not sm.has_method("try_purchase_upgrade"):
		return
	var uid := "shield_duration"
	var lvl: int = int(sm.get_upgrade_level(uid))
	if UpgradeCatalog.is_maxed(uid, lvl):
		Log.p("[SelftestRet] ", uid, " maxed, no buy")
		return
	var cost: int = UpgradeCatalog.get_cost(uid, lvl)
	var bank: int = int(sm.get_total_coins())
	if bank < cost:
		var failed: bool = sm.try_purchase_upgrade(uid)
		Log.p("[SelftestRet] buy with bank ", bank, " < cost ", cost, " -> ", failed)
		sm.add_coins(cost - bank + 7)
	var ok: bool = sm.try_purchase_upgrade(uid)
	Log.p("[SelftestRet] buy ", uid, " cost ", cost, " -> ", ok, " bank now ", sm.get_total_coins())
	if ok:
		_on_upgrade_purchased(uid, int(sm.get_upgrade_level(uid)))


## No --qa. Activates Double Coins and counts visible "2× BOOST" labels. Test save only.
func _tick_selftest_hud(delta: float) -> void:
	if _boot_hold or _powerups == null:
		return
	if _selftest_hud_t < 0.0:
		if _powerups.has_method("activate"):
			_powerups.activate(PowerUp.Type.DOUBLE_COINS, 10.0)
		_update_hud()
		_selftest_hud_t = 0.0
		return
	_selftest_hud_t += delta
	if _selftest_hud_t < 0.2:
		return
	_update_hud()
	var hits: PackedStringArray = []
	var ui := get_node_or_null("UI")
	if ui:
		for c in ui.get_children():
			if not (c is Label) or not (c as CanvasItem).visible:
				continue
			var txt := str((c as Label).text)
			if txt.find("2x") >= 0 or txt.find("BOOST") >= 0:
				hits.append("%s=%s" % [c.name, txt])
	if _hud_kit != null and _hud_kit.active_slot_types().has(int(PowerUp.Type.DOUBLE_COINS)):
		hits.append("slot=double")
	Log.p("[Game3D] HUD double labels=", hits.size(), " ", "; ".join(hits))
	if hits.size() == 1:
		Log.p("HUD_DOUBLE_OK")
		get_tree().quit(0)
	else:
		Log.p("HUD_DOUBLE_FAIL")
		get_tree().quit(1)


## --qa --qa-anim-test only: slide-down (roll), jump + fast-fall and a plain jump, three times each,
## captured every 0.07 s (slow-motion) so the leg motion can be compared before/after.
var _qa_at_cycle: int = 0
var _qa_at_phase: int = 0 # 0 wait, 1 capturing, 2 cooldown
var _qa_at_t: float = 0.0
var _qa_at_next: float = 0.0
var _qa_at_n: int = 0
var _qa_at_ff_done: bool = false


func _qa_anim_test_tick(delta: float) -> bool:
	if not _cli_flag("--qa-anim-test") or _qa_at_cycle >= 9:
		return false
	var sc := _shots()
	if sc == null or not sc.has_method("capture"):
		return false
	var kind: int = _qa_at_cycle % 3 # 0 roll, 1 jump + fast fall, 2 plain jump
	var is_roll: bool = kind == 0
	match _qa_at_phase:
		0:
			if _qa_run_t < 4.0 or _player_floor() != 0 or not _player.is_on_floor() or _player.get("is_jumping") or _player.get("is_rolling"):
				return true
			Engine.time_scale = 0.35
			_qa_at_phase = 1
			_qa_at_t = 0.0
			_qa_at_next = 0.0
			_qa_at_n = 0
			_qa_at_ff_done = false
			if is_roll:
				_player.roll()
			else:
				_player.jump()
		1:
			_qa_at_t += delta
			if kind == 1 and not _qa_at_ff_done and _qa_at_t >= 0.22:
				_qa_at_ff_done = true
				_player.try_fast_fall()
			if _qa_at_t >= _qa_at_next:
				_qa_at_next += 0.07
				sc.capture("anim_%s%d_%02d" % [["roll", "ff", "jump"][kind], _qa_at_cycle / 3, _qa_at_n])
				_qa_at_n += 1
			if _qa_at_t >= 1.0:
				_qa_at_phase = 2
				_qa_at_t = 0.0
				Engine.time_scale = 1.0
		2:
			_qa_at_t += delta
			if _qa_at_t >= 1.5:
				_qa_at_phase = 0
				_qa_at_cycle += 1
	return true


## --qa --qa-bridge-repro only: once the player stands on the sky glass, put a street
## jump pad under it in the same lane (the random spawner can do the same by chance).
var _qa_bridge_repro_done: bool = false


func _qa_bridge_repro_tick() -> void:
	if _qa_bridge_repro_done or not _cli_flag("--qa-bridge-repro"):
		return
	if _player_floor() != 2 or not _player.is_on_floor():
		return
	_qa_bridge_repro_done = true
	_place_ramp(int(_player.get("lane")), -24.0, 0)
	Log.p("[JumpAudit] REPRO street RAMP_UP placed under the glass, player_y=%.2f" % _player.global_position.y)


## AFK ping-pong across lanes so screenshots are not stuck in Center. --qa only.
func _qa_update_wander(delta: float) -> void:
	if not _qa_god or _player == null:
		return
	if _in_level_break:
		return
	if _player.get("is_dead") == true or _player.get("controls_locked") == true:
		return
	_qa_bridge_repro_tick()
	if _qa_anim_test_tick(delta):
		return
	# Intro pads: steer + take even when jump / floor-change would skip ping-pong.
	if _qa_steer_and_take_intro_portals():
		return
	# Stay on TRAIN / UG / SKY long enough for a chase-cam shot.
	if _player_floor() != 0 or _qa_floor_lock_t > 0.0:
		return
	_qa_wander_cd -= delta
	if _qa_wander_cd > 0.0:
		return
	if _player.get("is_jumping") or _player.get("is_rolling") or _player.get("is_changing_floor"):
		return
	var cur: int = int(_player.get("lane")) if "lane" in _player else 1
	if cur <= 0:
		_qa_wander_dir = 1
	elif cur >= 2:
		_qa_wander_dir = -1
	if _player.has_method("change_lane"):
		_player.change_lane(_qa_wander_dir)
	_qa_wander_cd = QA_WANDER_INTERVAL


## --qa only: jump while UNDER so screenshots catch the chase-cam hop (uses Player3D.jump).
func _qa_update_ug_jump(delta: float) -> void:
	if not _qa_god or _player == null:
		return
	if _in_level_break or _boot_hold:
		return
	if _player.get("is_dead") == true or _player.get("controls_locked") == true:
		return
	if _player_floor() != -1:
		_qa_ug_jump_shot_t = -1.0
		return
	if _qa_ug_jump_shot_t >= 0.0:
		_qa_ug_jump_shot_t -= delta
		if _qa_ug_jump_shot_t <= 0.0:
			_qa_ug_jump_shot_t = -1.0
			_shots_event("ug_jump")
	_qa_ug_jump_cd -= delta
	if _qa_ug_jump_cd > 0.0:
		return
	if _player.get("is_jumping") or _player.get("is_rolling") or _player.get("is_changing_floor"):
		return
	if _player.has_method("jump"):
		_player.jump()
		_qa_ug_jump_shot_t = 0.34
		_qa_ug_jump_cd = 2.2


## --qa only: TRAIN roof, then existing sky glass, then DROPZONE — wander hits all three in 40 s.
func _qa_script_intro_floors() -> void:
	if not _qa_god:
		return
	var spd: float = maxf(world_speed, 6.0)
	var start_lane: int = 1
	if _player and "lane" in _player:
		start_lane = clampi(int(_player.lane), 0, 2)
	# Start lane is where the runner is; wander holds it until the pad is used.
	var train_lane: int = start_lane
	var sky_lane: int = start_lane
	var ug_lane: int = start_lane
	var ramp_z: float = -spd * 6.5
	# After TRAIN (~6.5s, off roof ~11s): sky pad, then UG after glass ends.
	var sky_z: float = -spd * 13.5
	var ug_z: float = -spd * 26.0
	_qa_place_train_pack(train_lane, ramp_z)
	# Side-lane neon steps so 50s shots show denser landing batteries beside the train.
	var chain_lane: int = 0 if start_lane != 0 else 2
	_qa_place_jump_chain(chain_lane, -spd * 8.8)
	_qa_place_sky_pack(sky_lane, sky_z)
	var ug: Node = _spawn_underground_entrance(1, ug_lane, ug_z)
	if ug:
		ug.add_to_group("qa_intro_portals")
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] QA intro floors TRAIN lane=", train_lane, " z=", ramp_z, " SKY lane=", sky_lane, " z=", sky_z, " UG lane=", ug_lane, " z=", ug_z)


## --qa only: if wander missed the intro pads, spawn one pack on the current lane.
func _qa_update_floor_script(delta: float) -> void:
	if not _qa_god or _player == null:
		return
	if _in_level_break or _boot_hold:
		return
	if _player.get("is_dead") == true:
		return
	_qa_run_t += delta
	if _qa_floor_lock_t > 0.0:
		_qa_floor_lock_t = maxf(_qa_floor_lock_t - delta, 0.0)
	if not _qa_saw_train and not _qa_train_backup_done and _qa_run_t >= 12.0:
		_qa_train_backup_done = true
		var lane: int = int(_player.get("lane")) if "lane" in _player else 1
		_qa_place_train_pack(clampi(lane, 0, 2), -maxf(world_speed, 6.0) * 2.4)
		_qa_floor_lock_t = 3.2
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("[Game3D] QA backup TRAIN lane=", lane)
	if not _qa_saw_sky and not _qa_sky_backup_done and _qa_run_t >= 18.0:
		if _player_floor() == 0:
			var nearest: Node = _qa_nearest_intro_portal()
			var nkind: int = int(nearest.get("portal_kind")) if nearest != null and nearest.get("portal_kind") != null else -1
			# Intro SKY pad still ahead — let wander take it.
			if nkind != 5:
				_qa_sky_backup_done = true
				var lane_s: int = int(_player.get("lane")) if "lane" in _player else 1
				lane_s = clampi(lane_s, 0, 2)
				_qa_place_sky_pack(lane_s, -maxf(world_speed, 6.0) * 2.4)
				_qa_floor_lock_t = 3.2
				if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
					Log.p("[Game3D] QA backup SKY lane=", lane_s)
	if not _qa_saw_alt and not _qa_alt_backup_done and _qa_run_t >= 32.0:
		_qa_alt_backup_done = true
		var lane2: int = int(_player.get("lane")) if "lane" in _player else 1
		lane2 = clampi(lane2, 0, 2)
		var lead: float = 4.0 if _player_floor() != 0 else 2.4
		var z: float = -maxf(world_speed, 6.0) * lead
		_qa_place_ug_drop(lane2, z)
		_qa_floor_lock_t = 3.2
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("[Game3D] QA backup UG lane=", lane2, " z=", z)
	if not _qa_shop_shown and _qa_run_t >= 47.0:
		_qa_shop_shown = true
		if _upgrade_shop and _upgrade_shop.has_method("show_shop"):
			_upgrade_shop.show_shop()
			if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
				Log.p("[Game3D] QA shop peek — new battery upgrades listed")
	if _qa_shop_shown and not _qa_shop_closed and _qa_run_t >= 51.2:
		_qa_shop_closed = true
		if _upgrade_shop and _upgrade_shop.has_method("hide_shop"):
			_upgrade_shop.hide_shop()


func _qa_place_train_pack(lane: int, ramp_z: float) -> void:
	if _portals_root == null or _scene_ramp == null or _scene_full == null:
		return
	var train_mul: float = 8.0
	var train_half: float = _estimate_obstacle_half_z(_scene_full, train_mul)
	var pad_half: float = _boost_pad_half_z()
	var train_z: float = ramp_z - (pad_half + 1.0 + train_half)
	_place_ramp(lane, ramp_z, 0, ["qa_intro_portals"]) # Kind.RAMP_UP
	_ramps_spawned += 1
	_spawn_obstacle_at_exact(lane, 0, _scene_full, train_z, train_mul)
	_hyperloops_spawned += 1
	_spawn_coin_ramp_to_truck(lane, ramp_z + 1.0, train_z)


func _qa_place_ug_drop(lane: int, spawn_z: float) -> void:
	if _portals_root == null or _scene_hole == null:
		return
	var lanes := _lanes()
	var portal: Node = _scene_hole.instantiate()
	_portals_root.add_child(portal)
	if "lane_positions" in portal:
		portal.lane_positions = lanes
	if portal.has_method("setup"):
		portal.setup(lane, spawn_z, world_speed, 3) # Kind.UNDERGROUND_DROP
	portal.add_to_group("qa_intro_portals")
	_underground_spawned_level = maxi(_underground_spawned_level, 1)


func _qa_place_sky_pack(lane: int, ramp_z: float) -> void:
	if _portals_root == null or _scene_ramp == null:
		return
	var pieces: int = 8
	var piece_len: float = 5.2
	var gap: float = 0.12
	var first_plat_z: float = ramp_z - 2.8
	for i in range(pieces):
		var z: float = first_plat_z - float(i) * (piece_len + gap)
		_spawn_sky_platform(lane, z, piece_len)
	_place_ramp(lane, ramp_z, 5, ["qa_intro_portals"]) # Kind.SKY_RAMP
	_sky_ramps_spawned += 1
	_spawn_coins_sky_ramp(lane, ramp_z, first_plat_z)


## God-mode revive check. A chain inside the hazard window must keep a pad per battery step.
func _qa_probe_revive_pads() -> void:
	if not _qa_god:
		return
	var bat0 := _batteries_spawned
	var z0 := -1.15
	var pad_len := 1.05
	var gap := 0.32
	_spawn_jump_chain_at(0, z0, pad_len, gap)
	_clear_imminent_hazards(0.55)
	var z_lo := z0 - 3.0 * (pad_len + gap) - pad_len
	var pads := _count_lime_pads_between(z_lo, 0.4)
	var steps := _count_battery_steps_between(z_lo, 0.4)
	Log.p("[Game3D] revive pads=%d steps=%d" % [pads, steps])
	_discard_probe_band(z_lo - 0.4, 0.6)
	_batteries_spawned = bat0


func _count_lime_pads_between(z_lo: float, z_hi: float) -> int:
	var n := 0
	if _obstacles_root:
		for child in _obstacles_root.get_children():
			if not is_instance_valid(child) or not (child is Node3D):
				continue
			if not _is_lime_pad_node(child):
				continue
			var z: float = (child as Node3D).global_position.z
			if z >= z_lo and z <= z_hi:
				n += 1
	for job in _pending_spawns:
		if str(job.get("kind", "")) != "sky" or int(job.get("chain_step", 0)) <= 0:
			continue
		var jz: float = float(job.get("z", 0.0))
		if jz >= z_lo and jz <= z_hi:
			n += 1
	return n


func _count_battery_steps_between(z_lo: float, z_hi: float) -> int:
	var hits: Array[int] = []
	for job in _pending_spawns:
		var jk := str(job.get("kind", ""))
		if jk != "battery" and jk != "battery_y":
			continue
		var jz: float = float(job.get("z", 0.0))
		if jz < z_lo or jz > z_hi:
			continue
		var step := int(job.get("chain", 0))
		if step <= 0:
			step = _probe_step_for_z(jz)
		if step > 0 and not hits.has(step):
			hits.append(step)
	if _coins_root:
		for child in _coins_root.get_children():
			if not is_instance_valid(child) or not (child is Node3D):
				continue
			if child.get("pickup_kind") != null and str(child.pickup_kind) == "coin":
				continue
			var z: float = (child as Node3D).global_position.z
			if z < z_lo or z > z_hi:
				continue
			var step2 := int(child.get("jump_chain_step")) if child.get("jump_chain_step") != null else 0
			if step2 <= 0:
				step2 = _probe_step_for_z(z)
			if step2 > 0 and not hits.has(step2):
				hits.append(step2)
	return hits.size()


func _probe_step_for_z(z: float) -> int:
	var best := 0
	var best_d := 999.0
	var step_i := 0
	if _obstacles_root:
		for child in _obstacles_root.get_children():
			if not _is_lime_pad_node(child):
				continue
			step_i += 1
			var d := absf((child as Node3D).global_position.z - z)
			if d < best_d:
				best_d = d
				best = int(child.get("chain_step"))
	for job in _pending_spawns:
		if str(job.get("kind", "")) != "sky" or int(job.get("chain_step", 0)) <= 0:
			continue
		var d2 := absf(float(job.get("z", 0.0)) - z)
		if d2 < best_d:
			best_d = d2
			best = int(job.get("chain_step", 0))
	return best if best_d < 2.2 else 0


func _discard_probe_band(z_lo: float, z_hi: float) -> void:
	var keep: Array[Dictionary] = []
	for job in _pending_spawns:
		var jz: float = float(job.get("z", 0.0))
		var jk := str(job.get("kind", ""))
		if jz >= z_lo and jz <= z_hi and (
			jk == "sky" or jk == "battery" or jk == "battery_y" or jk == "coin" or jk == "coin_y"
		):
			continue
		keep.append(job)
	_pending_spawns = keep
	for root in [_obstacles_root, _coins_root]:
		if root == null:
			continue
		for child in root.get_children():
			if not is_instance_valid(child) or not (child is Node3D):
				continue
			var z: float = (child as Node3D).global_position.z
			if z < z_lo or z > z_hi:
				continue
			if _is_lime_pad_node(child) or child.is_in_group("batteries") or child.is_in_group("coins"):
				child.queue_free()


func _qa_place_jump_chain(lane: int, z0: float) -> void:
	if not _qa_god:
		return
	var spd: float = maxf(world_speed, 8.0)
	var pad_len: float = spd * 0.75
	var gap: float = spd * _jump_air_time(1.0) * 0.50
	_spawn_jump_chain_at(lane, z0, pad_len, gap)


func _qa_steer_and_take_intro_portals() -> bool:
	## Hold / step onto a QA intro pad. True = skip ping-pong this tick.
	if not _qa_god or _player == null:
		return false
	var portal: Node = _qa_nearest_intro_portal()
	if portal == null:
		return false
	var kind: int = int(portal.get("portal_kind")) if portal.get("portal_kind") != null else 0
	var fl: int = _player_floor()
	# RAMP_UP / SKY_RAMP / UNDERGROUND_DROP are street pads
	if kind == 0 or kind == 3 or kind == 5:
		if fl != 0:
			return false
	if not (portal is Node3D) or not (_player is Node3D):
		return false
	var pz: float = (portal as Node3D).global_position.z
	var zz: float = (_player as Node3D).global_position.z
	var ahead: float = zz - pz
	# Let ping-pong run until the pad is ~3 s out, then hold the pad lane.
	if ahead > maxf(world_speed, 6.0) * 3.2:
		return false
	var want: int = int(portal.get("lane")) if portal.get("lane") != null else 1
	want = clampi(want, 0, 2)
	var cur: int = int(_player.get("lane")) if "lane" in _player else 1
	if cur != want:
		# Still steer while jumping so we land on the pad lane; not during UG tween.
		if _player.get("is_changing_floor") != true and _player.has_method("change_lane"):
			_player.change_lane(signi(want - cur))
		return true
	var px: float = (portal as Node3D).global_position.x
	var xx: float = (_player as Node3D).global_position.x
	var dz: float = pz - zz
	if absf(px - xx) <= 0.7 and dz > -2.8 and dz < 1.5:
		if portal.has_method("_try_use"):
			portal.call("_try_use", _player)
		# Keep steering onto this pad even while jump / floor-change would skip wander.
		if kind == 0 or kind == 5:
			_qa_floor_lock_t = maxf(_qa_floor_lock_t, 3.5)
	return true


func _qa_nearest_intro_portal() -> Node:
	if _player == null:
		return null
	var tree := get_tree()
	if tree == null:
		return null
	var best: Node = null
	var best_ahead: float = 1.0e9
	var pz: float = _player.global_position.z
	for n in tree.get_nodes_in_group("qa_intro_portals"):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		if n.get("_consumed") == true:
			continue
		if n.get("_active") == false:
			continue
		var z: float = (n as Node3D).global_position.z
		var ahead: float = pz - z
		if ahead < -1.6:
			continue
		if ahead < best_ahead:
			best_ahead = ahead
			best = n
	return best


func _on_player_floor_changed(level: int) -> void:
	_update_hud()
	_shots_meta_now()
	if not _qa_god:
		return
	if level == 1:
		_qa_saw_train = true
		_shots_event("train")
	elif level == 2:
		_qa_saw_sky = true
		_shots_event("sky")
	elif level == -1:
		_qa_saw_alt = true


# ===========================================================================
# Screenshot capture helpers (QA / visual review)
# ===========================================================================

func _shots() -> Node:
	return get_node_or_null("/root/ScreenshotCapture")


func _shots_set_run(active: bool) -> void:
	var sc := _shots()
	if sc and sc.has_method("set_run_active"):
		sc.set_run_active(active)


func _shots_meta_now() -> void:
	var sc := _shots()
	if sc == null or not sc.has_method("set_shot_meta"):
		return
	var lvl: int = 1
	if _level_manager and "current_level" in _level_manager:
		lvl = int(_level_manager.current_level)
	var fl: int = _player_floor()
	var fl_name := "street"
	match fl:
		-1: fl_name = "ug"
		1: fl_name = "train"
		2: fl_name = "sky"
	sc.set_shot_meta("L%d_%s_%s" % [lvl, fl_name, _current_theme])


func _shots_event(tag: String) -> void:
	var sc := _shots()
	if sc and sc.has_method("notify_event"):
		sc.notify_event(tag)


# ===========================================================================
# Save / achievements / analytics / audio
# ===========================================================================

func _save() -> Node:
	return get_node_or_null("/root/SaveManager")


func _save_add_coins(amount: int) -> void:
	var sm := _save()
	if sm and sm.has_method("add_coins"):
		sm.add_coins(amount)


func _save_submit_score(score: int) -> Dictionary:
	var sm := _save()
	if sm == null:
		return {}
	if sm.has_method("submit_run_score_mode"):
		return sm.submit_run_score_mode(score, _run_used_any_extra_life, _run_used_meta_extra_life, _is_hardcore)
	if sm.has_method("submit_run_score"):
		return sm.submit_run_score(score, _run_used_any_extra_life, _run_used_meta_extra_life)
	return {}


func _bank_total() -> int:
	var sm := _save()
	if sm and sm.has_method("get_total_coins"):
		return int(sm.get_total_coins())
	return 0


func _highscore_best() -> int:
	var sm := _save()
	if sm == null:
		return 0
	if _is_hardcore and sm.has_method("get_highscore_hardcore"):
		return int(sm.get_highscore_hardcore())
	var a := int(sm.get_highscore_absolute()) if sm.has_method("get_highscore_absolute") else 0
	var s := int(sm.get_highscore_session()) if sm.has_method("get_highscore_session") else 0
	var r := int(sm.get_highscore_raw()) if sm.has_method("get_highscore_raw") else 0
	return maxi(a, maxi(s, r))


func _ach() -> Node:
	return get_node_or_null("/root/AchievementManager")


func _ach_report_coins(amount: int) -> void:
	var a := _ach()
	if a and a.has_method("report_coins_gained"):
		a.report_coins_gained(amount)


func _ach_report_death() -> void:
	var a := _ach()
	if a and a.has_method("report_death"):
		a.report_death()


func _ach_report_level(level: int) -> void:
	var a := _ach()
	if a and a.has_method("report_level_reached"):
		a.report_level_reached(level)


func _ach_report_powerup(type: int) -> void:
	var a := _ach()
	if a and a.has_method("report_powerup"):
		a.report_powerup(type)


func _ach_report_run_end(score: int, distance: float) -> void:
	var a := _ach()
	if a and a.has_method("report_run_end"):
		a.report_run_end(score, distance)
	elif a and a.has_method("report_score"):
		a.report_score(score)


func _analytics_screen(name: String) -> void:
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("set_screen"):
		an.set_screen(name)


func _analytics_run_start() -> void:
	var an := get_node_or_null("/root/AnalyticsManager")
	var mode_name := "hardcore" if _is_hardcore else "casual"
	if _retention_on() and an.has_method("log_run_start"):
		an.log_run_start({"mode": "3d", "game_mode": mode_name})
		return
	if an and an.has_method("log_event"):
		an.log_event("run_start", {"mode": "3d", "game_mode": mode_name})
	elif an and an.has_method("log_run_start"):
		an.log_run_start()


func _analytics_level(level: int, speed: float) -> void:
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_level_reached"):
		an.log_level_reached(level, speed)
	else:
		_analytics_event("level_reached", {"level": level, "speed": speed})


func _analytics_death(records: Dictionary) -> void:
	var an := get_node_or_null("/root/AnalyticsManager")
	var payload := {
		"score": _score,
		"run_coins": _run_coins,
		"distance": int(_distance),
		"used_any_extra_life": _run_used_any_extra_life,
		"mode": "3d",
		"records": records,
	}
	if _retention_on():
		payload.merge(_retention_run_fields(), true)
	if an and an.has_method("log_death"):
		an.log_death(payload)
	else:
		_analytics_event("death", payload)


## 0.2.16 retention helpers (logging only).
func _retention_on() -> bool:
	var an := get_node_or_null("/root/AnalyticsManager")
	return an != null and an.has_method("is_retention_enabled") and bool(an.is_retention_enabled())


func _game_mode_name() -> String:
	return "hardcore" if _is_hardcore else "casual"


## Fields added to death + run_end. floor uses the same mapping as _shots_meta_now().
func _retention_run_fields() -> Dictionary:
	var lvl: int = 1
	if _level_manager and "current_level" in _level_manager:
		lvl = int(_level_manager.current_level)
	var fl: int = _player_floor()
	var fl_name := "street"
	match fl:
		-1: fl_name = "ug"
		1: fl_name = "train"
		2: fl_name = "sky"
	return {
		"level": lvl,
		"floor_level": fl,
		"floor": fl_name,
		"game_mode": _game_mode_name(),
		"cause": _pending_death_cause if _pending_death_cause != "" else "unknown",
		"coin_balance": _bank_total(),
	}


func _analytics_run_end() -> void:
	var payload := {"score": _score, "distance": int(_distance), "reason": "death"}
	var an := get_node_or_null("/root/AnalyticsManager")
	if _retention_on() and an.has_method("log_run_end"):
		payload.merge(_retention_run_fields(), true)
		an.log_run_end(payload)
		return
	_analytics_event("run_end", payload)


func _analytics_revive(source: String) -> void:
	var an := get_node_or_null("/root/AnalyticsManager")
	if _retention_on() and an.has_method("log_revive_used"):
		an.log_revive_used(source, _game_mode_name())


func _on_obstacle_child_added(n: Node) -> void:
	if n.has_signal("hit_player") and not n.is_connected("hit_player", _on_obstacle_hit_player):
		n.connect("hit_player", _on_obstacle_hit_player)


func _on_obstacle_hit_player(_body: Variant = null) -> void:
	# Emitted after a kill() that went through; only a kill that starts dying is a death cause.
	if _is_dying and _pending_death_cause == "":
		_pending_death_cause = "obstacle"


func _analytics_event(name: String, payload: Dictionary = {}) -> void:
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event(name, payload)


func _score_now() -> int:
	return int(_distance * score_per_meter) + _run_coins * score_per_coin + _run_battery_score


func _log_economy_table() -> void:
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] economy: gold coins=shop wallet; batteries=survival recharge+score")
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] economy targets: mediocre run 20-35 coins; good run 50-80 coins")
	Log.p("[Game3D] gold spawn interval=", gold_coin_spawn_interval, " chance=", gold_coin_spawn_chance,
		" z=", gold_coin_spawn_z, " (batteries stay interval=", coin_spawn_interval, " chance=", coin_spawn_chance, ")")
	Log.p("[Game3D] battery economy: recharge=+", battery_recharge,
		" Casual L1 drain=", "%.3f" % battery_drain_casual, "/s",
		" Hardcore base=", "%.2f" % battery_drain_hardcore,
		" charge_boost step=+", battery_charge_boost_per_level)
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Game3D] shop price table (cost to buy next level):")
	for id in UpgradeCatalog.ORDER:
		var uid: String = str(id)
		var d: Dictionary = UpgradeCatalog.get_def(uid)
		var max_lv: int = int(d.get("max_level", 5))
		var parts: PackedStringArray = PackedStringArray()
		for lv in range(max_lv):
			parts.append("L%d=%d" % [lv, UpgradeCatalog.get_cost(uid, lv)])
		Log.p("[Game3D]   ", uid, "  ", UpgradeCatalog.get_display_name(uid),
			"  ", " ".join(parts), "  max=", max_lv)


func _audio_coin(high_value: bool = false) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	if high_value and am.has_method("play_coin_high"):
		am.play_coin_high()
	elif am.has_method("play_coin"):
		am.play_coin()


func _audio_coin_combo(combo: int, high_value: bool = false, kind: String = "battery") -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	if kind == "coin":
		if am.has_method("play_coin_combo"):
			am.play_coin_combo(combo)
		elif high_value and am.has_method("play_coin_high"):
			am.play_coin_high()
		elif am.has_method("play_coin"):
			am.play_coin()
		return
	if am.has_method("play_battery_combo"):
		am.play_battery_combo(combo)
	elif am.has_method("play_battery"):
		am.play_battery()
	elif am.has_method("play_coin_combo"):
		am.play_coin_combo(combo)


func _audio_powerup(type: int = -1) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	if (type == PowerUp.Type.SPEEDBOOST or type == 5) and am.has_method("play_speedboost"):
		am.play_speedboost()
		return
	if am.has_method("play_powerup"):
		am.play_powerup()


func _audio_speedboost_end() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_speedboost_end"):
		am.play_speedboost_end()


func _audio_near_miss() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_near_miss"):
		am.play_near_miss()


func _audio_ramp() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_ramp"):
		am.play_ramp()


func _audio_drop_underground() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_drop_underground"):
		am.play_drop_underground()


func _audio_exit_underground() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_exit_underground"):
		am.play_exit_underground()


func _audio_dropzone() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_dropzone"):
		am.play_dropzone()


func _audio_level_up() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	if am.has_method("play_level_up"):
		am.play_level_up()
	# Level-number stems: AudioManager crossfades at 5 and 10 (L10+ loops last stem).
	if am.has_method("set_game_music"):
		var lvl: int = 1
		if _level_manager and "current_level" in _level_manager:
			lvl = int(_level_manager.current_level)
		am.set_game_music(lvl, false)


func _update_music_intensity() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	# Don't retarget / unduck while death UI owns the duck
	if _is_dying or _is_game_over:
		return
	var lvl: int = 1
	if _level_manager and "current_level" in _level_manager:
		lvl = int(_level_manager.current_level)
	# Track stems by level only (underground keeps surface music)
	if am.has_method("set_game_music"):
		am.set_game_music(lvl, false)
	if not am.has_method("set_music_intensity"):
		return
	var t: float = clampf((world_speed - 12.0) / 16.0, 0.0, 1.0)
	t = clampf(t + float(maxi(lvl - 1, 0)) * 0.03, 0.0, 1.0)
	am.set_music_intensity(t)
