extends Area2D
class_name Coin
## Samlingsbart mynt. Scrollar med world_speed, pool-vänligt.
## Redo för magnet: set_magnet_target() drar myntet mot spelaren.

# ---------------------------------------------------------------------------
# Signaler
# ---------------------------------------------------------------------------
## Emittas när myntet plockas (amount = coin_value).
signal collected(amount: int)

## Emittas vid despawn / pool-return (även efter collect).
signal despawned

# ---------------------------------------------------------------------------
# Värde & layout
# ---------------------------------------------------------------------------
## Antal mynt som läggs till i plånboken
@export var coin_value: int = 1

## Bonuspoäng när myntet plockas (utöver distans-poäng)
@export var score_value: int = 10

@export var lane: int = 1
@export var lane_positions: Array[float] = [-160.0, 0.0, 160.0]

# ---------------------------------------------------------------------------
# Rörelse
# ---------------------------------------------------------------------------
var _scroll_speed: float = -1.0
@export var base_speed: float = 380.0
@export var paused: bool = false

@export var despawn_y_past_player: float = 220.0
@export var despawn_y_absolute: float = 900.0

# ---------------------------------------------------------------------------
# Magnet (power-up senare)
# ---------------------------------------------------------------------------
## Om satt: myntet rör sig även mot denna nod (t.ex. Player)
var magnet_target: Node2D = null
@export var magnet_speed: float = 1100.0
@export var magnet_radius: float = 420.0

# ---------------------------------------------------------------------------
# Runtime
# ---------------------------------------------------------------------------
var _pooled: bool = false
var _active: bool = true
var _collected: bool = false

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _collision: CollisionShape2D = $CollisionShape2D


var _spin_t: float = 0.0


func _ready() -> void:
	add_to_group("coins")
	z_index = 11
	# Layer 4 = pickups (bit 8), mask 1 = player body
	collision_layer = 8
	collision_mask = 1
	monitoring = true
	monitorable = true

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)

	_apply_lane()
	if _sprite:
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _sprite.scale == Vector2.ONE:
			_sprite.scale = Vector2(1.5, 1.5)
		_sprite.modulate = Color(1.1, 1.05, 0.9, 1.0)


func _physics_process(delta: float) -> void:
	if not _active or paused or _collected:
		return

	var speed: float = get_scroll_speed()

	# World scroll (+Y)
	if speed > 0.0:
		global_position.y += speed * delta

	# Magnet-drag (power-up)
	if magnet_target != null and is_instance_valid(magnet_target):
		var to_target: Vector2 = magnet_target.global_position - global_position
		if to_target.length() <= magnet_radius:
			global_position += to_target.normalized() * magnet_speed * delta

	# Subtle spin for readability
	_spin_t += delta
	if _sprite:
		_sprite.scale.x = 1.5 * (0.65 + 0.35 * absf(sin(_spin_t * 5.0)))

	_try_despawn()


# ===========================================================================
# Publik API
# ===========================================================================

func set_scroll_speed(speed: float) -> void:
	_scroll_speed = speed


func get_scroll_speed() -> float:
	if paused:
		return 0.0
	if _scroll_speed >= 0.0:
		return _scroll_speed
	return base_speed


func set_paused(value: bool) -> void:
	paused = value


func set_pooled(value: bool) -> void:
	_pooled = value


func is_active() -> bool:
	return _active and not _collected


func set_magnet_target(target: Node2D) -> void:
	magnet_target = target


func clear_magnet_target() -> void:
	magnet_target = null


## Aktivera myntet på fil + Y (spawner / pool).
func setup(p_lane: int, world_pos_y: float, speed: float = -1.0) -> void:
	lane = clampi(p_lane, 0, maxi(lane_positions.size() - 1, 0))
	_apply_lane()
	global_position.y = world_pos_y
	if speed >= 0.0:
		_scroll_speed = speed
	_collected = false
	_active = true
	paused = false
	visible = true
	monitoring = true
	modulate.a = 1.0
	scale = Vector2.ONE
	set_physics_process(true)
	if _collision:
		_collision.set_deferred("disabled", false)


func sleep_silent() -> void:
	_active = false
	_collected = false
	paused = false
	monitoring = false
	visible = false
	magnet_target = null
	set_physics_process(false)
	if _collision:
		_collision.set_deferred("disabled", true)


func deactivate() -> void:
	if not _active and not visible and not monitoring:
		return
	var was_out := _active or visible
	_active = false
	monitoring = false
	magnet_target = null
	set_physics_process(false)
	if _collision:
		_collision.set_deferred("disabled", true)
	visible = false
	if was_out:
		despawned.emit()


func destroy() -> void:
	_pooled = false
	if _active or visible:
		_active = false
		monitoring = false
		visible = false
		if _collision:
			_collision.set_deferred("disabled", true)
		despawned.emit()
	queue_free()


# ===========================================================================
# Intern
# ===========================================================================

func _apply_lane() -> void:
	if lane_positions.is_empty():
		return
	lane = clampi(lane, 0, lane_positions.size() - 1)
	global_position.x = lane_positions[lane]


func _try_despawn() -> void:
	var past_limit: float = despawn_y_absolute
	var player := _find_player()
	if player:
		past_limit = player.global_position.y + despawn_y_past_player
	if global_position.y > past_limit:
		if _pooled:
			deactivate()
		else:
			destroy()


func _find_player() -> Node2D:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("player") as Node2D


func _on_body_entered(body: Node2D) -> void:
	_try_collect(body)


func _on_area_entered(area: Area2D) -> void:
	# Player.PickupArea eller liknande
	var parent := area.get_parent()
	if parent:
		_try_collect(parent)


func _try_collect(body: Node) -> void:
	if not _active or _collected or paused:
		return
	if body == null:
		return
	if not (body.is_in_group("player") or body.has_method("collect_coin")):
		return

	_collected = true
	set_deferred("monitoring", false)
	if _collision:
		_collision.set_deferred("disabled", true)

	var amount: int = coin_value
	if body.has_method("collect_coin"):
		body.call("collect_coin", amount)

	collected.emit(amount)
	_play_collect_fx_and_despawn()


func _play_collect_fx_and_despawn() -> void:
	# Kort feedback; byt till partiklar/ljud senare
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.4, 1.4), 0.08)
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.set_parallel(false)
	tw.tween_callback(func () -> void:
		if _pooled:
			deactivate()
		else:
			destroy()
	)
