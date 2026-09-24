extends Area2D
class_name Obstacle
## Gemensamt script för alla hinder-typer (Low / High / Full).
## Rör sig med världens scroll (+Y = bakåt förbi spelaren).
## Area2D: detekterar träff utan att fysiskt blockera CharacterBody2D
## (viktigt så hopp/rull fungerar rent).

# ---------------------------------------------------------------------------
# Signaler
# ---------------------------------------------------------------------------
## Emittas en gång när spelaren träffas. body = Player-noden.
signal hit_player(body: Node2D)

## Emittas när hindret lämnar banan (för object pool / spawner senare).
signal despawned

# ---------------------------------------------------------------------------
# Typ & fil
# ---------------------------------------------------------------------------
enum Type {
	LOW, ## Måste hoppas över (låg hitbox)
	HIGH, ## Måste rullas under (hög hitbox + is_rolling)
	FULL, ## Måste byta fil (full höjd, samma fil)
}

@export var obstacle_type: Type = Type.LOW

## Vilken fil hindret står i (0–2). Sätts av spawner senare.
@export var lane: int = 1

## X-positioner per fil (ska matcha Player.lane_positions)
@export var lane_positions: Array[float] = [-160.0, 0.0, 160.0]

# ---------------------------------------------------------------------------
# Rörelse
# ---------------------------------------------------------------------------
## Extern hastighet (px/s). Sätts av Game/spawner. -1 = läs från källa.
var _scroll_speed: float = -1.0

## Fallback om ingen hastighet satts
@export var base_speed: float = 380.0

## Node med `speed` (t.ex. Player). Används om _scroll_speed < 0.
@export var speed_source_path: NodePath

@export var paused: bool = false

# ---------------------------------------------------------------------------
# Despawn
# ---------------------------------------------------------------------------
## När global Y överstiger detta relativt spelaren → despawn
@export var despawn_y_past_player: float = 220.0

## Absolut max-Y (säkerhetsnät om player saknas)
@export var despawn_y_absolute: float = 900.0

# ---------------------------------------------------------------------------
# Runtime
# ---------------------------------------------------------------------------
var _has_hit: bool = false
var _active: bool = true
## true = despawn anropar deactivate() (pool) i stället för queue_free()
var _pooled: bool = false
var _speed_source: Node = null

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _collision: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("obstacles")
	z_index = 15

	# Layer 2 = obstacles, mask 1 = player (se project.godot)
	collision_layer = 2
	collision_mask = 1
	monitoring = true
	monitorable = true

	if speed_source_path != NodePath(""):
		_speed_source = get_node_or_null(speed_source_path)

	# Placera i rätt fil
	_apply_lane()
	_ensure_sprite_visible()

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	# Area2D kan också träffa andra Area2D om vi lägger hitbox där senare
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)


func _ensure_sprite_visible() -> void:
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite == null:
		return
	_sprite.visible = true
	_sprite.z_index = 1
	_sprite.modulate = Color.WHITE
	# Larger art already — light scale for portrait readability
	if _sprite.scale == Vector2.ONE:
		match obstacle_type:
			Type.LOW:
				_sprite.scale = Vector2(1.35, 1.35)
			Type.HIGH:
				_sprite.scale = Vector2(1.25, 1.25)
			Type.FULL:
				_sprite.scale = Vector2(1.3, 1.3)
			_:
				_sprite.scale = Vector2(1.3, 1.3)
	# Soft drop shadow under obstacle
	if get_node_or_null("DropShadow") == null and _sprite.texture != null:
		var sh := Sprite2D.new()
		sh.name = "DropShadow"
		sh.texture = _sprite.texture
		sh.modulate = Color(0, 0, 0, 0.35)
		sh.position = Vector2(4, 8)
		sh.z_index = -1
		sh.scale = _sprite.scale
		sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sh)
		move_child(sh, 0)
	if _sprite.texture == null:
		var path := ""
		match obstacle_type:
			Type.LOW:
				path = "res://assets/obstacles/obstacle_low.png"
			Type.HIGH:
				path = "res://assets/obstacles/obstacle_high.png"
			Type.FULL:
				path = "res://assets/obstacles/obstacle_full.png"
		if path != "" and ResourceLoader.exists(path):
			_sprite.texture = load(path) as Texture2D
	# Fallback: färgad rektangel om textur fortfarande saknas
	if _sprite.texture == null:
		var col := Color(1.0, 0.3, 0.2, 1.0)
		match obstacle_type:
			Type.HIGH:
				col = Color(1.0, 0.7, 0.15, 1.0)
			Type.FULL:
				col = Color(0.75, 0.25, 1.0, 1.0)
		var img := Image.create(56, 48, false, Image.FORMAT_RGBA8)
		img.fill(col)
		_sprite.texture = ImageTexture.create_from_image(img)


func _physics_process(delta: float) -> void:
	if not _active or paused:
		return

	var speed: float = get_scroll_speed()
	if speed > 0.0:
		# Samma riktning som ScrollingBackground: +Y = bakåt
		global_position.y += speed * delta

	_try_despawn()


# ===========================================================================
# Publik API (spawner / Game)
# ===========================================================================

## Sätt scroll-hastighet (px/s). Anropas varje frame från Game tills GameManager finns.
func set_scroll_speed(speed: float) -> void:
	_scroll_speed = speed


func get_scroll_speed() -> float:
	if paused:
		return 0.0
	if _scroll_speed >= 0.0:
		return _scroll_speed
	if _speed_source != null:
		var v: Variant = _speed_source.get("speed")
		if v != null and float(v) > 0.0:
			return float(v)
	return base_speed


func set_paused(value: bool) -> void:
	paused = value


## Markera att hindret tillhör en object pool (spawner sätter detta).
func set_pooled(value: bool) -> void:
	_pooled = value


func is_active() -> bool:
	return _active


## Placera hindret i en fil. Används av spawner / pool.
func setup(p_lane: int, world_pos_y: float, speed: float = -1.0) -> void:
	lane = clampi(p_lane, 0, maxi(lane_positions.size() - 1, 0))
	_apply_lane()
	global_position.y = world_pos_y
	if speed >= 0.0:
		_scroll_speed = speed
	_has_hit = false
	_active = true
	paused = false
	visible = true
	monitoring = true
	set_physics_process(true)
	if _collision:
		_collision.set_deferred("disabled", false)


## Sömn utan signal — används när pool prewarmar instanser.
func sleep_silent() -> void:
	_active = false
	_has_hit = false
	paused = false
	monitoring = false
	visible = false
	set_physics_process(false)
	if _collision:
		_collision.set_deferred("disabled", true)


## För object pooling: dölj och emitta despawned (spawner tar tillbaka).
func deactivate() -> void:
	# Redan i pool-sömn — undvik dubbel return
	if not _active and not visible and not monitoring:
		return
	var was_active := _active or visible
	_active = false
	monitoring = false
	set_physics_process(false)
	if _collision:
		_collision.set_deferred("disabled", true)
	visible = false
	if was_active:
		despawned.emit()


## Hard remove (utan pool).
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


func get_obstacle_type() -> Type:
	return obstacle_type


# ===========================================================================
# Intern logik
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
		# Pool: återanvänd. Annars: ta bort noden.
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
	_try_hit(body)


func _on_area_entered(area: Area2D) -> void:
	# Om Player-hitbox ligger på child-Area2D i framtiden
	var parent := area.get_parent()
	if parent:
		_try_hit(parent)


func _try_hit(body: Node) -> void:
	if not _active or _has_hit or paused:
		return
	if body == null:
		return

	# Acceptera Player via grupp eller kill()-API
	var is_player: bool = body.is_in_group("player") or body.has_method("kill")
	if not is_player:
		return

	# --- Typ-specifik undvikning ---
	match obstacle_type:
		Type.HIGH:
			# Rulla: lägre hitbox + explicit flagga
			if body.get("is_rolling") == true:
				return
		Type.LOW:
			# Hopp: Area2D-overlap sköter mest (låg shape).
			# Extra: om hoppar och fötter tydligt ovanför hindret → skip.
			if body.get("is_jumping") == true and _player_clears_low(body):
				return
		Type.FULL:
			# Bara träff om samma fil (under lane-tween kan X överlappa lite)
			var p_lane: Variant = body.get("lane")
			if p_lane != null and int(p_lane) != lane:
				return
		_:
			pass

	_has_hit = true
	hit_player.emit(body as Node2D)

	if body.has_method("kill"):
		body.call("kill")

	set_deferred("monitoring", false)


## LOW: hoppade över om spelarens botten är ovanför hinder-toppen.
func _player_clears_low(body: Node) -> bool:
	if not (body is Node2D):
		return false
	var player_node := body as Node2D
	# Ungefärlig fot-Y (spelare standing half-height ~28)
	var feet_y: float = player_node.global_position.y + 28.0
	var top_y: float = global_position.y
	if _collision and _collision.shape is RectangleShape2D:
		var h: float = (_collision.shape as RectangleShape2D).size.y
		top_y = global_position.y + _collision.position.y - h * 0.5
	return feet_y < top_y - 4.0
