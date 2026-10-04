extends Node
class_name PowerUpController3D
## 3D-side power-up state. Same effects as 2D PowerUpController.
## Uses PowerUp.Type ints: MAGNET=0 SHIELD=1 DOUBLE=2 EXTRA_LIFE=3 TIMESTOP=4 SPEEDBOOST=5.

signal powerup_started(type: int, duration: float)
signal powerup_ended(type: int)
signal powerup_tick(type: int, remaining: float)
signal extra_lives_changed(count: int)

@export var default_magnet_duration: float = 8.0
@export var default_shield_duration: float = 9.0
@export var default_double_coins_duration: float = 10.0
@export var default_speedboost_duration: float = 10.0
## Modest run-speed while boosted (not stacked into LevelManager).
@export var speedboost_speed_mul: float = 1.22
## Battery pickup recharge while boosted (1.5–2×).
@export var speedboost_battery_mul: float = 1.75
@export var max_extra_lives: int = 1

var _timers: Dictionary = {}
var extra_lives: int = 0
var _player: Node3D = null
var _coins_root: Node3D = null
var _shield_hit_connected: bool = false
var _extra_life_used_connected: bool = false
var _paused: bool = false


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	if _paused or _timers.is_empty():
		return
	var ended: Array = []
	for type in _timers.keys():
		_timers[type] = float(_timers[type]) - delta
		powerup_tick.emit(int(type), maxf(float(_timers[type]), 0.0))
		if float(_timers[type]) <= 0.0:
			ended.append(type)
	for type in ended:
		_end_effect(int(type))


func setup_refs(player: Node3D, coins_root: Node3D) -> void:
	_player = player
	_coins_root = coins_root
	_connect_player_signals()


func set_paused(value: bool) -> void:
	_paused = value


func activate(type: int, duration: float = -1.0) -> void:
	if type == PowerUp.Type.EXTRA_LIFE:
		_grant_extra_life()
		return
	# TimeStop is inventory on Game3D — not a timed buff here
	if type == PowerUp.Type.TIMESTOP or type == 4:
		return

	var dur: float = duration
	if type == PowerUp.Type.MAGNET or type == PowerUp.Type.SHIELD \
			or type == PowerUp.Type.DOUBLE_COINS or type == PowerUp.Type.SPEEDBOOST:
		dur = _default_duration(type)
	elif dur < 0.0:
		dur = _default_duration(type)
	if dur <= 0.0:
		return

	if _timers.has(type):
		_timers[type] = float(_timers[type]) + dur
	else:
		_timers[type] = dur
		_apply_effect_start(type)

	if type == PowerUp.Type.SHIELD:
		_apply_shield(true)

	powerup_started.emit(type, float(_timers[type]))
	if _player and _player.has_method("set_powerup_visual"):
		_player.set_powerup_visual(type, true)
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[PowerUpController3D] ", _type_name(type), " active ", "%.1f" % float(_timers[type]), "s")


func is_active(type: int) -> bool:
	if type == PowerUp.Type.EXTRA_LIFE:
		return extra_lives > 0
	return _timers.has(type) and float(_timers[type]) > 0.0


func get_remaining(type: int) -> float:
	if type == PowerUp.Type.EXTRA_LIFE:
		return float(extra_lives)
	if not _timers.has(type):
		return 0.0
	return maxf(float(_timers[type]), 0.0)


func get_extra_lives() -> int:
	return extra_lives


func get_coin_multiplier() -> int:
	return 2 if is_active(PowerUp.Type.DOUBLE_COINS) else 1


func get_run_speed_multiplier() -> float:
	return speedboost_speed_mul if is_active(PowerUp.Type.SPEEDBOOST) else 1.0


func get_battery_recharge_multiplier() -> float:
	return speedboost_battery_mul if is_active(PowerUp.Type.SPEEDBOOST) else 1.0


## 2× on (base + Charge Boost). SpeedBoost's own recharge multiplier is separate.
func get_double_charge_multiplier() -> float:
	return 2.0 if is_active(PowerUp.Type.DOUBLE_COINS) else 1.0


func get_hud_status() -> String:
	var parts: PackedStringArray = []
	if extra_lives > 0:
		parts.append("LIFE %d" % extra_lives)
	for type in [PowerUp.Type.MAGNET, PowerUp.Type.SHIELD, PowerUp.Type.DOUBLE_COINS, PowerUp.Type.SPEEDBOOST]:
		if not is_active(type):
			continue
		# Double Coins has its own icon + timer. Don't also print "2× BOOST" here.
		if type == PowerUp.Type.DOUBLE_COINS:
			continue
		var remaining: float = get_remaining(type)
		var name := _type_name(type)
		if type == PowerUp.Type.SPEEDBOOST:
			name = "BOOST"
		# End warning last 2 seconds
		if remaining <= 2.0:
			parts.append("%s %.0fs!" % [name, remaining])
		else:
			parts.append("%s %.0fs" % [name, remaining])
	return " · ".join(parts)


func clear_all() -> void:
	var keys: Array = _timers.keys().duplicate()
	for type in keys:
		_end_effect(int(type))
	_timers.clear()
	_apply_shield(false)
	extra_lives = 0
	if _player and _player.has_method("clear_extra_lives"):
		_player.clear_extra_lives()
	extra_lives_changed.emit(0)


## Fas 56: range and pull grow with the level: 1 + 0.08 * (level - 1), capped at MAGNET_SCALE_CAP.
## Duration is not touched. Game3D pushes the level through set_magnet_level().
const MAGNET_SCALE_PER_LEVEL: float = 0.08
const MAGNET_SCALE_CAP: float = 2.0
var magnet_level: int = 1
## QA only (--qa-magnet-legacy): the 0.2.11 behaviour (no scaling, no scroll compensation).
var magnet_legacy: bool = false


func magnet_scale() -> float:
	if magnet_legacy:
		return 1.0
	return minf(1.0 + MAGNET_SCALE_PER_LEVEL * float(maxi(magnet_level, 1) - 1), MAGNET_SCALE_CAP)


func set_magnet_level(level: int) -> void:
	var changed: bool = level != magnet_level
	magnet_level = maxi(level, 1)
	if changed and is_active(PowerUp.Type.MAGNET):
		apply_magnet_to_active()


func _bind_magnet(coin: Node) -> void:
	coin.set_magnet_target(_player, magnet_scale(), not magnet_legacy)


func on_coin_spawned(coin: Node) -> void:
	if not is_active(PowerUp.Type.MAGNET):
		return
	if coin != null and coin.has_method("set_magnet_target") and _player != null:
		_bind_magnet(coin)


func apply_magnet_to_active() -> void:
	if _coins_root == null or _player == null:
		return
	for c in _coins_root.get_children():
		if c.has_method("set_magnet_target") and c.has_method("is_active") and c.is_active():
			_bind_magnet(c)


func clear_magnet_on_active() -> void:
	if _coins_root == null:
		return
	for c in _coins_root.get_children():
		if c.has_method("clear_magnet_target"):
			c.clear_magnet_target()


func _grant_extra_life() -> void:
	var granted := false
	if _player and _player.has_method("add_extra_life"):
		granted = bool(_player.add_extra_life())
		if _player.has_method("get_extra_lives"):
			extra_lives = int(_player.get_extra_lives())
	else:
		if extra_lives < max_extra_lives:
			extra_lives += 1
			granted = true
	if not granted:
		powerup_started.emit(PowerUp.Type.EXTRA_LIFE, float(extra_lives))
		return
	extra_lives_changed.emit(extra_lives)
	powerup_started.emit(PowerUp.Type.EXTRA_LIFE, float(extra_lives))


func _apply_effect_start(type: int) -> void:
	match type:
		PowerUp.Type.MAGNET:
			apply_magnet_to_active()
		PowerUp.Type.SHIELD:
			_apply_shield(true)
		_:
			pass


func _end_effect(type: int) -> void:
	_timers.erase(type)
	match type:
		PowerUp.Type.MAGNET:
			clear_magnet_on_active()
		PowerUp.Type.SHIELD:
			_apply_shield(false)
		_:
			pass
	if _player and _player.has_method("set_powerup_visual"):
		_player.set_powerup_visual(type, false)
	powerup_ended.emit(type)


func _apply_shield(enabled: bool) -> void:
	if _player and _player.has_method("set_shield_active"):
		_player.set_shield_active(enabled)
	elif _player and "has_shield" in _player:
		_player.has_shield = enabled


func _connect_player_signals() -> void:
	if _player == null:
		return
	if not _shield_hit_connected and _player.has_signal("shield_hit"):
		_player.shield_hit.connect(_on_player_shield_hit)
		_shield_hit_connected = true
	if not _extra_life_used_connected and _player.has_signal("extra_life_used"):
		_player.extra_life_used.connect(_on_player_extra_life_used)
		_extra_life_used_connected = true


func _on_player_shield_hit() -> void:
	if is_active(PowerUp.Type.SHIELD):
		_end_effect(PowerUp.Type.SHIELD)
	else:
		_apply_shield(false)


func _on_player_extra_life_used(remaining: int) -> void:
	extra_lives = remaining
	extra_lives_changed.emit(extra_lives)
	powerup_ended.emit(PowerUp.Type.EXTRA_LIFE)


func _default_duration(type: int) -> float:
	match type:
		PowerUp.Type.MAGNET:
			return default_magnet_duration
		PowerUp.Type.SHIELD:
			return default_shield_duration
		PowerUp.Type.DOUBLE_COINS:
			return default_double_coins_duration
		PowerUp.Type.SPEEDBOOST:
			return default_speedboost_duration
		_:
			return 0.0


func _type_name(type: int) -> String:
	if ClassDB.class_exists("PowerUp") or true:
		return PowerUp.type_name(type as PowerUp.Type)
	return str(type)
