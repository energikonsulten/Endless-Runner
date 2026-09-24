extends Area2D
class_name PowerUp
## Bas-klass för temporära power-ups (Magnet, Sköld, DoubleCoins, ExtraLife).
## Gemensam: scroll med world_speed, pool, collect, despawn.

# ---------------------------------------------------------------------------
# Typ
# ---------------------------------------------------------------------------
enum Type {
	MAGNET,
	SHIELD,
	DOUBLE_COINS,
	EXTRA_LIFE,
	TIMESTOP, ## Inventory charge: pause world once per pickup (3D)
	SPEEDBOOST, ## Timed: modest run-speed + extra battery recharge (3D)
}

# ---------------------------------------------------------------------------
# Signaler
# ---------------------------------------------------------------------------
## Emittas när spelaren plockar power-upen.
signal collected(type: Type, duration: float, body: Node2D)
signal despawned

# ---------------------------------------------------------------------------
# Exports
# ---------------------------------------------------------------------------
@export var powerup_type: Type = Type.MAGNET

## Effektens längd i sekunder (EXTRA_LIFE kan vara 0 = omedelbar)
@export var duration: float = 8.0

@export var lane: int = 1
@export var lane_positions: Array[float] = [-160.0, 0.0, 160.0]

var _scroll_speed: float = -1.0
@export var base_speed: float = 380.0
@export var paused: bool = false
@export var despawn_y_past_player: float = 220.0
@export var despawn_y_absolute: float = 900.0

# ---------------------------------------------------------------------------
# Runtime
# ---------------------------------------------------------------------------
var _pooled: bool = false
var _active: bool = true
var _collected: bool = false

@onready var _sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
@onready var _collision: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D


var _glow_tween: Tween
var _bob_t: float = 0.0


func _ready() -> void:
	add_to_group("powerups")
	z_index = 12
	# Samma pickup-layer som mynt (layer 4 = bit 8)
	collision_layer = 8
	collision_mask = 1
	monitoring = true
	monitorable = true

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)

	_apply_lane()
	_setup_visual_polish()


func _physics_process(delta: float) -> void:
	if not _active or paused or _collected:
		return

	var speed: float = get_scroll_speed()
	if speed > 0.0:
		global_position.y += speed * delta

	# Gentle bob + glow pulse (visual only)
	_bob_t += delta
	if _sprite:
		_sprite.position.y = sin(_bob_t * 4.0) * 4.0

	_try_despawn()


func _setup_visual_polish() -> void:
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite == null:
		return
	_sprite.z_index = 1
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _sprite.scale == Vector2.ONE:
		_sprite.scale = Vector2(1.45, 1.45)
	# Soft colored glow ring behind sprite
	if get_node_or_null("Glow") == null:
		var glow := Sprite2D.new()
		glow.name = "Glow"
		glow.texture = _sprite.texture
		glow.z_index = -1
		glow.scale = _sprite.scale * 1.35
		glow.modulate = _glow_color()
		glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(glow)
		move_child(glow, 0)
		_glow_tween = create_tween().set_loops()
		_glow_tween.tween_property(glow, "modulate:a", 0.35, 0.55)
		_glow_tween.tween_property(glow, "modulate:a", 0.75, 0.55)


func _glow_color() -> Color:
	match powerup_type:
		Type.MAGNET:
			return Color(0.3, 0.75, 1.0, 0.65)
		Type.SHIELD:
			return Color(0.35, 1.0, 0.7, 0.65)
		Type.DOUBLE_COINS:
			return Color(1.0, 0.85, 0.25, 0.65)
		Type.EXTRA_LIFE:
			return Color(1.0, 0.4, 0.55, 0.65)
		Type.SPEEDBOOST:
			return Color(1.0, 0.55, 0.12, 0.7)
		_:
			return Color(1, 1, 1, 0.5)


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


func get_powerup_type() -> Type:
	return powerup_type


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
	set_physics_process(false)
	if _collision:
		_collision.set_deferred("disabled", true)


func deactivate() -> void:
	if not _active and not visible and not monitoring:
		return
	var was_out := _active or visible
	_active = false
	monitoring = false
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


static func type_name(t: Type) -> String:
	match t:
		Type.MAGNET:
			return "Magnet"
		Type.SHIELD:
			return "Shield"
		Type.DOUBLE_COINS:
			return "Double Coins"
		Type.EXTRA_LIFE:
			return "Extra Life"
		Type.TIMESTOP:
			return "TimeStop"
		Type.SPEEDBOOST:
			return "SpeedBoost"
		_:
			return "Power-up"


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
	var parent := area.get_parent()
	if parent:
		_try_collect(parent)


func _try_collect(body: Node) -> void:
	if not _active or _collected or paused:
		return
	if body == null:
		return
	if not (body.is_in_group("player") or body.has_method("kill")):
		return

	_collected = true
	monitoring = false
	if _collision:
		_collision.set_deferred("disabled", true)

	# Valfritt hook på Player
	if body.has_method("collect_powerup"):
		body.call("collect_powerup", powerup_type, duration)

	collected.emit(powerup_type, duration, body as Node2D)
	_play_collect_fx_and_despawn()


func _play_collect_fx_and_despawn() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.5, 1.5), 0.1)
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	tw.set_parallel(false)
	tw.tween_callback(func () -> void:
		if _pooled:
			deactivate()
		else:
			destroy()
	)
