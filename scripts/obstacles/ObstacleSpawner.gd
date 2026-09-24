extends Node2D
class_name ObstacleSpawner
## Timer-baserad spawner med enkel object pooling.
## Spawnar hinder framför spelaren (negativ Y). Stoppas vid död.

# ---------------------------------------------------------------------------
# Signaler
# ---------------------------------------------------------------------------
signal obstacle_spawned(obstacle: Node2D)
signal obstacle_hit_player(obstacle: Node2D, body: Node2D)
signal spawning_stopped

# ---------------------------------------------------------------------------
# Scener
# ---------------------------------------------------------------------------
@export var obstacle_low_scene: PackedScene
@export var obstacle_high_scene: PackedScene
@export var obstacle_full_scene: PackedScene

## Vilka typer som får spawna
@export var enable_low: bool = true
@export var enable_high: bool = true
@export var enable_full: bool = true

## Spawn-vikter (Low vanligast, Full sällan)
@export var weight_low: float = 1.0
@export var weight_high: float = 0.55
@export var weight_full: float = 0.30

# ---------------------------------------------------------------------------
# Timer / avstånd
# ---------------------------------------------------------------------------
## Basintervall mellan spawns (sekunder)
@export var spawn_interval: float = 1.35

## ± slump på intervallet (0 = fast takt)
@export var spawn_interval_variance: float = 0.4

## Fördröjning innan första hindret
@export var initial_delay: float = 0.9

## Spawn-Y relativt spelarens Y (negativt = framför / uppåt banan)
@export var spawn_y_offset: float = -720.0

## Minsta avstånd i Y mellan aktiva hinder (minskar klungor)
@export var min_spacing: float = 260.0

## Filer att slumpa bland (default 0,1,2)
@export var lane_positions: Array[float] = [-160.0, 0.0, 160.0]

# ---------------------------------------------------------------------------
# Pool
# ---------------------------------------------------------------------------
@export var pool_prewarm: int = 10
@export var pool_max_size: int = 32

# ---------------------------------------------------------------------------
# Runtime
# ---------------------------------------------------------------------------
var _scroll_speed: float = 380.0
var _running: bool = false
var _spawn_cooldown: float = 0.0

## Inaktiva instanser redo att återanvändas (per typ-nyckel)
var _pools: Dictionary = {} # StringName -> Array[Node]

## Aktiva hinder ute på banan
var _active: Array[Node] = []

@onready var _container: Node2D = $ObstacleContainer


func _ready() -> void:
	_ensure_container()
	_prewarm_pools()
	# Startar inte automatiskt om Game vill styra — men default: starta
	# Game anropar start_spawning() i _ready för tydlighet.
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not _running:
		return

	# Håll aktiva hinder i sync med world_speed
	for obs in _active:
		if is_instance_valid(obs) and obs.has_method("set_scroll_speed"):
			obs.set_scroll_speed(_scroll_speed)

	_spawn_cooldown -= delta
	if _spawn_cooldown <= 0.0:
		if _try_spawn():
			_spawn_cooldown = _next_interval()
		else:
			# Försök igen snart om spacing blockerade
			_spawn_cooldown = 0.15


# ===========================================================================
# Publik API
# ===========================================================================

func set_scroll_speed(speed: float) -> void:
	_scroll_speed = speed
	for obs in _active:
		if is_instance_valid(obs) and obs.has_method("set_scroll_speed"):
			obs.set_scroll_speed(speed)


func start_spawning() -> void:
	_running = true
	_spawn_cooldown = initial_delay
	print("[ObstacleSpawner] start — interval≈", spawn_interval, "s")


func stop_spawning() -> void:
	_running = false
	spawning_stopped.emit()
	print("[ObstacleSpawner] stoppad")


func is_spawning() -> bool:
	return _running


## Pausa rörelse på alla aktiva hinder (död / meny).
func set_obstacles_paused(value: bool) -> void:
	for obs in _active:
		if is_instance_valid(obs) and obs.has_method("set_paused"):
			obs.set_paused(value)


## Rensa banan (valfritt vid restart utan scene-reload).
func clear_active() -> void:
	# Kopiera listan — deactivate muterar _active via callback
	var snapshot: Array[Node] = _active.duplicate()
	for obs in snapshot:
		if is_instance_valid(obs) and obs.has_method("deactivate"):
			obs.deactivate()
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

	if not _has_spacing_at(spawn_y):
		return false

	var lane: int = _pick_lane()
	var obs: Node = _acquire(type_key)
	if obs == null:
		push_warning("ObstacleSpawner: kunde inte skapa hinder för ", type_key)
		return false

	# Lane-positioner från spawner (matchar Player)
	if "lane_positions" in obs:
		obs.lane_positions = lane_positions

	if obs.has_method("setup"):
		obs.setup(lane, spawn_y, _scroll_speed)
	else:
		obs.global_position = Vector2(
			lane_positions[clampi(lane, 0, lane_positions.size() - 1)],
			spawn_y
		)

	if not _active.has(obs):
		_active.append(obs)

	if obs is CanvasItem:
		(obs as CanvasItem).z_index = 15
		(obs as CanvasItem).visible = true

	obstacle_spawned.emit(obs)
	print("[ObstacleSpawner] spawn ", type_key, " lane=", lane, " y=", spawn_y)
	return true


func _pick_type() -> StringName:
	## Viktad slump: Low > High > Full
	var options: Array[StringName] = []
	var weights: Array[float] = []
	if enable_low and obstacle_low_scene != null:
		options.append(&"low")
		weights.append(weight_low)
	if enable_high and obstacle_high_scene != null:
		options.append(&"high")
		weights.append(weight_high)
	if enable_full and obstacle_full_scene != null:
		options.append(&"full")
		weights.append(weight_full)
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


func _pick_lane() -> int:
	if lane_positions.is_empty():
		return 1
	return randi() % lane_positions.size()


func _next_interval() -> float:
	if spawn_interval_variance <= 0.0:
		return maxf(spawn_interval, 0.2)
	var v: float = randf_range(-spawn_interval_variance, spawn_interval_variance)
	return maxf(spawn_interval + v, 0.25)


func _has_spacing_at(spawn_y: float) -> bool:
	for obs in _active:
		if not is_instance_valid(obs):
			continue
		if absf(obs.global_position.y - spawn_y) < min_spacing:
			return false
	return true


# ===========================================================================
# Object pool
# ===========================================================================

func _prewarm_pools() -> void:
	_pools[&"low"] = []
	_pools[&"high"] = []
	_pools[&"full"] = []

	if obstacle_low_scene and enable_low:
		for i in pool_prewarm:
			var obs := _instantiate_type(&"low")
			if obs:
				_sleep_and_pool(obs, &"low")
	if obstacle_high_scene and enable_high:
		for i in mini(pool_prewarm, 6):
			var obs := _instantiate_type(&"high")
			if obs:
				_sleep_and_pool(obs, &"high")
	if obstacle_full_scene and enable_full:
		for i in mini(pool_prewarm, 4):
			var obs := _instantiate_type(&"full")
			if obs:
				_sleep_and_pool(obs, &"full")


func _acquire(type_key: StringName) -> Node:
	var pool: Array = _pools.get(type_key, [])
	while pool.size() > 0:
		var obs: Node = pool.pop_back()
		if is_instance_valid(obs):
			return obs
	# Pool tom — skapa ny (upp till max)
	var total: int = _count_all_instances()
	if total >= pool_max_size:
		push_warning("ObstacleSpawner: pool_max_size nådd (", pool_max_size, ")")
		return null
	return _instantiate_type(type_key)


func _instantiate_type(type_key: StringName) -> Node:
	var scene: PackedScene = _scene_for(type_key)
	if scene == null:
		return null

	var obs: Node = scene.instantiate()
	# Markera pool FÖRE add_child så _ready/despawn vet om det
	if obs.has_method("set_pooled"):
		obs.set_pooled(true)

	_container.add_child(obs)

	# Koppla signaler en gång per instans
	if obs.has_signal("despawned"):
		obs.despawned.connect(_on_obstacle_despawned.bind(obs, type_key))
	if obs.has_signal("hit_player"):
		# hit_player(body) + bind(obs) → callback(body, obs)
		obs.hit_player.connect(_on_obstacle_hit.bind(obs))

	return obs


func _sleep_and_pool(obs: Node, type_key: StringName) -> void:
	if obs.has_method("sleep_silent"):
		obs.sleep_silent()
	elif obs.has_method("deactivate"):
		# Undvik signal-loop vid prewarm: tvinga tyst
		if obs.has_method("set_pooled"):
			obs.set_pooled(true)
		obs.visible = false
	if not _pools.has(type_key):
		_pools[type_key] = []
	_pools[type_key].append(obs)


func _on_obstacle_despawned(obs: Node, type_key: StringName) -> void:
	_active.erase(obs)
	if not is_instance_valid(obs):
		return
	if not _pools.has(type_key):
		_pools[type_key] = []
	# Undvik dubbletter i poolen
	var pool: Array = _pools[type_key]
	if not pool.has(obs):
		pool.append(obs)


func _on_obstacle_hit(body: Node2D, obs: Node) -> void:
	# bind-ordning: hit_player(body) + bind(obs) → (body, obs) i Godot 4?
	# Godot lägger bind-args EFTER signal-args: (body, obs) — men vi deklarerade (obs) bind
	# signal hit_player(body) connected with bind(obs) => callback(body, obs)
	obstacle_hit_player.emit(obs, body)


func _scene_for(type_key: StringName) -> PackedScene:
	match type_key:
		&"low":
			return obstacle_low_scene
		&"high":
			return obstacle_high_scene
		&"full":
			return obstacle_full_scene
		_:
			return null


func _count_all_instances() -> int:
	var n: int = _active.size()
	for key in _pools:
		n += (_pools[key] as Array).size()
	return n


func _ensure_container() -> void:
	if _container == null:
		_container = Node2D.new()
		_container.name = "ObstacleContainer"
		add_child(_container)


func _find_player() -> Node2D:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("player") as Node2D
