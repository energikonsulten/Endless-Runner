extends Node
class_name PowerUpController
## Håller aktiva power-up-effekter.
## Magnet, Sköld, DoubleCoins (timers) + Extra liv (räknare, max 1).

signal powerup_started(type: int, duration: float)
signal powerup_ended(type: int)
signal powerup_tick(type: int, remaining: float)
## extra_lives ändrades (plock / förbrukning / clear)
signal extra_lives_changed(count: int)

@export var default_magnet_duration: float = 8.0
@export var default_shield_duration: float = 9.0
@export var default_double_coins_duration: float = 10.0

## Design: max 1 extra liv samtidigt (casual, undviker stack-odödlighet).
@export var max_extra_lives: int = 1

@export var player_path: NodePath
@export var coin_spawner_path: NodePath

## type (int) -> remaining seconds (tidsbaserade power-ups)
var _timers: Dictionary = {}

## Sessionens extra liv (nollställs vid clear_all / ny run)
var extra_lives: int = 0

var _player: Node2D = null
var _coin_spawner: Node = null
var _shield_hit_connected: bool = false
var _extra_life_used_connected: bool = false
var _paused: bool = false


func _ready() -> void:
	set_process(true)
	if player_path != NodePath(""):
		_player = get_node_or_null(player_path) as Node2D
	if coin_spawner_path != NodePath(""):
		_coin_spawner = get_node_or_null(coin_spawner_path)
	_connect_player_signals()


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


# ===========================================================================
# Publik API
# ===========================================================================

func setup_refs(player: Node2D, coin_spawner: Node) -> void:
	_player = player
	_coin_spawner = coin_spawner
	_connect_player_signals()


func set_paused(value: bool) -> void:
	_paused = value


## Aktivera / förnya. EXTRA_LIFE ger +1 liv (max max_extra_lives).
## Magnet/Sköld/2x använder alltid uppgraderade default-tider (inte scenens hårdkodade).
func activate(type: int, duration: float = -1.0) -> void:
	# --- Extra liv: omedelbar, ingen timer ---
	if type == PowerUp.Type.EXTRA_LIFE:
		_grant_extra_life()
		return

	var dur: float = duration
	# Tidsbaserade power-ups: alltid default (Game sätter defaults från upgrades)
	if type == PowerUp.Type.MAGNET or type == PowerUp.Type.SHIELD or type == PowerUp.Type.DOUBLE_COINS:
		dur = _default_duration(type)
	elif dur < 0.0:
		dur = _default_duration(type)
	if dur <= 0.0:
		return

	var was_active: bool = _timers.has(type)
	if was_active:
		_timers[type] = float(_timers[type]) + dur
	else:
		_timers[type] = dur
		_apply_effect_start(type)

	if type == PowerUp.Type.SHIELD:
		_apply_shield(true)

	powerup_started.emit(type, float(_timers[type]))
	print("[PowerUpController] ", PowerUp.type_name(type as PowerUp.Type),
		" aktiv ", "%.1f" % float(_timers[type]), "s")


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


func clear_all() -> void:
	var keys: Array = _timers.keys().duplicate()
	for type in keys:
		_end_effect(int(type))
	_timers.clear()
	_apply_shield(false)
	_set_extra_lives(0)
	if _player and _player.has_method("clear_extra_lives"):
		_player.clear_extra_lives()


func on_coin_spawned(coin: Node) -> void:
	if not is_active(PowerUp.Type.MAGNET):
		return
	if coin != null and coin.has_method("set_magnet_target") and _player != null:
		coin.set_magnet_target(_player)


func get_hud_status() -> String:
	var parts: PackedStringArray = []
	if extra_lives > 0:
		parts.append("LIFE %d" % extra_lives)
	if is_active(PowerUp.Type.MAGNET):
		parts.append("MAGNET %.0fs" % get_remaining(PowerUp.Type.MAGNET))
	if is_active(PowerUp.Type.SHIELD):
		parts.append("SHIELD %.0fs" % get_remaining(PowerUp.Type.SHIELD))
	if is_active(PowerUp.Type.DOUBLE_COINS):
		parts.append("2x COINS %.0fs" % get_remaining(PowerUp.Type.DOUBLE_COINS))
	return " · ".join(parts)


func get_coin_multiplier() -> int:
	if is_active(PowerUp.Type.DOUBLE_COINS):
		return 2
	return 1


# ===========================================================================
# Extra liv
# ===========================================================================

func _grant_extra_life() -> void:
	## Player är source of truth för extra_lives under run.
	var granted: bool = false
	if _player and _player.has_method("add_extra_life"):
		granted = bool(_player.add_extra_life())
		if _player.has_method("get_extra_lives"):
			extra_lives = int(_player.get_extra_lives())
		elif "extra_lives" in _player:
			extra_lives = int(_player.extra_lives)
	else:
		var cap: int = max_extra_lives
		if extra_lives >= cap:
			granted = false
		else:
			extra_lives += 1
			granted = true

	if not granted:
		print("[PowerUpController] Extra liv redan max — ingen stack")
		powerup_started.emit(PowerUp.Type.EXTRA_LIFE, float(extra_lives))
		return

	extra_lives_changed.emit(extra_lives)
	powerup_started.emit(PowerUp.Type.EXTRA_LIFE, float(extra_lives))
	print("[PowerUpController] EXTRA LIV → ", extra_lives)


func _set_extra_lives(count: int) -> void:
	extra_lives = maxi(count, 0)
	extra_lives_changed.emit(extra_lives)


func _on_player_extra_life_used(remaining: int) -> void:
	extra_lives = remaining
	extra_lives_changed.emit(extra_lives)
	powerup_ended.emit(PowerUp.Type.EXTRA_LIFE)
	print("[PowerUpController] Extra liv använt — kvar ", remaining)


# ===========================================================================
# Effekt start/slut (tidsbaserade)
# ===========================================================================

func _apply_effect_start(type: int) -> void:
	match type:
		PowerUp.Type.MAGNET:
			_apply_magnet(true)
		PowerUp.Type.SHIELD:
			_apply_shield(true)
		PowerUp.Type.DOUBLE_COINS:
			print("[PowerUpController] 2x mynt aktiv")
		_:
			pass


func _end_effect(type: int) -> void:
	_timers.erase(type)
	match type:
		PowerUp.Type.MAGNET:
			_apply_magnet(false)
		PowerUp.Type.SHIELD:
			_apply_shield(false)
		PowerUp.Type.DOUBLE_COINS:
			print("[PowerUpController] 2x mynt av")
		_:
			pass
	powerup_ended.emit(type)
	print("[PowerUpController] slut: ", PowerUp.type_name(type as PowerUp.Type))


func _apply_magnet(enabled: bool) -> void:
	if _coin_spawner == null:
		return
	if enabled:
		if _player != null and _coin_spawner.has_method("apply_magnet_to_active"):
			_coin_spawner.apply_magnet_to_active(_player)
	else:
		if _coin_spawner.has_method("clear_magnet_on_active"):
			_coin_spawner.clear_magnet_on_active()


func _apply_shield(enabled: bool) -> void:
	if _player == null:
		return
	if _player.has_method("set_shield_active"):
		_player.set_shield_active(enabled)
	elif "has_shield" in _player:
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


func _default_duration(type: int) -> float:
	match type:
		PowerUp.Type.MAGNET:
			return default_magnet_duration
		PowerUp.Type.SHIELD:
			return default_shield_duration
		PowerUp.Type.DOUBLE_COINS:
			return default_double_coins_duration
		_:
			return 0.0
