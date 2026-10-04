extends Area3D
class_name Coin3D
## 3D collectible: battery (survival recharge) or gold coin (shop currency).
## Batteries use remesh `battery_pickup_v2.glb` when present; gold uses a neon disc.

signal collected(amount: int)
signal despawned

const KIND_BATTERY := "battery"
const KIND_COIN := "coin"

@export var pickup_kind: String = KIND_BATTERY
@export var coin_value: int = 1
@export var score_value: int = 10
## 0 = normal. 1–4 = jump-chain step (boost if collected in the air).
@export var jump_chain_step: int = 0
@export var lane: int = 1
@export var lane_positions: Array[float] = [-2.0, 0.0, 2.0]
@export var floor_level: int = 0
@export var floor_y_lower: float = 0.0
@export var floor_y_upper: float = 2.45
@export var floor_y_underground: float = -8.5
@export var floor_y_sky: float = 4.2
@export var hover_height: float = 0.55
## High-value underground coin (gold/magenta)
@export var is_high_value: bool = false

var _scroll_speed: float = -1.0
@export var base_speed: float = 12.0
@export var paused: bool = false
@export var despawn_z_past_player: float = 12.0
@export var despawn_z_absolute: float = 40.0

## Magnet (Node3D player)
var magnet_target: Node3D = null
@export var magnet_speed: float = 18.0
@export var magnet_radius: float = 8.0
## Fas 56: level scaling (range and pull x this) and scroll compensation for pickups behind the player.
var magnet_level_mul: float = 1.0
var magnet_compensate: bool = true
## Beyond the base radius only pulls on about the same floor (street / bridge / UG are 2.5-12 m apart).
const MAGNET_EXT_MAX_DY: float = 3.5

var _pooled: bool = false
var _active: bool = true
var _collected: bool = false
var _spin_t: float = 0.0
## Concurrent collect bursts. Magnet can stack many coins on the robot at once.
static var _fx_live: int = 0

@onready var _mesh: MeshInstance3D = get_node_or_null("MeshInstance3D") as MeshInstance3D
@onready var _collision: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D

## Drop-in Meshy / packed battery mesh. First existing path wins.
## Prefer remesh glb — never `*_hi.glb`. v1 stays on disk as unused backup.
const BATTERY_V2_SCENE: PackedScene = preload("res://assets/models/battery_pickup_v2.glb")
const BATTERY_MESH_PATHS: PackedStringArray = [
	"res://assets/models/battery_pickup_v2.glb",
	"res://assets/models/battery_pickup.glb",
	"res://assets/powerups/battery.glb",
	"res://assets/powerups/Battery.glb",
	"res://assets/meshes/battery.glb",
	"res://assets/powerups/battery.tscn",
]
static var _fallback_mesh: Resource = null
static var _fallback_checked: bool = false
var _external_mesh: Node3D = null


func _ready() -> void:
	add_to_group("coins")
	if is_gold_coin():
		add_to_group("gold_coins")
	else:
		add_to_group("batteries")
	collision_layer = 8 # pickups
	collision_mask = 1 # player
	monitoring = true
	monitorable = true
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if is_gold_coin():
		_apply_coin_visual()
	else:
		_apply_battery_visual()
	_apply_lane()


func _physics_process(delta: float) -> void:
	if not _active or paused or _collected:
		return

	var speed: float = get_scroll_speed()
	if speed > 0.0:
		global_position.z += speed * delta

	if magnet_target != null and is_instance_valid(magnet_target):
		var to_target: Vector3 = magnet_target.global_position - global_position
		var dist_t: float = to_target.length()
		var in_zone: bool = dist_t <= magnet_radius
		if not in_zone and magnet_level_mul > 1.0 and dist_t <= magnet_radius * magnet_level_mul \
				and absf(to_target.y) <= MAGNET_EXT_MAX_DY:
			in_zone = true
		if in_zone:
			# Pickups behind the player (to_target.z < 0) would otherwise be scrolled away faster
			# than the pull at high levels. Cancel the world scroll for them while the magnet holds them.
			if magnet_compensate and speed > 0.0 and to_target.z < 0.0:
				global_position.z -= speed * delta
			global_position += to_target.normalized() * magnet_speed * magnet_level_mul * delta
			var chest_y: float = magnet_target.global_position.y + 0.7
			global_position.y = lerpf(global_position.y, chest_y, delta * 6.0)

	_spin_t += delta
	# Slight bob (already used) — keep low so rolling player still overlaps the hit sphere
	var bob: float = sin(_spin_t * 5.0) * 0.07
	if _external_mesh and is_instance_valid(_external_mesh):
		_external_mesh.rotation.y = _spin_t * 4.0
		_external_mesh.position.y = bob
	elif _mesh:
		if is_gold_coin():
			# Keep the disc standing (X=90) while it spins like a coin.
			_mesh.rotation = Vector3(deg_to_rad(90.0), _spin_t * 4.0, 0.0)
		else:
			_mesh.rotation.y = _spin_t * 4.0
		_mesh.position.y = bob

	# Poll collect — Area body_entered can miss while rolling (shape changes)
	_poll_player_collect()
	_try_despawn()


func _poll_player_collect() -> void:
	var player := _find_player()
	if player == null:
		return
	var dz: float = absf(global_position.z - player.global_position.z)
	var dx: float = absf(global_position.x - player.global_position.x)
	var dy: float = absf(global_position.y - player.global_position.y)
	# Generous vertical reach so crouch/roll still grabs street coins
	if dz < 0.85 and dx < 0.75 and dy < 1.35:
		_try_collect(player)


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


func set_magnet_target(target: Node3D, level_mul: float = 1.0, compensate: bool = true) -> void:
	magnet_target = target
	magnet_level_mul = maxf(level_mul, 1.0)
	magnet_compensate = compensate


func clear_magnet_target() -> void:
	magnet_target = null


## setup(lane, spawn_z, scroll_speed, floor_level)
func setup(p_lane: int, spawn_z: float, speed: float = -1.0, p_floor: int = 0) -> void:
	lane = clampi(p_lane, 0, maxi(lane_positions.size() - 1, 0))
	floor_level = p_floor
	# Pooled batteries come back with the collect tween's scale and the last chain step.
	scale = Vector3.ONE
	hover_height = 0.5
	jump_chain_step = 0
	is_high_value = false
	coin_value = 1
	_apply_lane()
	global_position.z = spawn_z
	# Single hover offset (mesh/collision sit at origin — no double lift)
	global_position.y = _y_for_floor(floor_level) + maxf(hover_height, 0.45)
	if speed >= 0.0:
		_scroll_speed = speed
	_collected = false
	_active = true
	paused = false
	visible = true
	monitoring = true
	magnet_target = null
	set_physics_process(true)
	_apply_value_look()
	if _mesh:
		_mesh.position = Vector3.ZERO
	if _external_mesh and is_instance_valid(_external_mesh):
		_external_mesh.position = Vector3.ZERO
	if _collision:
		_collision.position = Vector3.ZERO
		_collision.set_deferred("disabled", false)


func deactivate() -> void:
	_active = false
	monitoring = false
	visible = false
	magnet_target = null
	set_physics_process(false)
	if _collision:
		_collision.set_deferred("disabled", true)
	despawned.emit()


func destroy() -> void:
	if _pooled:
		deactivate()
	else:
		_active = false
		queue_free()


func _apply_lane() -> void:
	if lane_positions.is_empty():
		return
	lane = clampi(lane, 0, lane_positions.size() - 1)
	global_position.x = lane_positions[lane]


func _y_for_floor(fl: int) -> float:
	match fl:
		2:
			return floor_y_sky
		1:
			return floor_y_upper
		-1:
			return floor_y_underground
		_:
			return floor_y_lower


func is_gold_coin() -> bool:
	return pickup_kind == KIND_COIN


func is_battery_pickup() -> bool:
	return not is_gold_coin()


func configure_as_gold_coin(value: int = 1) -> void:
	pickup_kind = KIND_COIN
	is_high_value = false
	coin_value = maxi(value, 1)
	if is_inside_tree() and not is_in_group("gold_coins"):
		add_to_group("gold_coins")
		if is_in_group("batteries"):
			remove_from_group("batteries")
	_apply_coin_visual()
	_apply_value_look()


func configure_high_value(value: int = 5) -> void:
	if is_gold_coin():
		coin_value = maxi(value, 1)
		_apply_value_look()
		return
	is_high_value = true
	coin_value = value
	_apply_value_look()


func _apply_coin_visual() -> void:
	if _external_mesh and is_instance_valid(_external_mesh):
		_external_mesh.queue_free()
		_external_mesh = null
	if _mesh:
		_mesh.visible = true
		_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_build_placeholder_coin()
	_apply_value_look()


func _build_placeholder_coin() -> void:
	if _mesh == null:
		return
	# Standing gold disc — distinct from the battery's tall cyan cell.
	var disc := CylinderMesh.new()
	disc.top_radius = 0.22
	disc.bottom_radius = 0.22
	disc.height = 0.055
	disc.radial_segments = 18
	_mesh.mesh = disc
	_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var cap := _mesh.get_node_or_null("Terminal") as MeshInstance3D
	if cap:
		cap.visible = false


func _apply_battery_visual() -> void:
	if is_gold_coin():
		_apply_coin_visual()
		return
	if _attach_battery_resource(BATTERY_V2_SCENE):
		return
	if not _fallback_checked:
		_fallback_checked = true
		for p in BATTERY_MESH_PATHS:
			if p.contains("_hi") or p.ends_with("battery_pickup_v2.glb"):
				continue
			if not ResourceLoader.exists(p):
				continue
			_fallback_mesh = load(p)
			break
	if _fallback_mesh != null and _attach_battery_resource(_fallback_mesh):
		return
	_build_placeholder_battery()


func _attach_battery_resource(res: Resource) -> bool:
	if res is PackedScene:
		var inst := (res as PackedScene).instantiate() as Node3D
		if inst == null:
			return false
		if _mesh:
			_mesh.visible = false
		inst.name = "BatteryMesh"
		add_child(inst)
		_external_mesh = inst
		_apply_battery_contrast(inst)
		return true
	if res is Mesh and _mesh:
		_mesh.mesh = res as Mesh
		_apply_battery_contrast(_mesh)
		_apply_value_look()
		return true
	return false


func _build_placeholder_battery() -> void:
	if _mesh == null:
		return
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.085
	cyl.bottom_radius = 0.085
	cyl.height = 0.32
	cyl.radial_segments = 12
	_mesh.mesh = cyl
	# Small + terminal on top (child of the spinning mesh)
	if _mesh.get_node_or_null("Terminal") == null:
		var tip := MeshInstance3D.new()
		tip.name = "Terminal"
		var cap := CylinderMesh.new()
		cap.top_radius = 0.035
		cap.bottom_radius = 0.035
		cap.height = 0.06
		cap.radial_segments = 8
		tip.mesh = cap
		tip.position = Vector3(0.0, 0.19, 0.0)
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.12, 0.14, 0.16)
		tmat.metallic = 0.85
		tmat.roughness = 0.18
		tmat.emission_enabled = true
		tmat.emission = Color(0.55, 1.0, 0.62)
		tmat.emission_energy_multiplier = 1.6
		tmat.next_pass = _battery_rim_mat(Color(0.5, 1.0, 0.55), 2.0, 0.012)
		tip.material_override = tmat
		_mesh.add_child(tip)


func _apply_battery_contrast(root: Node) -> void:
	if root == null:
		return
	_contrast_mesh_walk(root)


func _contrast_mesh_walk(n: Node) -> void:
	if n is MeshInstance3D:
		_contrast_mesh_instance(n as MeshInstance3D)
	for c in n.get_children():
		_contrast_mesh_walk(c)


func _contrast_mesh_instance(mi: MeshInstance3D) -> void:
	var src: Material = mi.material_override
	if src == null:
		src = mi.get_active_material(0)
	if src == null and mi.mesh:
		src = mi.mesh.surface_get_material(0)
	_set_only_override(mi, _make_contrast_mat(src))


## material_override plus a surface override makes Godot 4.7 log
## "Parameter material is null" four times when the mesh is freed.
func _set_only_override(mi: MeshInstance3D, mat: Material) -> void:
	if mi == null:
		return
	if mi.mesh:
		for i in mi.mesh.get_surface_count():
			if mi.get_surface_override_material(i) != null:
				mi.set_surface_override_material(i, null)
	mi.material_override = mat


func _make_contrast_mat(src: Material) -> StandardMaterial3D:
	var mat: StandardMaterial3D
	if src is StandardMaterial3D:
		mat = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		mat = StandardMaterial3D.new()
	# Dark graphite core — baked albedo stays as detail, multiplied down vs asphalt
	mat.albedo_color = Color(0.18, 0.2, 0.22)
	mat.metallic = 0.42
	mat.roughness = 0.36
	mat.emission_enabled = true
	var has_art_emit: bool = mat.emission_texture != null
	if not has_art_emit and mat.albedo_texture != null:
		mat.emission_texture = mat.albedo_texture
	if has_art_emit:
		# v2 dedicated emission map — keep Art cyan/magenta, Godot energy boost
		mat.emission = Color(1.0, 1.0, 1.0)
		mat.emission_energy_multiplier = 4.0
	else:
		# v1 / placeholder: mint glow from albedo bands
		mat.emission = Color(0.55, 1.0, 0.7)
		mat.emission_energy_multiplier = 1.55
	mat.next_pass = _battery_rim_mat(Color(0.4, 1.0, 0.52), 2.1, 0.024)
	return mat


func _battery_rim_mat(col: Color, energy: float = 2.0, grow: float = 0.022) -> StandardMaterial3D:
	var rim := StandardMaterial3D.new()
	rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim.albedo_color = col
	rim.emission_enabled = true
	rim.emission = col
	rim.emission_energy_multiplier = energy
	rim.cull_mode = BaseMaterial3D.CULL_FRONT
	rim.grow = true
	rim.grow_amount = grow
	return rim


func _apply_value_look() -> void:
	if is_gold_coin():
		_apply_coin_look()
		return
	# Slight visual scale only — collision sphere unchanged (spawn/economy untouched)
	var s := Vector3(1.22, 1.22, 1.22)
	if is_high_value or coin_value >= 3:
		s = Vector3(1.36, 1.36, 1.36)
	elif floor_level == -1:
		s = Vector3(1.28, 1.28, 1.28)
	if _external_mesh and is_instance_valid(_external_mesh):
		_external_mesh.scale = s
		return
	if _mesh == null:
		return
	var mat := StandardMaterial3D.new()
	mat.metallic = 0.4
	mat.roughness = 0.34
	mat.emission_enabled = true
	if is_high_value or coin_value >= 3:
		mat.albedo_color = Color(0.08, 0.14, 0.08)
		mat.emission = Color(0.45, 1.0, 0.32)
		mat.emission_energy_multiplier = 1.7
		mat.next_pass = _battery_rim_mat(Color(0.55, 1.0, 0.38), 2.2, 0.02)
	elif floor_level == -1:
		mat.albedo_color = Color(0.07, 0.11, 0.12)
		mat.emission = Color(0.3, 1.0, 0.72)
		mat.emission_energy_multiplier = 1.55
		mat.next_pass = _battery_rim_mat(Color(0.35, 1.0, 0.7), 2.1, 0.02)
	else:
		mat.albedo_color = Color(0.07, 0.1, 0.1)
		mat.emission = Color(0.28, 1.0, 0.55)
		mat.emission_energy_multiplier = 1.5
		mat.next_pass = _battery_rim_mat(Color(0.4, 1.0, 0.52), 2.1, 0.02)
	_mesh.scale = s
	_set_only_override(_mesh, mat)


func _apply_coin_look() -> void:
	if _mesh == null:
		return
	var s := Vector3(1.08, 1.08, 1.08)
	if coin_value >= 3:
		s = Vector3(1.22, 1.22, 1.22)
	elif floor_level == -1 or coin_value >= 2:
		s = Vector3(1.14, 1.14, 1.14)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.48, 0.08)
	mat.metallic = 0.88
	mat.roughness = 0.22
	mat.emission_enabled = true
	if coin_value >= 3:
		mat.emission = Color(1.0, 0.92, 0.28)
		mat.emission_energy_multiplier = 2.1
		mat.next_pass = _battery_rim_mat(Color(1.0, 0.85, 0.2), 2.4, 0.016)
	elif floor_level == -1 or coin_value >= 2:
		mat.emission = Color(1.0, 0.72, 0.12)
		mat.emission_energy_multiplier = 1.85
		mat.next_pass = _battery_rim_mat(Color(1.0, 0.7, 0.15), 2.2, 0.014)
	else:
		mat.emission = Color(1.0, 0.78, 0.18)
		mat.emission_energy_multiplier = 1.7
		mat.next_pass = _battery_rim_mat(Color(1.0, 0.82, 0.22), 2.0, 0.012)
	_mesh.scale = s
	_set_only_override(_mesh, mat)
	_mesh.rotation_degrees.x = 90.0


func _on_body_entered(body: Node3D) -> void:
	_try_collect(body)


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
	magnet_target = null

	var amount: int = coin_value
	if body.has_method("collect_coin"):
		body.call("collect_coin", amount)

	collected.emit(amount)
	_play_collect_fx()


func _play_collect_fx() -> void:
	# Compact gold pop — magnet stacks many bursts; keep silhouette readable in ~0.3 s.
	var n: int = 5
	if _fx_live >= 2:
		n = 2
	elif _fx_live >= 1:
		n = 3
	var burst := GPUParticles3D.new()
	burst.one_shot = true
	burst.amount = n
	burst.lifetime = 0.22
	burst.explosiveness = 1.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 3.4
	pm.gravity = Vector3(0, -5, 0)
	pm.scale_min = 0.028
	pm.scale_max = 0.055
	var gold: bool = is_gold_coin()
	pm.color = Color(1.0, 0.82, 0.22, 0.55) if gold else Color(0.35, 1.0, 0.75, 0.5)
	burst.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.3, 0.5) if gold else Color(0.4, 1.0, 0.8, 0.45)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.18) if gold else Color(0.25, 0.95, 0.7)
	mat.emission_energy_multiplier = 1.35 if gold else 1.2
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = mat
	burst.draw_pass_1 = qm
	burst.position = global_position + Vector3(0, 0.5, 0)
	burst.emitting = true
	var parent := get_tree().current_scene
	if parent:
		_fx_live += 1
		parent.add_child(burst)
		get_tree().create_timer(0.3).timeout.connect(func () -> void:
			_fx_live = maxi(_fx_live - 1, 0)
			if is_instance_valid(burst):
				burst.queue_free()
		)

	var tw := create_tween()
	tw.set_parallel(true)
	if _mesh:
		tw.tween_property(_mesh, "scale", Vector3(1.8, 1.8, 1.8), 0.08)
	tw.tween_property(self, "scale", Vector3(0.15, 0.15, 0.15), 0.12)
	tw.set_parallel(false)
	tw.tween_callback(func () -> void:
		if _pooled:
			deactivate()
		else:
			destroy()
	)


func _try_despawn() -> void:
	var player := _find_player()
	if player and global_position.z > player.global_position.z + despawn_z_past_player:
		destroy()
		return
	if global_position.z > despawn_z_absolute:
		destroy()


func _find_player() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("player") as Node3D
