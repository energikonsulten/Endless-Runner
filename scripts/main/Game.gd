extends Node2D
## Fas 3.1: Power-ups (Magnet) + befintlig core loop / nivåsystem.

@export var score_per_pixel: float = 0.12
@export var score_per_coin: int = 10
@export var restart_via_scene_reload: bool = true

## Upprampning efter Fortsätt (brief: 10 sekunder)
@export var ramp_duration_seconds: float = 10.0

## Basvärden innan upgrades (återställs + modifieras i _apply_upgrades)
@export var base_score_per_coin: int = 10
@export var base_level_speed: float = 380.0
@export var base_magnet_duration: float = 8.0
@export var base_shield_duration: float = 9.0

@onready var _player: CharacterBody2D = $Player
@onready var _scroller: Node2D = $ScrollingBackground
@onready var _obstacle_spawner: Node2D = $ObstacleSpawner
@onready var _coin_spawner: Node2D = $CoinSpawner
@onready var _powerup_spawner: Node2D = $PowerUpSpawner
@onready var _powerups: Node = $PowerUpController
@onready var _level_manager: Node = $LevelManager
@onready var _hint: Label = $UI/HintLabel
@onready var _status: Label = $UI/StatusLabel
@onready var _score_label: Label = $UI/ScoreLabel
@onready var _coins_label: Label = $UI/CoinsLabel
@onready var _bank_label: Label = $UI/BankLabel
@onready var _level_label: Label = $UI/LevelLabel
@onready var _powerup_label: Label = $UI/PowerUpLabel
@onready var _death_screen: Control = $UI/DeathScreen
@onready var _level_complete: Control = $UI/LevelCompleteScreen
@onready var _upgrade_shop: Control = $UI/UpgradeShop
@onready var _skin_select: Control = $UI/SkinSelect
@onready var _level_banner: CanvasLayer = $LevelBanner

## Bonus mynt per plock från coin_value-upgrade
var _coin_pickup_bonus: int = 0

# --- Run-stats ---
var current_score: int = 0
var current_coins: int = 0
var distance_traveled: float = 0.0
var _coin_score_bonus: int = 0
var world_speed: float = 380.0

var _is_game_over: bool = false
var _in_level_break: bool = false

## Scoreboard-flaggor för denna run (nollställs i _start_run)
## Raw ogiltig om true. Session ogiltig om meta true.
var _run_used_any_extra_life: bool = false
var _run_used_meta_extra_life: bool = false

## Ad-continue: true om spelaren just fått extra liv via rewarded (denna dödscykel)
var _ad_continue_used_this_death: bool = false
var _pending_death_is_record: bool = false

# --- Speed ramp ---
var _is_ramping: bool = false
var _ramp_time: float = 0.0
var _ramp_from: float = 0.0
var _ramp_to: float = 0.0


func _ready() -> void:
	_is_game_over = false
	_in_level_break = false
	_is_ramping = false

	_wire_level_manager()
	_wire_death_screen()
	_wire_level_complete()
	_wire_powerups()
	_wire_upgrade_shop()
	_wire_skin_select()
	_apply_upgrades_from_save()
	_apply_equipped_skin()

	if _scroller and "speed_source_path" in _scroller:
		_scroller.speed_source_path = _scroller.get_path_to(_player)

	var lanes: Array = _player.lane_positions if "lane_positions" in _player else [-160.0, 0.0, 160.0]

	if _obstacle_spawner:
		if "lane_positions" in _obstacle_spawner:
			_obstacle_spawner.lane_positions = lanes
		if _obstacle_spawner.has_signal("obstacle_hit_player"):
			_obstacle_spawner.obstacle_hit_player.connect(_on_obstacle_hit)

	if _coin_spawner:
		if "lane_positions" in _coin_spawner:
			_coin_spawner.lane_positions = lanes
		if _coin_spawner.has_signal("coin_collected"):
			_coin_spawner.coin_collected.connect(_on_coin_spawner_collected)
		if _coin_spawner.has_signal("coin_spawned"):
			_coin_spawner.coin_spawned.connect(_on_coin_spawned)

	if _powerup_spawner:
		if "lane_positions" in _powerup_spawner:
			_powerup_spawner.lane_positions = lanes
		if _powerup_spawner.has_signal("powerup_collected"):
			_powerup_spawner.powerup_collected.connect(_on_powerup_collected)

	if _player.has_signal("died"):
		_player.died.connect(_on_player_died)
	if _player.has_signal("coin_collected"):
		_player.coin_collected.connect(_on_player_coin_collected)
	if _player.has_signal("extra_life_used"):
		_player.extra_life_used.connect(_on_extra_life_used)

	_start_run()

	if _hint:
		_hint.text = "W/↑ jump · S/↓ roll · A/D change lane\nObstacles come from above"

	# Säkerställ att spelar-kameran är aktiv (portrait 720×1280)
	if _player:
		var cam: Camera2D = _player.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.enabled = true
			cam.make_current()
			cam.position = Vector2(0.0, -360.0)
		print("[Game] player pos=", _player.global_position,
			" cam=", cam.global_position if cam else Vector2.ZERO)

	_update_hud()
	_analytics_screen("game")
	print("[Game] run start. equipped=", _equipped_skin_id())


func _process(delta: float) -> void:
	if _is_game_over:
		_update_hud()
		return

	if _is_ramping:
		_update_ramp(delta)

	if not _in_level_break:
		_sync_speed_to_player()
		_apply_speed_to_world()
		_update_score_from_distance()

	_update_hud()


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


func _wire_death_screen() -> void:
	if _death_screen == null:
		return
	if _death_screen.has_method("hide_screen"):
		_death_screen.hide_screen()
	if _death_screen.has_signal("play_again_pressed"):
		_death_screen.play_again_pressed.connect(_on_play_again)
	if _death_screen.has_signal("menu_pressed"):
		_death_screen.menu_pressed.connect(_on_menu_pressed)
	if _death_screen.has_method("set_menu_enabled"):
		_death_screen.set_menu_enabled(true)
	if _death_screen.has_signal("reward_extra_life_requested"):
		_death_screen.reward_extra_life_requested.connect(_on_reward_extra_life_requested)
	if _death_screen.has_signal("reward_double_coins_requested"):
		_death_screen.reward_double_coins_requested.connect(_on_reward_double_coins_requested)


func _wire_level_complete() -> void:
	if _level_complete == null:
		return
	if _level_complete.has_method("hide_screen"):
		_level_complete.hide_screen()
	if _level_complete.has_signal("continue_pressed"):
		_level_complete.continue_pressed.connect(_on_level_continue)
	if _level_complete.has_signal("shop_pressed"):
		_level_complete.shop_pressed.connect(_on_open_shop)
	if _level_complete.has_signal("menu_pressed"):
		_level_complete.menu_pressed.connect(_on_menu_pressed)


func _wire_powerups() -> void:
	if _powerups and _powerups.has_method("setup_refs"):
		_powerups.setup_refs(_player, _coin_spawner)
	if _powerups and _powerups.has_signal("powerup_started"):
		_powerups.powerup_started.connect(_on_powerup_started)
	if _powerups and _powerups.has_signal("powerup_ended"):
		_powerups.powerup_ended.connect(_on_powerup_ended)


func _wire_upgrade_shop() -> void:
	if _upgrade_shop == null:
		return
	if _upgrade_shop.has_method("hide_shop"):
		_upgrade_shop.hide_shop()
	if _upgrade_shop.has_signal("purchase_made"):
		_upgrade_shop.purchase_made.connect(_on_upgrade_purchased)
	if _upgrade_shop.has_signal("skins_pressed"):
		_upgrade_shop.skins_pressed.connect(_on_open_skins)
	if _death_screen and _death_screen.has_signal("shop_pressed"):
		_death_screen.shop_pressed.connect(_on_open_shop)


func _wire_skin_select() -> void:
	if _skin_select == null:
		return
	if _skin_select.has_method("hide_select"):
		_skin_select.hide_select()
	if _skin_select.has_signal("skin_changed"):
		_skin_select.skin_changed.connect(_on_skin_changed)
	if _death_screen and _death_screen.has_signal("skins_pressed"):
		_death_screen.skins_pressed.connect(_on_open_skins)
	if _level_complete and _level_complete.has_signal("skins_pressed"):
		_level_complete.skins_pressed.connect(_on_open_skins)


func _start_run() -> void:
	_is_game_over = false
	_in_level_break = false
	_cancel_ramp()
	current_score = 0
	current_coins = 0
	distance_traveled = 0.0
	_coin_score_bonus = 0
	_run_used_any_extra_life = false
	_run_used_meta_extra_life = false

	_apply_upgrades_from_save()
	_apply_equipped_skin()
	_apply_settings_from_save()
	_analytics_run_start()

	if _powerups:
		if _powerups.has_method("set_paused"):
			_powerups.set_paused(false)
		if _powerups.has_method("clear_all"):
			_powerups.clear_all()

	if _player and _player.has_method("set_controls_locked"):
		_player.set_controls_locked(false)
	elif _player and "controls_locked" in _player:
		_player.controls_locked = false

	# Meta extra liv (köpta via upgrade) — spår för Session vs Absolute
	# När/om extra_start_life-upgrade finns: sätt flagga här.
	_apply_meta_start_lives()

	if _level_manager and _level_manager.has_method("start_run"):
		_level_manager.start_run()
		if _level_manager.has_method("get_current_speed"):
			world_speed = float(_level_manager.get_current_speed())
	else:
		world_speed = base_level_speed

	_sync_speed_to_player()
	_apply_speed_to_world()

	if _scroller and _scroller.has_method("set_paused"):
		_scroller.set_paused(false)

	if _obstacle_spawner and _obstacle_spawner.has_method("start_spawning"):
		_obstacle_spawner.start_spawning()
	if _coin_spawner and _coin_spawner.has_method("start_spawning"):
		_coin_spawner.start_spawning()
	if _powerup_spawner and _powerup_spawner.has_method("start_spawning"):
		_powerup_spawner.start_spawning()

	if _level_banner and _level_banner.has_method("show_level"):
		_level_banner.show_level(1)


# ===========================================================================
# Level events
# ===========================================================================

func _on_level_changed(new_level: int, speed: float) -> void:
	if _is_game_over or _in_level_break:
		return
	_ach_report_level(new_level)
	_analytics_level(new_level, speed)
	# Under ramp: ta inte full speed från signal — ramp styr world_speed
	if _is_ramping:
		if new_level > 1 and _level_banner and _level_banner.has_method("show_level"):
			_level_banner.show_level(new_level)
		return
	world_speed = speed
	_sync_speed_to_player()
	_apply_speed_to_world()
	if new_level > 1 and _level_banner and _level_banner.has_method("show_level"):
		_level_banner.show_level(new_level)
	print("[Game] Level ", new_level, " — world_speed=", world_speed)


func _on_speed_changed(speed: float) -> void:
	if _is_game_over or _in_level_break or _is_ramping:
		return
	world_speed = speed
	_apply_speed_to_world()


func _on_level_completed(completed_level: int) -> void:
	_analytics_level_complete(completed_level)
	print("[Game] Level completed: ", completed_level)
	# Break hanteras via level_break_started (LevelManager sätter pause själv)


func _on_level_break_started(completed_level: int) -> void:
	if _is_game_over:
		return
	_enter_level_break(completed_level)


func _enter_level_break(completed_level: int) -> void:
	_in_level_break = true
	_cancel_ramp()
	_update_score_from_distance()

	# Frys världen (behåll world_speed-värdet för visning / ramp-from)
	if _scroller and _scroller.has_method("set_paused"):
		_scroller.set_paused(true)

	if _obstacle_spawner:
		if _obstacle_spawner.has_method("stop_spawning"):
			_obstacle_spawner.stop_spawning()
		if _obstacle_spawner.has_method("set_obstacles_paused"):
			_obstacle_spawner.set_obstacles_paused(true)

	if _coin_spawner:
		if _coin_spawner.has_method("stop_spawning"):
			_coin_spawner.stop_spawning()
		if _coin_spawner.has_method("set_coins_paused"):
			_coin_spawner.set_coins_paused(true)

	if _powerup_spawner:
		if _powerup_spawner.has_method("stop_spawning"):
			_powerup_spawner.stop_spawning()
		if _powerup_spawner.has_method("set_powerups_paused"):
			_powerup_spawner.set_powerups_paused(true)

	if _powerups and _powerups.has_method("set_paused"):
		_powerups.set_paused(true)

	if _player and _player.has_method("set_controls_locked"):
		_player.set_controls_locked(true)
	elif _player and "controls_locked" in _player:
		_player.controls_locked = true

	if _level_complete and _level_complete.has_method("show_break"):
		_level_complete.show_break(
			completed_level,
			current_score,
			current_coins,
			completed_level + 1
		)
	print("[Game] Level break UI — completed L", completed_level)


func _on_level_continue() -> void:
	if _is_game_over or not _in_level_break:
		return

	if _level_complete and _level_complete.has_method("hide_screen"):
		_level_complete.hide_screen()

	_in_level_break = false

	# Avancera nivå + hämta ramp-hastigheter
	var ramp_info: Dictionary = {}
	if _level_manager and _level_manager.has_method("advance_after_break"):
		ramp_info = _level_manager.advance_after_break()

	var from_speed: float = float(ramp_info.get("from_speed", world_speed))
	var to_speed: float = float(ramp_info.get("to_speed", world_speed))
	var new_level: int = int(ramp_info.get("new_level", 1))

	# Lås upp spelare + återuppta world (startar på from_speed)
	if _player and _player.has_method("set_controls_locked"):
		_player.set_controls_locked(false)
	elif _player and "controls_locked" in _player:
		_player.controls_locked = false

	if _scroller and _scroller.has_method("set_paused"):
		_scroller.set_paused(false)

	if _obstacle_spawner:
		if _obstacle_spawner.has_method("set_obstacles_paused"):
			_obstacle_spawner.set_obstacles_paused(false)
		if _obstacle_spawner.has_method("start_spawning"):
			_obstacle_spawner.start_spawning()

	if _coin_spawner:
		if _coin_spawner.has_method("set_coins_paused"):
			_coin_spawner.set_coins_paused(false)
		if _coin_spawner.has_method("start_spawning"):
			_coin_spawner.start_spawning()

	if _powerup_spawner:
		if _powerup_spawner.has_method("set_powerups_paused"):
			_powerup_spawner.set_powerups_paused(false)
		if _powerup_spawner.has_method("start_spawning"):
			_powerup_spawner.start_spawning()

	if _powerups and _powerups.has_method("set_paused"):
		_powerups.set_paused(false)

	_start_speed_ramp(from_speed, to_speed)

	if _level_banner and _level_banner.has_method("show_level"):
		_level_banner.show_level(new_level)
	if _level_banner and _level_banner.has_method("show_message"):
		# Kort notis om upprampning
		pass

	print("[Game] Fortsätt → ramp ", from_speed, "→", to_speed, " över ", ramp_duration_seconds, "s")


# ===========================================================================
# Upprampning
# ===========================================================================

func _start_speed_ramp(from_speed: float, to_speed: float) -> void:
	_is_ramping = true
	_ramp_time = 0.0
	_ramp_from = from_speed
	_ramp_to = to_speed
	world_speed = from_speed
	_sync_speed_to_player()
	_apply_speed_to_world()


func _update_ramp(delta: float) -> void:
	_ramp_time += delta
	var t: float = 1.0
	if ramp_duration_seconds > 0.0:
		t = clampf(_ramp_time / ramp_duration_seconds, 0.0, 1.0)

	# Mjuk ease-out så det känns som acceleration
	var eased: float = 1.0 - (1.0 - t) * (1.0 - t)
	world_speed = lerpf(_ramp_from, _ramp_to, eased)

	if t >= 1.0:
		world_speed = _ramp_to
		_is_ramping = false
		# Bekräfta target hos LevelManager (redan på rätt level)
		if _level_manager and _level_manager.has_method("get_current_speed"):
			world_speed = float(_level_manager.get_current_speed())
		print("[Game] Upprampning klar — speed=", world_speed)


func _cancel_ramp() -> void:
	_is_ramping = false
	_ramp_time = 0.0


# ===========================================================================
# Hastighet / score / HUD
# ===========================================================================

func _sync_speed_to_player() -> void:
	if _player and "speed" in _player:
		_player.speed = world_speed


func _apply_speed_to_world() -> void:
	if _scroller and _scroller.has_method("set_scroll_speed"):
		_scroller.set_scroll_speed(world_speed)
	if _obstacle_spawner and _obstacle_spawner.has_method("set_scroll_speed"):
		_obstacle_spawner.set_scroll_speed(world_speed)
	if _coin_spawner and _coin_spawner.has_method("set_scroll_speed"):
		_coin_spawner.set_scroll_speed(world_speed)
	if _powerup_spawner and _powerup_spawner.has_method("set_scroll_speed"):
		_powerup_spawner.set_scroll_speed(world_speed)


func _update_score_from_distance() -> void:
	if _scroller and _scroller.has_method("get_distance_scrolled"):
		distance_traveled = float(_scroller.get_distance_scrolled())
	current_score = int(distance_traveled * score_per_pixel) + _coin_score_bonus


func _update_hud() -> void:
	if _score_label:
		_score_label.text = "SCORE  %d" % current_score
	if _coins_label:
		_coins_label.text = "RUN  %d" % current_coins
	if _bank_label:
		_bank_label.text = "BANK  %d" % _bank_total()

	var level: int = 1
	var progress := 0.0
	if _level_manager:
		if "current_level" in _level_manager:
			level = int(_level_manager.current_level)
		if _level_manager.has_method("get_level_progress") and not _in_level_break:
			progress = float(_level_manager.get_level_progress())
		elif _in_level_break:
			progress = 1.0

	if _level_label:
		if _is_ramping:
			_level_label.text = "LEVEL  %d  · RAMP" % level
		elif _in_level_break:
			_level_label.text = "LEVEL  %d  · PAUSE" % level
		else:
			_level_label.text = "LEVEL  %d  (%d%%)" % [level, int(progress * 100.0)]

	# Power-up HUD (inkl. LIV när extra liv finns)
	if _powerup_label:
		var pu_text := ""
		if _powerups and _powerups.has_method("get_hud_status"):
			pu_text = str(_powerups.get_hud_status())
		# Fallback: visa liv från player om controller inte listar dem
		if pu_text == "" and _player and _player.has_method("get_extra_lives"):
			var lives: int = int(_player.get_extra_lives())
			if lives > 0:
				pu_text = "LIFE %d" % lives
		_powerup_label.visible = pu_text != ""
		_powerup_label.text = pu_text

	if _status == null or _player == null:
		return

	var lane_names := ["Left", "Center", "Right"]
	var lane: int = _player.get("lane")
	var state := "run"
	if _is_game_over:
		state = "DEAD"
	elif _in_level_break:
		state = "BREAK"
	elif _is_ramping:
		state = "RAMP"
	elif _player.get("is_jumping"):
		state = "jump"
	elif _player.get("is_rolling"):
		state = "roll"

	_status.text = "L%d | %s | %s | spd %d | dist %d" % [
		level,
		lane_names[clampi(lane, 0, 2)],
		state,
		int(world_speed),
		int(distance_traveled / 10.0),
	]


# ===========================================================================
# Combat / coins / death
# ===========================================================================

func _on_obstacle_hit(obstacle: Node2D, body: Node2D) -> void:
	print("[Game] Hinder: ", obstacle.name if obstacle else "?", " → ", body.name if body else "?")


func _on_player_coin_collected(amount: int) -> void:
	if _is_game_over or _in_level_break:
		return
	# coin_value-upgrade: +N mynt per plock; double coins: ×2
	var mult: int = 1
	if _powerups and _powerups.has_method("get_coin_multiplier"):
		mult = int(_powerups.get_coin_multiplier())
	var base_gain: int = amount + _coin_pickup_bonus
	var gained: int = base_gain * mult
	current_coins += gained
	_coin_score_bonus += score_per_coin * gained
	_update_score_from_distance()
	# Persistent bank (överlever Spela igen)
	_save_add_coins(gained)
	_ach_report_coins(gained)
	_analytics_coins(gained)
	_audio_coin()
	if mult > 1 or _coin_pickup_bonus > 0:
		print("[Game] +", gained, " mynt → run ", current_coins, " bank ", _bank_total())


func _on_coin_spawner_collected(_coin: Node2D, _amount: int) -> void:
	pass


func _on_coin_spawned(coin: Node2D) -> void:
	if _powerups and _powerups.has_method("on_coin_spawned"):
		_powerups.on_coin_spawned(coin)


func _on_powerup_collected(type: int, duration: float, _body: Node2D) -> void:
	if _is_game_over or _in_level_break:
		return
	if _powerups and _powerups.has_method("activate"):
		_powerups.activate(type, duration)


func _on_powerup_started(type: int, remaining: float) -> void:
	print("[Game] Power-up start type=", type, " remaining=", remaining)
	# Extra liv (type 3) från power-up → ogiltiggör Raw
	if type == 3:
		_run_used_any_extra_life = true
	_ach_report_powerup(type)
	_analytics_powerup(type)
	_audio_powerup()
	if _level_banner and _level_banner.has_method("show_message"):
		match type:
			0:
				_level_banner.show_message("MAGNET!")
			1:
				_level_banner.show_message("SHIELD!")
			2:
				_level_banner.show_message("2x COINS!")
			3:
				_level_banner.show_message("EXTRA LIFE!")
			_:
				pass


func _on_powerup_ended(type: int) -> void:
	print("[Game] Power-up slut type=", type)
	if type == 3 and _level_banner and _level_banner.has_method("show_message"):
		_level_banner.show_message("LIFE USED!")


func _on_extra_life_used(_remaining: int) -> void:
	_run_used_any_extra_life = true


func _on_player_died() -> void:
	if _is_game_over:
		return
	_is_game_over = true
	_update_score_from_distance()

	# Avbryt break / ramp / power-ups rent
	_cancel_ramp()
	_in_level_break = false
	if _powerups:
		if _powerups.has_method("set_paused"):
			_powerups.set_paused(false)
		if _powerups.has_method("clear_all"):
			_powerups.clear_all()
	if _level_complete and _level_complete.has_method("hide_screen"):
		_level_complete.hide_screen()

	# Scoreboards: uppdatera rätt listor beroende på run-regler
	var records: Dictionary = _save_submit_run_score(current_score)
	var is_record: bool = records.get("raw", false) or records.get("session", false) or records.get("absolute", false)
	_analytics_highscores(records, current_score)

	var level_now := 1
	if _level_manager and "current_level" in _level_manager:
		level_now = int(_level_manager.current_level)

	_analytics_death({
		"cause": "obstacle",
		"level": level_now,
		"distance": int(distance_traveled / 10.0),
		"distance_px": distance_traveled,
		"score": current_score,
		"run_coins": current_coins,
		"used_any_extra_life": _run_used_any_extra_life,
		"used_meta_extra_life": _run_used_meta_extra_life,
		"highscore_records": records,
	})
	_analytics_run_end({
		"score": current_score,
		"distance": int(distance_traveled / 10.0),
		"level": level_now,
		"reason": "death",
	})

	_ach_report_death()
	_ach_report_run_end(current_score, distance_traveled / 10.0)

	_stop_world()
	# Interstitial före DeathScreen (mock delay om ingen plugin)
	_pending_death_is_record = is_record
	_show_interstitial_then_death()
	print("[Game] Död — score=", current_score,
		" any_life=", _run_used_any_extra_life, " meta_life=", _run_used_meta_extra_life,
		" records=", records)


func _stop_world() -> void:
	if _level_manager and _level_manager.has_method("stop_run"):
		_level_manager.stop_run()

	world_speed = 0.0
	_sync_speed_to_player()
	_apply_speed_to_world()

	if _player and _player.has_method("set_controls_locked"):
		_player.set_controls_locked(true)

	if _scroller and _scroller.has_method("set_paused"):
		_scroller.set_paused(true)

	if _obstacle_spawner:
		if _obstacle_spawner.has_method("stop_spawning"):
			_obstacle_spawner.stop_spawning()
		if _obstacle_spawner.has_method("set_obstacles_paused"):
			_obstacle_spawner.set_obstacles_paused(true)

	if _coin_spawner:
		if _coin_spawner.has_method("stop_spawning"):
			_coin_spawner.stop_spawning()
		if _coin_spawner.has_method("set_coins_paused"):
			_coin_spawner.set_coins_paused(true)

	if _powerup_spawner:
		if _powerup_spawner.has_method("stop_spawning"):
			_powerup_spawner.stop_spawning()
		if _powerup_spawner.has_method("set_powerups_paused"):
			_powerup_spawner.set_powerups_paused(true)


func _show_death_screen(is_new_record: bool = false) -> void:
	_ad_continue_used_this_death = false
	if _death_screen and _death_screen.has_method("show_results"):
		_death_screen.show_results(
			current_score,
			current_coins,
			distance_traveled,
			_bank_total(),
			_highscore(),
			is_new_record
		)


func _show_interstitial_then_death() -> void:
	var am := _ad_node()
	if am and am.has_method("should_show_interstitial_on_death") and am.should_show_interstitial_on_death():
		if am.has_method("show_interstitial"):
			am.show_interstitial(Callable(self, "_on_interstitial_closed_show_death"))
			return
	_show_death_screen(_pending_death_is_record)


func _on_interstitial_closed_show_death() -> void:
	_show_death_screen(_pending_death_is_record)


func _ad_node() -> Node:
	return get_node_or_null("/root/AdManager")


# ===========================================================================
# Rewarded ads (DeathScreen)
# ===========================================================================

func _on_reward_extra_life_requested() -> void:
	var am := _ad_node()
	if am == null or not am.has_method("show_rewarded_extra_life"):
		_death_reward_failed()
		return
	am.show_rewarded_extra_life(
		Callable(self, "_on_rewarded_extra_life_earned"),
		Callable(self, "_on_rewarded_ad_closed_no_claim")
	)


func _on_reward_double_coins_requested() -> void:
	var am := _ad_node()
	if am == null or not am.has_method("show_rewarded_double_coins"):
		_death_reward_failed()
		return
	am.show_rewarded_double_coins(
		Callable(self, "_on_rewarded_double_coins_earned"),
		Callable(self, "_on_rewarded_ad_closed_no_claim")
	)


func _on_rewarded_extra_life_earned(_reward_type: String, _amount: int) -> void:
	print("[Game] Rewarded: extra liv — fortsätter run")
	_ad_continue_used_this_death = true
	_run_used_any_extra_life = true
	if _death_screen and _death_screen.has_method("mark_extra_life_claimed"):
		_death_screen.mark_extra_life_claimed()
	_continue_run_after_ad()


func _on_rewarded_double_coins_earned(_reward_type: String, _amount: int) -> void:
	# Mynt sparades redan vid plock — ge samma belopp igen till banken.
	var bonus: int = current_coins
	if bonus > 0:
		_save_add_coins(bonus)
		current_coins += bonus
		_coin_score_bonus += score_per_coin * bonus
		_update_score_from_distance()
		_ach_report_coins(bonus)
		_analytics_coins(bonus)
	print("[Game] Rewarded: dubbla mynt +", bonus, " → run ", current_coins, " bank ", _bank_total())
	if _death_screen and _death_screen.has_method("mark_double_coins_claimed"):
		_death_screen.mark_double_coins_claimed(current_coins, _bank_total())
	_update_hud()


func _on_rewarded_ad_closed_no_claim() -> void:
	# Om extra liv redan claimats har death screen stängts — gör inget.
	if _ad_continue_used_this_death:
		return
	# Lås upp knappar om annons stängdes utan belöning (mock ger alltid reward före closed).
	if _death_screen and _death_screen.has_method("set_reward_busy"):
		_death_screen.set_reward_busy(false)


func _death_reward_failed() -> void:
	if _death_screen and _death_screen.has_method("set_reward_busy"):
		_death_screen.set_reward_busy(false)
	print("[Game] Rewarded misslyckades / AdManager saknas")


## Fortsätt samma run efter rewarded extra liv (ingen full restart).
func _continue_run_after_ad() -> void:
	_is_game_over = false
	_in_level_break = false
	_cancel_ramp()

	if _death_screen and _death_screen.has_method("hide_screen"):
		_death_screen.hide_screen()

	# Rensa hinder nära spelaren så man inte dör omedelbart
	if _obstacle_spawner and _obstacle_spawner.has_method("clear_active"):
		_obstacle_spawner.clear_active()

	if _player:
		if _player.has_method("revive_from_ad"):
			_player.revive_from_ad(2.0)
		else:
			if "is_dead" in _player:
				_player.is_dead = false
		if _player.has_method("set_controls_locked"):
			_player.set_controls_locked(false)

	# Återuppta level-timer på samma nivå
	if _level_manager and _level_manager.has_method("resume_run"):
		_level_manager.resume_run()
		if _level_manager.has_method("get_current_speed"):
			world_speed = float(_level_manager.get_current_speed())
	_sync_speed_to_player()
	_apply_speed_to_world()

	if _scroller and _scroller.has_method("set_paused"):
		_scroller.set_paused(false)

	if _obstacle_spawner:
		if _obstacle_spawner.has_method("set_obstacles_paused"):
			_obstacle_spawner.set_obstacles_paused(false)
		if _obstacle_spawner.has_method("start_spawning"):
			_obstacle_spawner.start_spawning()

	if _coin_spawner:
		if _coin_spawner.has_method("set_coins_paused"):
			_coin_spawner.set_coins_paused(false)
		if _coin_spawner.has_method("start_spawning"):
			_coin_spawner.start_spawning()

	if _powerup_spawner:
		if _powerup_spawner.has_method("set_powerups_paused"):
			_powerup_spawner.set_powerups_paused(false)
		if _powerup_spawner.has_method("start_spawning"):
			_powerup_spawner.start_spawning()

	if _powerups and _powerups.has_method("set_paused"):
		_powerups.set_paused(false)

	if _level_banner and _level_banner.has_method("show_message"):
		_level_banner.show_message("CONTINUED!")

	_update_hud()
	print("[Game] Fortsatt efter rewarded — score=", current_score, " coins=", current_coins)


# ===========================================================================
# Upgrades + SaveManager
# ===========================================================================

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


func _on_skin_changed(skin_id: String) -> void:
	_apply_skin_to_player(skin_id)
	print("[Game] skin bytt till ", skin_id)


func _apply_equipped_skin() -> void:
	_apply_skin_to_player(_equipped_skin_id())


func _apply_skin_to_player(skin_id: String) -> void:
	if _player and _player.has_method("apply_skin"):
		_player.apply_skin(skin_id)


func _apply_settings_from_save() -> void:
	var sm := _save_node()
	if sm == null:
		return
	if sm.has_method("apply_settings"):
		sm.apply_settings()
	if _player and _player.has_method("set_control_scheme") and sm.has_method("get_control_type"):
		_player.set_control_scheme(str(sm.get_control_type()))


func _equipped_skin_id() -> String:
	var sm := _save_node()
	if sm and sm.has_method("get_equipped_skin"):
		return str(sm.get_equipped_skin())
	return "default"


func _on_upgrade_purchased(upgrade_id: String, new_level: int) -> void:
	print("[Game] Upgrade köpt: ", upgrade_id, " → ", new_level)
	_apply_upgrades_from_save()
	# Om vi är mitt i en run (level break): uppdatera world_speed bas om level 1 speed
	if not _is_game_over and _level_manager and "current_level" in _level_manager:
		if int(_level_manager.current_level) == 1 or not _is_ramping:
			# Sätt om hastighetstabell via base_speed; spelet använder get_speed_for_level
			if not _in_level_break and not _is_game_over:
				var spd: float = float(_level_manager.get_current_speed()) if _level_manager.has_method("get_current_speed") else world_speed
				world_speed = spd
				_apply_speed_to_world()
	_update_hud()


## Läser SaveManager-nivåer och sätter LevelManager / PowerUpController / mynt.
func _apply_upgrades_from_save() -> void:
	var sm := _save_node()
	var lv_speed := 0
	var lv_magnet := 0
	var lv_shield := 0
	var lv_coin := 0
	if sm and sm.has_method("get_upgrade_level"):
		lv_speed = int(sm.get_upgrade_level("run_speed"))
		lv_magnet = int(sm.get_upgrade_level("magnet_duration"))
		lv_shield = int(sm.get_upgrade_level("shield_duration"))
		lv_coin = int(sm.get_upgrade_level("coin_value"))

	# Start-hastighet
	if _level_manager and "base_speed" in _level_manager:
		_level_manager.base_speed = base_level_speed + float(lv_speed) * UpgradeCatalog.effect_per_level("run_speed")

	# Power-up tider
	if _powerups:
		if "default_magnet_duration" in _powerups:
			_powerups.default_magnet_duration = base_magnet_duration + float(lv_magnet) * UpgradeCatalog.effect_per_level("magnet_duration")
		if "default_shield_duration" in _powerups:
			_powerups.default_shield_duration = base_shield_duration + float(lv_shield) * UpgradeCatalog.effect_per_level("shield_duration")

	# Mynt-värde: bonus per plock + mer poäng per mynt
	_coin_pickup_bonus = lv_coin
	score_per_coin = base_score_per_coin + lv_coin * 5

	print("[Game] upgrades applied — speed+", lv_speed, " magnet+", lv_magnet,
		" shield+", lv_shield, " coin+", lv_coin)


func _save_node() -> Node:
	return get_node_or_null("/root/SaveManager")


func _ach() -> Node:
	return get_node_or_null("/root/AchievementManager")


func _ach_report_coins(amount: int) -> void:
	var am := _ach()
	if am and am.has_method("report_coins_gained"):
		am.report_coins_gained(amount)


func _ach_report_death() -> void:
	var am := _ach()
	if am and am.has_method("report_death"):
		am.report_death()


func _ach_report_level(level: int) -> void:
	var am := _ach()
	if am and am.has_method("report_level_reached"):
		am.report_level_reached(level)


func _ach_report_powerup(type: int) -> void:
	var am := _ach()
	if am and am.has_method("report_powerup"):
		am.report_powerup(type)


func _ach_report_run_end(score: int, distance_display: float) -> void:
	var am := _ach()
	if am and am.has_method("report_run_end"):
		am.report_run_end(score, distance_display)


# ===========================================================================
# Analytics
# ===========================================================================

func _analytics() -> Node:
	return get_node_or_null("/root/AnalyticsManager")


func _analytics_screen(name: String) -> void:
	var a := _analytics()
	if a and a.has_method("set_screen"):
		a.set_screen(name)


func _analytics_run_start() -> void:
	var a := _analytics()
	if a and a.has_method("log_run_start"):
		a.log_run_start({
			"skin": _equipped_skin_id(),
			"bank": _bank_total(),
		})


func _analytics_run_end(meta: Dictionary) -> void:
	var a := _analytics()
	if a and a.has_method("log_run_end"):
		a.log_run_end(meta)


func _analytics_death(payload: Dictionary) -> void:
	var a := _analytics()
	if a and a.has_method("log_death"):
		a.log_death(payload)


func _analytics_powerup(type: int) -> void:
	var a := _analytics()
	if a and a.has_method("log_powerup"):
		a.log_powerup(type)


func _analytics_level(level: int, speed: float) -> void:
	var a := _analytics()
	if a and a.has_method("log_level_reached"):
		a.log_level_reached(level, speed)


func _analytics_level_complete(level: int) -> void:
	var a := _analytics()
	if a and a.has_method("log_level_complete"):
		a.log_level_complete(level)


func _analytics_coins(amount: int) -> void:
	var a := _analytics()
	if a and a.has_method("log_coins"):
		a.log_coins(amount, current_coins, _bank_total())


func _analytics_play_again() -> void:
	var a := _analytics()
	if a and a.has_method("log_play_again"):
		a.log_play_again()


func _analytics_quit_menu(from: String) -> void:
	var a := _analytics()
	if a and a.has_method("log_quit_to_menu"):
		a.log_quit_to_menu(from)


func _analytics_highscores(records: Dictionary, score: int) -> void:
	var a := _analytics()
	if a == null or not a.has_method("log_highscore"):
		return
	for board in records.keys():
		if records[board]:
			a.log_highscore(str(board), score, true)


func _audio() -> Node:
	return get_node_or_null("/root/AudioManager")


func _audio_coin() -> void:
	var a := _audio()
	if a and a.has_method("play_coin"):
		a.play_coin()


func _audio_powerup() -> void:
	var a := _audio()
	if a and a.has_method("play_powerup"):
		a.play_powerup()


func _bank_total() -> int:
	var sm := _save_node()
	if sm == null:
		return 0
	if sm.has_method("get_total_coins"):
		return int(sm.get_total_coins())
	return int(sm.get("total_coins")) if "total_coins" in sm else 0


func _highscore() -> int:
	## DeathScreen "highscore" = Absolute (högsta ever)
	var sm := _save_node()
	if sm == null:
		return 0
	if sm.has_method("get_highscore_absolute"):
		return int(sm.get_highscore_absolute())
	if sm.has_method("get_highscore_raw"):
		return int(sm.get_highscore_raw())
	return 0


func _save_add_coins(amount: int) -> void:
	var sm := _save_node()
	if sm and sm.has_method("add_coins"):
		sm.add_coins(amount)


func _save_submit_run_score(score: int) -> Dictionary:
	var sm := _save_node()
	if sm and sm.has_method("submit_run_score"):
		return sm.submit_run_score(score, _run_used_any_extra_life, _run_used_meta_extra_life)
	# Fallback
	if sm and sm.has_method("try_set_highscore_raw"):
		var r: bool = bool(sm.try_set_highscore_raw(score))
		return {"raw": r, "session": r, "absolute": r}
	return {"raw": false, "session": false, "absolute": false}


## Hook för framtida köpta start-liv (meta). Sätter Session-flagga.
func _apply_meta_start_lives() -> void:
	# extra_start_life-upgrade finns inte aktivt än — behåll hook.
	var sm := _save_node()
	if sm and sm.has_method("get_upgrade_level"):
		var meta_lives: int = int(sm.get_upgrade_level("extra_start_life"))
		if meta_lives > 0:
			_run_used_meta_extra_life = true
			_run_used_any_extra_life = true
			# Ge liv via PowerUpController om API finns
			if _powerups and _powerups.has_method("activate"):
				for i in meta_lives:
					_powerups.activate(3, 0.0) # EXTRA_LIFE


# ===========================================================================
# Restart
# ===========================================================================

func _on_play_again() -> void:
	_analytics_play_again()
	# Valfritt: interstitial kan även visas här om man vill (nu: före DeathScreen).
	if restart_via_scene_reload:
		get_tree().reload_current_scene()
	else:
		_restart_soft()


func _restart_soft() -> void:
	if _death_screen and _death_screen.has_method("hide_screen"):
		_death_screen.hide_screen()
	if _level_complete and _level_complete.has_method("hide_screen"):
		_level_complete.hide_screen()

	if _obstacle_spawner and _obstacle_spawner.has_method("clear_active"):
		_obstacle_spawner.clear_active()
	if _coin_spawner and _coin_spawner.has_method("clear_active"):
		_coin_spawner.clear_active()
	if _powerup_spawner and _powerup_spawner.has_method("clear_active"):
		_powerup_spawner.clear_active()
	if _powerups and _powerups.has_method("clear_all"):
		_powerups.clear_all()

	if _player:
		if "is_dead" in _player:
			_player.is_dead = false
		if "lane" in _player:
			_player.lane = 1
		if _player.has_method("set_lane_positions"):
			_player.set_lane_positions(_player.lane_positions)
		var mid_x: float = 0.0
		if "lane_positions" in _player and _player.lane_positions.size() > 1:
			mid_x = float(_player.lane_positions[1])
		_player.global_position = Vector2(mid_x, 52.0)
		if "velocity" in _player:
			_player.velocity = Vector2.ZERO

	_start_run()
	_update_hud()
	print("[Game] Soft reset")


func _on_menu_pressed() -> void:
	print("[Game] Till meny → MainMenu")
	_analytics_quit_menu("game")
	get_tree().change_scene_to_file("res://scenes/menus/MainMenu.tscn")
