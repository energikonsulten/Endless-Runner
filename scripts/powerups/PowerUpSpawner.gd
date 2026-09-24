extends Node2D
class_name PowerUpSpawner
## Spawnar power-ups (nu: Magnet). Pool per typ. Undviker hinder-filer.

signal powerup_spawned(powerup: Node2D)
signal powerup_collected(type: int, duration: float, body: Node2D)
signal spawning_stopped

@export var magnet_scene: PackedScene
@export var shield_scene: PackedScene ## Framtida
@export var double_coins_scene: PackedScene ## Framtida
@export var extra_life_scene: PackedScene ## Framtida

@export var enable_magnet: bool = true
@export var enable_shield: bool = false
@export var enable_double_coins: bool = false
@export var enable_extra_life: bool = false

## Relativa spawn-vikter (extra liv ska vara sällsynt)
@export var weight_magnet: float = 1.0
@export var weight_shield: float = 1.0
@export var weight_double_coins: float = 1.0
@export var weight_extra_life: float = 0.28

@export var spawn_interval: float = 6.0
@export var spawn_interval_variance: float = 2.5
@export var initial_delay: float = 4.0
@export var spawn_y_offset: float = -780.0
@export_range(0.0, 1.0) var spawn_chance: float = 0.55
@export var min_spacing: float = 320.0
@export var obstacle_clearance: float = 120.0

@export var lane_positions: Array[float] = [-160.0, 0.0, 160.0]
@export var pool_prewarm: int = 4
@export var pool_max_size: int = 16

var _scroll_speed: float = 380.0
var _running: bool = false
var _spawn_cooldown: float = 0.0
var _pools: Dictionary = {} # StringName -> Array
var _active: Array[Node] = []

@onready var _container: Node2D = $PowerUpContainer


func _ready() -> void:
	_ensure_container()
	_prewarm()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not _running:
		return

	for p in _active:
		if is_instance_valid(p) and p.has_method("set_scroll_speed"):
			p.set_scroll_speed(_scroll_speed)

	_spawn_cooldown -= delta
	if _spawn_cooldown <= 0.0:
		if randf() <= spawn_chance and _try_spawn():
			_spawn_cooldown = _next_interval()
		else:
			_spawn_cooldown = 0.4


# ===========================================================================
# Publik API
# ===========================================================================

func set_scroll_speed(speed: float) -> void:
	_scroll_speed = speed
	for p in _active:
		if is_instance_valid(p) and p.has_method("set_scroll_speed"):
			p.set_scroll_speed(speed)


func start_spawning() -> void:
	_running = true
	_spawn_cooldown = initial_delay
	print("[PowerUpSpawner] start")


func stop_spawning() -> void:
	_running = false
	spawning_stopped.emit()


func set_powerups_paused(value: bool) -> void:
	for p in _active:
		if is_instance_valid(p) and p.has_method("set_paused"):
			p.set_paused(value)


func clear_active() -> void:
	var snapshot := _active.duplicate()
	for p in snapshot:
		if is_instance_valid(p) and p.has_method("deactivate"):
			p.deactivate()
	_active.clear()


func get_active_count() -> int:
	return _active.size()


# ===========================================================================
# Spawn
# ===========================================================================

func _try_spawn() -> bool:
	var type_key: StringName = _pick_type()
	if type_key == &"":
		return false

	var player := _find_player()
	var spawn_y: float = spawn_y_offset
	if player:
		spawn_y = player.global_position.y + spawn_y_offset

	if not _has_spacing(spawn_y):
		return false

	var lane: int = _pick_free_lane(spawn_y)
	if lane < 0:
		return false

	var pup: Node = _acquire(type_key)
	if pup == null:
		return false

	if "lane_positions" in pup:
		pup.lane_positions = lane_positions
	if pup.has_method("setup"):
		pup.setup(lane, spawn_y, _scroll_speed)

	if not _active.has(pup):
		_active.append(pup)

	powerup_spawned.emit(pup)
	return true


func _pick_type() -> StringName:
	## Viktad slump — extra liv har lägre weight_extra_life
	var options: Array[StringName] = []
	var weights: Array[float] = []
	if enable_magnet and magnet_scene:
		options.append(&"magnet")
		weights.append(weight_magnet)
	if enable_shield and shield_scene:
		options.append(&"shield")
		weights.append(weight_shield)
	if enable_double_coins and double_coins_scene:
		options.append(&"double")
		weights.append(weight_double_coins)
	if enable_extra_life and extra_life_scene:
		options.append(&"life")
		weights.append(weight_extra_life)
	if options.is_empty():
		return &""

	var total: float = 0.0
	for w in weights:
		total += maxf(w, 0.0)
	if total <= 0.0:
		return options[randi() % options.size()]

	var r: float = randf() * total
	var acc: float = 0.0
	for i in options.size():
		acc += maxf(weights[i], 0.0)
		if r <= acc:
			return options[i]
	return options[options.size() - 1]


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
		if node.has_method("is_active") and not node.is_active():
			continue
		var obs_lane: int = int(node.get("lane")) if "lane" in node else -1
		if obs_lane != lane:
			continue
		if absf(node.global_position.y - spawn_y) < obstacle_clearance:
			return false
	return true


func _has_spacing(spawn_y: float) -> bool:
	for p in _active:
		if not is_instance_valid(p):
			continue
		if absf(p.global_position.y - spawn_y) < min_spacing:
			return false
	return true


func _next_interval() -> float:
	if spawn_interval_variance <= 0.0:
		return maxf(spawn_interval, 1.0)
	return maxf(spawn_interval + randf_range(-spawn_interval_variance, spawn_interval_variance), 1.5)


# ===========================================================================
# Pool
# ===========================================================================

func _prewarm() -> void:
	_pools[&"magnet"] = []
	_pools[&"shield"] = []
	_pools[&"double"] = []
	_pools[&"life"] = []
	if magnet_scene and enable_magnet:
		for i in pool_prewarm:
			var p := _instantiate(&"magnet")
			if p:
				_sleep_and_pool(p, &"magnet")
	if shield_scene and enable_shield:
		for i in pool_prewarm:
			var p := _instantiate(&"shield")
			if p:
				_sleep_and_pool(p, &"shield")
	if double_coins_scene and enable_double_coins:
		for i in pool_prewarm:
			var p := _instantiate(&"double")
			if p:
				_sleep_and_pool(p, &"double")
	if extra_life_scene and enable_extra_life:
		# Färre i pool — sällan spawn
		for i in mini(pool_prewarm, 2):
			var p := _instantiate(&"life")
			if p:
				_sleep_and_pool(p, &"life")


func _acquire(type_key: StringName) -> Node:
	var pool: Array = _pools.get(type_key, [])
	while pool.size() > 0:
		var p: Node = pool.pop_back()
		if is_instance_valid(p):
			return p
	if _count_all() >= pool_max_size:
		return null
	return _instantiate(type_key)


func _instantiate(type_key: StringName) -> Node:
	var scene: PackedScene = _scene_for(type_key)
	if scene == null:
		return null
	var p: Node = scene.instantiate()
	if p.has_method("set_pooled"):
		p.set_pooled(true)
	_container.add_child(p)

	if p.has_signal("despawned"):
		p.despawned.connect(_on_despawned.bind(p, type_key))
	if p.has_signal("collected"):
		p.collected.connect(_on_collected.bind(p))

	return p


func _sleep_and_pool(p: Node, type_key: StringName) -> void:
	if p.has_method("sleep_silent"):
		p.sleep_silent()
	if not _pools.has(type_key):
		_pools[type_key] = []
	_pools[type_key].append(p)


func _on_despawned(p: Node, type_key: StringName) -> void:
	_active.erase(p)
	if not is_instance_valid(p):
		return
	var pool: Array = _pools.get(type_key, [])
	if not pool.has(p):
		pool.append(p)
		_pools[type_key] = pool


func _on_collected(type: int, duration: float, body: Node2D, _p: Node) -> void:
	# collected(type, duration, body) + bind(p) → (type, duration, body, p)
	powerup_collected.emit(type, duration, body)


func _scene_for(type_key: StringName) -> PackedScene:
	match type_key:
		&"magnet":
			return magnet_scene
		&"shield":
			return shield_scene
		&"double":
			return double_coins_scene
		&"life":
			return extra_life_scene
		_:
			return null


func _count_all() -> int:
	var n: int = _active.size()
	for k in _pools:
		n += (_pools[k] as Array).size()
	return n


func _ensure_container() -> void:
	if _container == null:
		_container = Node2D.new()
		_container.name = "PowerUpContainer"
		add_child(_container)


func _find_player() -> Node2D:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("player") as Node2D
