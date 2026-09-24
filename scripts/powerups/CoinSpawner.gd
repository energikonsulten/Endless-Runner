extends Node2D
class_name CoinSpawner
## Spawnar mynt framför spelaren i filer som inte blockeras av hinder.
## Egen pool — krockar inte med ObstacleSpawner-logiken.

signal coin_spawned(coin: Node2D)
signal coin_collected(coin: Node2D, amount: int)
signal spawning_stopped

@export var coin_scene: PackedScene

@export var spawn_interval: float = 0.85
@export var spawn_interval_variance: float = 0.35
@export var initial_delay: float = 0.5
@export var spawn_y_offset: float = -640.0

## Minsta Y-avstånd till andra mynt
@export var min_coin_spacing: float = 140.0

## Minsta Y-avstånd till hinder i samma fil (undvik mynt "inuti" hinder)
@export var obstacle_clearance: float = 100.0

## Sannolikhet 0–1 att försöka spawna när timer tickar (luftigare bana)
@export_range(0.0, 1.0) var spawn_chance: float = 0.85

@export var lane_positions: Array[float] = [-160.0, 0.0, 160.0]

@export var pool_prewarm: int = 12
@export var pool_max_size: int = 40

var _scroll_speed: float = 380.0
var _running: bool = false
var _spawn_cooldown: float = 0.0
var _pool: Array[Node] = []
var _active: Array[Node] = []

@onready var _container: Node2D = $CoinContainer


func _ready() -> void:
	_ensure_container()
	_prewarm()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not _running:
		return

	for c in _active:
		if is_instance_valid(c) and c.has_method("set_scroll_speed"):
			c.set_scroll_speed(_scroll_speed)

	_spawn_cooldown -= delta
	if _spawn_cooldown <= 0.0:
		if randf() <= spawn_chance and _try_spawn():
			_spawn_cooldown = _next_interval()
		else:
			_spawn_cooldown = 0.2


# ===========================================================================
# Publik API
# ===========================================================================

func set_scroll_speed(speed: float) -> void:
	_scroll_speed = speed
	for c in _active:
		if is_instance_valid(c) and c.has_method("set_scroll_speed"):
			c.set_scroll_speed(speed)


func start_spawning() -> void:
	_running = true
	_spawn_cooldown = initial_delay
	print("[CoinSpawner] start — interval≈", spawn_interval, "s")


func stop_spawning() -> void:
	_running = false
	spawning_stopped.emit()
	print("[CoinSpawner] stoppad")


func is_spawning() -> bool:
	return _running


func set_coins_paused(value: bool) -> void:
	for c in _active:
		if is_instance_valid(c) and c.has_method("set_paused"):
			c.set_paused(value)


func clear_active() -> void:
	var snapshot := _active.duplicate()
	for c in snapshot:
		if is_instance_valid(c) and c.has_method("deactivate"):
			c.deactivate()
	_active.clear()


func get_active_count() -> int:
	return _active.size()


## Aktivera magnet på alla aktiva mynt (power-up senare).
func apply_magnet_to_active(target: Node2D) -> void:
	for c in _active:
		if is_instance_valid(c) and c.has_method("set_magnet_target"):
			c.set_magnet_target(target)


func clear_magnet_on_active() -> void:
	for c in _active:
		if is_instance_valid(c) and c.has_method("clear_magnet_target"):
			c.clear_magnet_target()


# ===========================================================================
# Spawn
# ===========================================================================

func _try_spawn() -> bool:
	if coin_scene == null:
		return false

	var player := _find_player()
	var spawn_y: float = spawn_y_offset
	if player:
		spawn_y = player.global_position.y + spawn_y_offset

	if not _has_coin_spacing(spawn_y):
		return false

	var lane: int = _pick_free_lane(spawn_y)
	if lane < 0:
		return false

	var coin: Node = _acquire()
	if coin == null:
		return false

	if "lane_positions" in coin:
		coin.lane_positions = lane_positions

	if coin.has_method("setup"):
		coin.setup(lane, spawn_y, _scroll_speed)

	if not _active.has(coin):
		_active.append(coin)

	coin_spawned.emit(coin)
	return true


## Välj fil utan närliggande hinder. Returnerar -1 om ingen ledig.
func _pick_free_lane(spawn_y: float) -> int:
	if lane_positions.is_empty():
		return -1

	var order: Array[int] = []
	for i in lane_positions.size():
		order.append(i)
	order.shuffle()

	for lane in order:
		if _is_lane_clear(lane, spawn_y):
			return lane
	return -1


func _is_lane_clear(lane: int, spawn_y: float) -> bool:
	var tree := get_tree()
	if tree == null:
		return true

	for node in tree.get_nodes_in_group("obstacles"):
		if not is_instance_valid(node):
			continue
		# Bara aktiva hinder
		if node.has_method("is_active") and not node.is_active():
			continue
		var obs_lane: int = int(node.get("lane")) if "lane" in node else -1
		if obs_lane != lane:
			continue
		if absf(node.global_position.y - spawn_y) < obstacle_clearance:
			return false
	return true


func _has_coin_spacing(spawn_y: float) -> bool:
	for c in _active:
		if not is_instance_valid(c):
			continue
		if absf(c.global_position.y - spawn_y) < min_coin_spacing:
			return false
	return true


func _next_interval() -> float:
	if spawn_interval_variance <= 0.0:
		return maxf(spawn_interval, 0.15)
	return maxf(spawn_interval + randf_range(-spawn_interval_variance, spawn_interval_variance), 0.2)


# ===========================================================================
# Pool
# ===========================================================================

func _prewarm() -> void:
	if coin_scene == null:
		return
	for i in pool_prewarm:
		var c := _instantiate()
		if c:
			_sleep_and_pool(c)


func _acquire() -> Node:
	while _pool.size() > 0:
		var c: Node = _pool.pop_back()
		if is_instance_valid(c):
			return c
	if _count_all() >= pool_max_size:
		push_warning("CoinSpawner: pool_max_size nådd")
		return null
	return _instantiate()


func _instantiate() -> Node:
	var c: Node = coin_scene.instantiate()
	if c.has_method("set_pooled"):
		c.set_pooled(true)
	_container.add_child(c)

	if c.has_signal("despawned"):
		c.despawned.connect(_on_coin_despawned.bind(c))
	if c.has_signal("collected"):
		c.collected.connect(_on_coin_collected_signal.bind(c))

	return c


func _sleep_and_pool(c: Node) -> void:
	if c.has_method("sleep_silent"):
		c.sleep_silent()
	_pool.append(c)


func _on_coin_despawned(c: Node) -> void:
	_active.erase(c)
	if not is_instance_valid(c):
		return
	if not _pool.has(c):
		_pool.append(c)


func _on_coin_collected_signal(amount: int, c: Node) -> void:
	# collected(amount) + bind(c) → (amount, c)
	coin_collected.emit(c, amount)


func _count_all() -> int:
	return _active.size() + _pool.size()


func _ensure_container() -> void:
	if _container == null:
		_container = Node2D.new()
		_container.name = "CoinContainer"
		add_child(_container)


func _find_player() -> Node2D:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("player") as Node2D
