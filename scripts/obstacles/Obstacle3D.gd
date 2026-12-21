extends Area3D
class_name Obstacle3D
## 3D obstacle base (Low / High / Full).
## Scrolls +Z with world_speed (same idea as 2D Obstacle +Y scroll).
## Area3D so jump/roll can pass without physics block.

signal hit_player(body: Node3D)
signal despawned

enum Type {
	LOW, ## Jump over
	HIGH, ## Roll under (later)
	FULL, ## Change lane (later)
}

@export var obstacle_type: Type = Type.LOW
@export var lane: int = 1
@export var lane_positions: Array[float] = [-2.0, 0.0, 2.0]
## 0 = street, 1 = upper/train top, -1 = underground
@export var floor_level: int = 0
@export var floor_y_lower: float = 0.0
@export var floor_y_upper: float = 0.0
@export var floor_y_underground: float = -8.5
@export var floor_y_sky: float = 4.2
## FULL/train: standable top height (SS style run-on-top)
@export var climbable: bool = false
@export var platform_top_y: float = 1.7
@export var platform_length: float = 3.2
## FULL / hyperloop length along the track (1 = short pod ~3.5 m, 10 ≈ 35 m lane block)
@export var length_multiplier: float = 1.0
@export var length_multiplier_min: float = 1.0
@export var length_multiplier_max: float = 10.0
## When true, FULL builds multi-segment hyperloop visuals (rings + tube)
@export var hyperloop_style: bool = true

## Scroll speed m/s. -1 = use base_speed or speed source
var _scroll_speed: float = -1.0
@export var base_speed: float = 12.0
@export var paused: bool = false

## Despawn when Z is this far past the player (behind camera)
@export var despawn_z_past_player: float = 12.0
@export var despawn_z_absolute: float = 40.0

## LOW: feet Y above floor to count as vaulted over the barrier
@export var low_clear_height: float = 0.72
## Half-depth (Z) for authoritative hit poll. Keep tight so jump timing feels fair.
@export var hit_z_half: float = 0.58

var _has_hit: bool = false
## LOW: once player vaulted high enough while near, never re-hit on landing
var _cleared: bool = false
var _active: bool = true
var _pooled: bool = false

@onready var _mesh: MeshInstance3D = get_node_or_null("MeshInstance3D") as MeshInstance3D
@onready var _collision: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D

var _warn_pulse: float = 0.0
var _base_scale: Vector3 = Vector3.ONE
var _accent_done: bool = false
var _platform: StaticBody3D = null
var _hull: StaticBody3D = null
var _hyperloop_root: Node3D = null
## Cached short (1×) body/collision Z for length scaling
var _base_body_z: float = 3.5
var _base_col_z: float = 3.1
var _base_platform_length: float = 3.2
var _base_despawn_past: float = 12.0
var _length_bases_cached: bool = false
## One shared material per color. Warning pulse duplicates it for this obstacle only.
static var _live: Array[Obstacle3D] = []
static var _mat_cache: Dictionary = {}
## Primitive meshes survive AssetWarmup free() so later FULL rebuilds skip torus gen.
static var _mesh_cache: Dictionary = {}
var _local_type_mat: StandardMaterial3D = null
## Last built hyperloop (pooled reuse skips a 60 ms rebuild when mul/style match).
var _visual_mul: float = -1.0
var _visual_hyper: bool = false
var _col_owned: bool = false


func _enter_tree() -> void:
	if not _live.has(self):
		_live.append(self)


func _exit_tree() -> void:
	_live.erase(self)


static func live_list() -> Array[Obstacle3D]:
	return _live


## Z distance past which blocks_lane_entry is false. Player scan uses this window.
func lane_block_z_window() -> float:
	return _hit_z_half_extent() + 0.35


func _ready() -> void:
	add_to_group("obstacles")
	# Layer 2 = obstacles (Area hit), mask 1 = player
	collision_layer = 2
	collision_mask = 1
	monitoring = true
	monitorable = true
	_base_scale = scale
	_cache_length_bases()
	_apply_lane()
	_apply_premium_look()
	if climbable or obstacle_type == Type.FULL:
		_ensure_climb_platform()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if not _active or paused:
		return
	var speed: float = get_scroll_speed()
	if speed > 0.0:
		# Toward +Z (past the player standing at z≈0, looking -Z)
		global_position.z += speed * delta
	_update_warning(delta)
	# Moving Area can miss body_entered — poll near contact
	_poll_overlap_hit()
	_try_despawn()


func _poll_overlap_hit() -> void:
	if not _active or _has_hit or _cleared or paused:
		return
	var player := _find_player()
	if player == null:
		return
	# Authoritative distance hit — do not rely only on Area3D overlap (can miss).
	# Use a tight Z window (barrier depth), not a long corridor that kills on landing.
	var dz: float = absf(global_position.z - player.global_position.z)
	var half_z: float = _hit_z_half_extent()
	if dz > half_z:
		return
	_try_hit(player)


func _hit_z_half_extent() -> float:
	# Prefer actual collision half-depth + small forgiveness
	if _collision and _collision.shape is BoxShape3D:
		var box := _collision.shape as BoxShape3D
		var half: float = box.size.z * 0.5 + 0.10
		# LOW barriers: stay snug so jump-over is judged at the body, not far ahead
		if obstacle_type == Type.LOW:
			return minf(half, maxf(hit_z_half, 0.45))
		return half
	if obstacle_type == Type.LOW:
		return hit_z_half
	return 0.95


func _update_warning(delta: float) -> void:
	# Strong neon pulse ~0.7s before impact — only on player's current floor
	var player := _find_player()
	if player == null:
		return
	var p_floor: int = int(player.get("floor_level")) if player.get("floor_level") != null else 0
	if p_floor != floor_level:
		scale = _base_scale
		_set_warn_emission(0.0)
		return
	var speed: float = get_scroll_speed()
	if speed <= 0.1:
		scale = _base_scale
		return
	# Warning window ~0.65–0.8 s before impact; long FULL warns earlier (lane shutdown)
	var warn_dist: float = speed * 0.72
	if obstacle_type == Type.FULL and length_multiplier > 1.5:
		warn_dist += platform_length * 0.35
	var dist_ahead: float = player.global_position.z - global_position.z # positive when obstacle is ahead
	if global_position.z < player.global_position.z - 0.8 and dist_ahead > 0.0 and dist_ahead <= maxf(warn_dist, 4.0) + 2.2:
		var prox: float = clampf(1.0 - dist_ahead / maxf(warn_dist + 2.2, 1.0), 0.0, 1.0)
		_warn_pulse += delta * (8.0 + prox * 10.0)
		# Glow only — do not vibrate or scale-pulse the mesh
		scale = _base_scale
		_set_warn_emission(0.9 + prox * 2.6)
	else:
		scale = _base_scale
		_warn_pulse = 0.0
		_set_warn_emission(0.0)


func _set_warn_emission(extra: float) -> void:
	if _mesh == null:
		return
	var shared := _shared_type_mat(obstacle_type)
	if extra <= 0.001:
		if _local_type_mat != null:
			_swap_override(_local_type_mat, shared)
			_local_type_mat = null
		return
	if _local_type_mat == null:
		_local_type_mat = shared.duplicate() as StandardMaterial3D
		_swap_override(shared, _local_type_mat)
		if _mesh.material_override != _local_type_mat:
			_mesh.material_override = _local_type_mat
	var base_e: float = 2.2
	match obstacle_type:
		Type.LOW:
			base_e = 2.4
		Type.HIGH:
			base_e = 2.2
		Type.FULL:
			base_e = 2.0
	_local_type_mat.emission_energy_multiplier = base_e + extra


func _swap_override(old_m: Material, new_m: Material) -> void:
	_swap_override_on(self, old_m, new_m)


func _swap_override_on(n: Node, old_m: Material, new_m: Material) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).material_override == old_m:
		(n as MeshInstance3D).material_override = new_m
	for c in n.get_children():
		_swap_override_on(c, old_m, new_m)


# ===========================================================================
# Public API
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


## setup(lane, spawn_z, scroll_speed, floor_level, length_multiplier)
## length_multiplier: 1 = short FULL; 3–10 = long lane-shutdown train
func setup(p_lane: int, spawn_z: float, scroll_speed: float, p_floor: int = 0, p_length_mul: float = 1.0) -> void:
	lane = p_lane
	# 0 = street, 1 = upper/train path, -1 = underground
	floor_level = p_floor
	_apply_lane()
	global_position.z = spawn_z
	global_position.y = _y_for_floor(floor_level)
	set_scroll_speed(scroll_speed)
	paused = false
	_has_hit = false
	_cleared = false
	_active = true
	visible = true
	monitoring = true
	scale = Vector3.ONE
	_base_scale = Vector3.ONE
	_warn_pulse = 0.0
	if _collision:
		_collision.disabled = false
	# UG FULL: type-colored box (street hyperloop tube stays on floor 0/1).
	# Restore true on street reuse — a pooled UG node must not stay a plain box.
	if obstacle_type == Type.FULL:
		hyperloop_style = floor_level != -1
	if climbable or obstacle_type == Type.FULL:
		apply_length_multiplier(p_length_mul)
		_ensure_climb_platform()
	else:
		length_multiplier = 1.0
		# Ensure front X exists after setup (HIGH may lack MeshInstance3D at _ready accents)
		_ensure_front_x_for_type()
	# UG fog eats unlit scene meshes — type colors on every body so LOW/HIGH/FULL read
	if floor_level == -1:
		_apply_ug_type_look()
		if obstacle_type == Type.FULL and not hyperloop_style and not _has_front_x():
			_add_front_x_mark(Vector3(0.0, 0.9, platform_length * 0.5 + 0.04), 1.15, 0.16, Color(1.0, 0.95, 0.2))


func _cache_length_bases() -> void:
	if _length_bases_cached:
		return
	_base_platform_length = platform_length
	_base_despawn_past = despawn_z_past_player
	if _mesh and _mesh.mesh is BoxMesh:
		_base_body_z = (_mesh.mesh as BoxMesh).size.z
	if _collision and _collision.shape is BoxShape3D:
		_base_col_z = (_collision.shape as BoxShape3D).size.z
	_length_bases_cached = true


## Build FULL as a hyperloop pod/train of variable length along −Z (track ahead).
## mul 1 ≈ short pod · 3–4 medium · 6–8 long lane-block · 10 mega.
func apply_length_multiplier(mul: float) -> void:
	_cache_length_bases()
	var new_mul: float = clampf(mul, length_multiplier_min, length_multiplier_max)
	var want_hyper: bool = hyperloop_style and obstacle_type == Type.FULL
	if (
		_hyperloop_root != null and is_instance_valid(_hyperloop_root)
		and _hull != null and is_instance_valid(_hull)
		and is_equal_approx(_visual_mul, new_mul)
		and _visual_hyper == want_hyper
	):
		length_multiplier = new_mul
		return
	# Pooled street trains keep the tube they built at warmup and only move it.
	if want_hyper and new_mul >= 3.0 and _resize_long_tube(new_mul):
		_visual_mul = length_multiplier
		_visual_hyper = true
		return
	length_multiplier = new_mul
	# Base segment ~3.5 m; total length clearly readable from chase cam
	var body_z: float = maxf(_base_body_z * length_multiplier, 4.0)
	var body_y: float = 1.75
	var body_x: float = 1.55
	platform_length = body_z
	platform_top_y = body_y + 0.06
	despawn_z_past_player = _base_despawn_past + body_z * 0.6
	despawn_z_absolute = maxf(despawn_z_absolute, 45.0 + body_z)

	# Hide stock scene meshes — hyperloop rebuild owns the silhouette
	if _mesh:
		_mesh.visible = false
	for child_name in ["Stripe", "NeonL", "NeonR", "Cab", "Chevron1", "Chevron2", "Beacon", "WarnBeacon"]:
		var n := get_node_or_null(child_name)
		if n is Node3D:
			(n as Node3D).visible = false
	for c in get_children():
		if c is Node3D and String(c.name).begins_with("FrontX"):
			(c as Node3D).visible = false

	if _collision and _collision.shape is BoxShape3D:
		var cs := (_collision.shape as BoxShape3D).duplicate() as BoxShape3D
		cs.size = Vector3(body_x, body_y * 0.92, body_z)
		_collision.shape = cs
		_collision.position = Vector3(0.0, body_y * 0.5, 0.0)

	_ensure_hull_body(body_z, body_y)
	if hyperloop_style and obstacle_type == Type.FULL:
		_build_hyperloop_visual(body_x, body_y, body_z)
	else:
		_build_simple_full_box(body_x, body_y, body_z)

	if _platform != null and is_instance_valid(_platform):
		_platform.visible = false
		_platform.queue_free()
		_platform = null
	_ensure_climb_platform()
	_visual_mul = length_multiplier
	_visual_hyper = want_hyper


## Physics wall for FULL — solid lane block (CharacterBody hits layer 4).
func _ensure_hull_body(body_z: float, body_y: float) -> void:
	if _hull != null and is_instance_valid(_hull):
		var kept := _hull.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if kept != null and kept.shape is BoxShape3D:
			(kept.shape as BoxShape3D).size = Vector3(1.55, body_y, body_z)
			kept.position = Vector3(0.0, body_y * 0.5 + 0.02, 0.0)
			return
		_hull.queue_free()
		_hull = null
	_hull = StaticBody3D.new()
	_hull.name = "HullBlock"
	_hull.collision_layer = 4
	_hull.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.55, body_y, body_z)
	col.shape = box
	col.position = Vector3(0.0, body_y * 0.5 + 0.02, 0.0)
	_hull.add_child(col)
	add_child(_hull)


func _clear_hyperloop_visual() -> void:
	if _hyperloop_root != null and is_instance_valid(_hyperloop_root):
		_hyperloop_root.queue_free()
	_hyperloop_root = null


func _build_simple_full_box(body_x: float, body_y: float, body_z: float) -> void:
	_clear_hyperloop_visual()
	_hyperloop_root = Node3D.new()
	_hyperloop_root.name = "HyperloopVisual"
	add_child(_hyperloop_root)
	var body := MeshInstance3D.new()
	body.mesh = _cached_box(Vector3(body_x, body_y, body_z))
	body.position.y = body_y * 0.5
	body.material_override = _make_type_mat(Type.FULL)
	_hyperloop_root.add_child(body)


## Multi-segment hyperloop tube + rings so length is obvious from the chase cam.
func _build_hyperloop_visual(body_x: float, body_y: float, body_z: float) -> void:
	_clear_hyperloop_visual()
	_hyperloop_root = Node3D.new()
	_hyperloop_root.name = "HyperloopVisual"
	add_child(_hyperloop_root)
	# mul>=3 must read as a ringed tube from the chase cam, not a pink X crate
	if length_multiplier >= 3.0:
		_build_long_tube_visual(body_x, body_y, body_z)
		return

	var seg_len: float = 3.2
	var segments: int = maxi(int(ceil(body_z / seg_len)), 1)
	var actual_seg: float = body_z / float(segments)
	var mat_body := _hyper_mat(Color(0.28, 0.04, 0.48), 1.6)
	var mat_ring := _hyper_mat(Color(1.0, 0.88, 0.15), 3.4)
	var mat_rail := _hyper_mat(Color(1.0, 0.18, 0.82), 2.4)
	var mat_front := _hyper_mat(Color(0.32, 0.05, 0.52), 1.8)

	# Continuous undercarriage tube
	var tube := MeshInstance3D.new()
	tube.mesh = _cached_box(Vector3(body_x * 0.92, body_y * 0.72, body_z * 0.98))
	tube.position = Vector3(0.0, body_y * 0.42, 0.0)
	tube.material_override = mat_body
	_hyperloop_root.add_child(tube)

	# Top running deck (visual; climb platform is separate StaticBody)
	var deck := MeshInstance3D.new()
	deck.mesh = _cached_box(Vector3(body_x * 1.02, 0.12, body_z * 0.98))
	deck.position = Vector3(0.0, body_y + 0.02, 0.0)
	deck.material_override = _hyper_mat(Color(0.22, 0.24, 0.32), 0.35)
	_hyperloop_root.add_child(deck)

	# Segment pods + neon rings (read as hyperloop cars)
	for i in range(segments):
		var z_c: float = -body_z * 0.5 + actual_seg * (float(i) + 0.5)
		var pod := MeshInstance3D.new()
		pod.mesh = _cached_box(Vector3(body_x * 0.88, body_y * 0.55, actual_seg * 0.72))
		pod.position = Vector3(0.0, body_y * 0.55, z_c)
		pod.material_override = mat_body
		_hyperloop_root.add_child(pod)
		# Ring joint at segment boundary (except after last)
		if i < segments - 1:
			var ring_z: float = -body_z * 0.5 + actual_seg * float(i + 1)
			var ring := MeshInstance3D.new()
			ring.mesh = _cached_torus(0.55, 0.78, 12, 20)
			ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			ring.position = Vector3(0.0, body_y * 0.5, ring_z)
			ring.material_override = mat_ring
			_hyperloop_root.add_child(ring)

	# Side neon rails full length
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		rail.mesh = _cached_box(Vector3(0.08, 0.18, body_z * 0.96))
		rail.position = Vector3(side * body_x * 0.52, body_y * 0.35, 0.0)
		rail.material_override = mat_rail
		_hyperloop_root.add_child(rail)

	# Front face toward player (+Z) — big X so "lane block" reads instantly
	var face := MeshInstance3D.new()
	face.mesh = _cached_box(Vector3(body_x * 0.95, body_y * 0.9, 0.18))
	face.position = Vector3(0.0, body_y * 0.5, body_z * 0.5 - 0.05)
	face.material_override = mat_front
	_hyperloop_root.add_child(face)
	for sign_x in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		arm.mesh = _cached_box(Vector3(0.18, body_y * 0.75, 0.12))
		arm.rotation_degrees = Vector3(0.0, 0.0, 35.0 * sign_x)
		arm.position = Vector3(0.0, body_y * 0.5, body_z * 0.5 + 0.02)
		arm.material_override = _hyper_mat(Color(1.0, 0.95, 0.2), 6.0)
		_hyperloop_root.add_child(arm)

	# Nose/cab further ahead (−Z)
	var nose := MeshInstance3D.new()
	nose.mesh = _cached_box(Vector3(body_x * 0.7, body_y * 0.45, minf(1.4, body_z * 0.15)))
	nose.position = Vector3(0.0, body_y * 0.7, -body_z * 0.5 + 0.4)
	nose.material_override = mat_ring
	_hyperloop_root.add_child(nose)


## Long FULL: deep-purple hull + yellow rings/X. Chase cam looks −Z at the +Z cap.
func _build_long_tube_visual(body_x: float, body_y: float, body_z: float) -> void:
	var radius: float = clampf(body_x * 0.45, 0.62, 0.76)
	var tube_y: float = 0.82
	var mat_body := _hyper_mat(Color(0.26, 0.03, 0.44), 1.4)
	var mat_ring := _hyper_mat(Color(1.0, 0.88, 0.12), 3.6)
	var mat_rim := _hyper_mat(Color(1.0, 0.9, 0.18), 4.0)
	var mat_rail := _hyper_mat(Color(1.0, 0.18, 0.82), 2.2)
	var mat_deck := _hyper_mat(Color(0.2, 0.22, 0.3), 0.3)
	var mat_x := _hyper_mat(Color(1.0, 0.95, 0.18), 4.4)

	var tube := MeshInstance3D.new()
	tube.name = "Tube"
	tube.mesh = _cached_cyl(radius, radius, body_z * 0.98, 20, 1)
	tube.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	tube.position = Vector3(0.0, tube_y, 0.0)
	tube.material_override = mat_body
	_hyperloop_root.add_child(tube)

	# Deck narrower than the rings so hoops stay the silhouette
	var deck := MeshInstance3D.new()
	deck.name = "Deck"
	deck.mesh = _cached_box(Vector3(radius * 1.65, 0.10, body_z * 0.94))
	deck.position = Vector3(0.0, body_y + 0.02, 0.0)
	deck.material_override = mat_deck
	_hyperloop_root.add_child(deck)
	# Bright silver-white roof catwalk edge strips so climbable hyperloop deck reads from behind
	var mat_trim := _hyper_mat(Color(0.88, 0.94, 1.0), 2.2)
	for trim_side in [-1.0, 1.0]:
		var trim := MeshInstance3D.new()
		trim.name = "DeckTrimL" if trim_side < 0.0 else "DeckTrimR"
		trim.mesh = _cached_box(Vector3(0.07, 0.07, body_z * 0.94))
		trim.position = Vector3(trim_side * (radius * 0.80), body_y + 0.09, 0.0)
		trim.material_override = mat_trim
		_hyperloop_root.add_child(trim)

	# Always 12 rings so a pooled train can grow without building new meshes.
	var rings_n: int = clampi(int(round(body_z / 2.55)), 3, 12)
	var ring_mesh: TorusMesh = _cached_torus(radius * 0.88, radius * 1.62, 24, 16)
	for i in range(12):
		var t: float = float(i) / float(maxi(rings_n - 1, 1))
		var ring_z: float = lerpf(body_z * 0.47, -body_z * 0.47, t)
		var ring := MeshInstance3D.new()
		ring.name = "Ring%d" % i
		ring.mesh = ring_mesh
		ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		ring.position = Vector3(0.0, tube_y, ring_z)
		ring.material_override = mat_ring
		ring.visible = i < rings_n
		_hyperloop_root.add_child(ring)

	# Mouth rim at +Z (toward player) — circle, not a crate face
	var rim := MeshInstance3D.new()
	rim.name = "MouthRim"
	rim.mesh = _cached_torus(radius * 0.72, radius * 1.78, 24, 16)
	rim.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	rim.position = Vector3(0.0, tube_y, body_z * 0.5 - 0.04)
	rim.material_override = mat_rim
	_hyperloop_root.add_child(rim)

	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		rail.name = "RailL" if side < 0.0 else "RailR"
		rail.mesh = _cached_box(Vector3(0.07, 0.12, body_z * 0.94))
		rail.position = Vector3(side * (radius + 0.06), tube_y, 0.0)
		rail.material_override = mat_rail
		_hyperloop_root.add_child(rail)

	# Small warning X inside the rim (must stay smaller than the hoop)
	var x_z: float = body_z * 0.5 + 0.06
	for sign_x in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		arm.name = "WarnX"
		arm.mesh = _cached_box(Vector3(0.11, radius * 1.15, 0.08))
		arm.rotation_degrees = Vector3(0.0, 0.0, 38.0 * sign_x)
		arm.position = Vector3(0.0, tube_y, x_z)
		arm.material_override = mat_x
		_hyperloop_root.add_child(arm)

	var nose := MeshInstance3D.new()
	nose.name = "Nose"
	nose.mesh = _cached_sphere(radius * 0.92, radius * 1.84, 16, 8)
	nose.position = Vector3(0.0, tube_y, -body_z * 0.5 + radius * 0.2)
	nose.material_override = mat_ring
	_hyperloop_root.add_child(nose)


## Move the warmed tube to a new length. False if this node has no long tube yet.
func _resize_long_tube(new_mul: float) -> bool:
	if _hyperloop_root == null or not is_instance_valid(_hyperloop_root):
		return false
	var tube := _hyperloop_root.get_node_or_null("Tube") as MeshInstance3D
	if tube == null or tube.mesh == null:
		return false
	_cache_length_bases()
	length_multiplier = new_mul
	var body_z: float = maxf(_base_body_z * new_mul, 4.0)
	var body_y: float = 1.75
	var body_x: float = 1.55
	platform_length = body_z
	platform_top_y = body_y + 0.06
	despawn_z_past_player = _base_despawn_past + body_z * 0.6
	despawn_z_absolute = maxf(despawn_z_absolute, 45.0 + body_z)
	var radius: float = clampf(body_x * 0.45, 0.62, 0.76)
	var tube_y: float = 0.82
	_hyperloop_root.visible = true
	var mesh_h := 1.0
	if tube.mesh is CylinderMesh:
		mesh_h = maxf((tube.mesh as CylinderMesh).height, 0.001)
	tube.scale = Vector3(1.0, (body_z * 0.98) / mesh_h, 1.0)
	tube.position = Vector3(0.0, tube_y, 0.0)
	var deck := _hyperloop_root.get_node_or_null("Deck") as MeshInstance3D
	if deck != null and deck.mesh is BoxMesh:
		var authored := maxf((deck.mesh as BoxMesh).size.z, 0.001)
		deck.scale = Vector3(1.0, 1.0, (body_z * 0.94) / authored)
		deck.position = Vector3(0.0, body_y + 0.02, 0.0)
	var rings_n: int = clampi(int(round(body_z / 2.55)), 3, 12)
	var shown := 0
	for c in _hyperloop_root.get_children():
		if not (c is MeshInstance3D):
			continue
		var nm := String(c.name)
		var mi := c as MeshInstance3D
		if nm.begins_with("Ring"):
			if shown < rings_n:
				var t: float = float(shown) / float(maxi(rings_n - 1, 1))
				mi.position = Vector3(0.0, tube_y, lerpf(body_z * 0.47, -body_z * 0.47, t))
				mi.visible = true
				shown += 1
			else:
				mi.visible = false
		elif nm == "MouthRim":
			mi.position = Vector3(0.0, tube_y, body_z * 0.5 - 0.04)
		elif nm == "Nose":
			mi.position = Vector3(0.0, tube_y, -body_z * 0.5 + radius * 0.2)
		elif nm.begins_with("WarnX"):
			mi.position = Vector3(0.0, tube_y, body_z * 0.5 + 0.06)
		elif nm == "RailL" or nm == "RailR":
			if mi.mesh is BoxMesh:
				var rz := maxf((mi.mesh as BoxMesh).size.z, 0.001)
				mi.scale = Vector3(1.0, 1.0, (body_z * 0.94) / rz)
			var side := -1.0 if nm == "RailL" else 1.0
			mi.position = Vector3(side * (radius + 0.06), tube_y, 0.0)
		elif nm == "DeckTrimL" or nm == "DeckTrimR":
			if mi.mesh is BoxMesh:
				var tz := maxf((mi.mesh as BoxMesh).size.z, 0.001)
				mi.scale = Vector3(1.0, 1.0, (body_z * 0.94) / tz)
			var tside := -1.0 if nm == "DeckTrimL" else 1.0
			mi.position = Vector3(tside * (radius * 0.80), body_y + 0.09, 0.0)
	if _collision != null and _collision.shape is BoxShape3D:
		var cs := _collision.shape as BoxShape3D
		if not _col_owned:
			cs = cs.duplicate() as BoxShape3D
			_collision.shape = cs
			_col_owned = true
		cs.size = Vector3(body_x, body_y * 0.92, body_z)
		_collision.position = Vector3(0.0, body_y * 0.5, 0.0)
	_ensure_hull_body(body_z, body_y)
	_fit_climb_platform()
	return true


func _fit_climb_platform() -> void:
	if _platform == null or not is_instance_valid(_platform):
		_ensure_climb_platform()
		return
	for c in _platform.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			((c as CollisionShape3D).shape as BoxShape3D).size.z = platform_length
			(c as CollisionShape3D).position.y = platform_top_y


func _hyper_mat(col: Color, emission: float) -> StandardMaterial3D:
	return _cached_std(col, col, emission, 0.55, 0.22)


static func _cached_std(albedo: Color, emission: Color, energy: float, metallic: float, roughness: float) -> StandardMaterial3D:
	var key := "%s|%s|%.3f|%.2f|%.2f" % [albedo, emission, energy, metallic, roughness]
	var existing: Variant = _mat_cache.get(key)
	if existing is StandardMaterial3D:
		return existing as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	mat.emission_enabled = true
	mat.emission = emission
	mat.emission_energy_multiplier = energy
	_mat_cache[key] = mat
	return mat


static func _cached_box(size: Vector3) -> BoxMesh:
	var key := "box:%.4f,%.4f,%.4f" % [size.x, size.y, size.z]
	var existing: Variant = _mesh_cache.get(key)
	if existing is BoxMesh:
		return existing as BoxMesh
	var m := BoxMesh.new()
	m.size = size
	_mesh_cache[key] = m
	return m


static func _cached_torus(inner: float, outer: float, rings: int, segs: int) -> TorusMesh:
	var key := "tor:%.4f,%.4f,%d,%d" % [inner, outer, rings, segs]
	var existing: Variant = _mesh_cache.get(key)
	if existing is TorusMesh:
		return existing as TorusMesh
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = rings
	m.ring_segments = segs
	_mesh_cache[key] = m
	return m


static func _cached_cyl(top_r: float, bot_r: float, height: float, radial: int, rings: int) -> CylinderMesh:
	var key := "cyl:%.4f,%.4f,%.4f,%d,%d" % [top_r, bot_r, height, radial, rings]
	var existing: Variant = _mesh_cache.get(key)
	if existing is CylinderMesh:
		return existing as CylinderMesh
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = height
	m.radial_segments = radial
	m.rings = rings
	_mesh_cache[key] = m
	return m


static func _cached_sphere(radius: float, height: float, radial: int, rings: int) -> SphereMesh:
	var key := "sph:%.4f,%.4f,%d,%d" % [radius, height, radial, rings]
	var existing: Variant = _mesh_cache.get(key)
	if existing is SphereMesh:
		return existing as SphereMesh
	var m := SphereMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = radial
	m.rings = rings
	_mesh_cache[key] = m
	return m


func _y_for_floor(fl: int) -> float:
	match fl:
		2:
			return floor_y_sky
		1:
			return floor_y_upper if floor_y_upper > 0.01 else 0.0
		-1:
			return floor_y_underground
		_:
			return floor_y_lower


func set_pooled(value: bool) -> void:
	_pooled = value


func deactivate() -> void:
	_active = false
	visible = false
	monitoring = false
	if _collision:
		_collision.set_deferred("disabled", true)
	despawned.emit()


func destroy() -> void:
	if _pooled:
		deactivate()
	else:
		_active = false
		queue_free()


# ===========================================================================
# Internals
# ===========================================================================

func _apply_lane() -> void:
	if lane_positions.is_empty():
		return
	lane = clampi(lane, 0, lane_positions.size() - 1)
	global_position.x = lane_positions[lane]


func _on_body_entered(body: Node3D) -> void:
	_try_hit(body)


## Used by Player3D lane buffer / side-block — true if entering this lane is unsafe now.
func blocks_lane_entry(player: Node3D, target_lane: int) -> bool:
	if not _active or _has_hit or _cleared or paused:
		return false
	if target_lane != lane:
		return false
	if player == null:
		return false
	# Wrong floor → not a blocker for that path
	var p_floor: Variant = player.get("floor_level")
	if p_floor != null and int(p_floor) != floor_level:
		if not (floor_level == 0 and int(p_floor) == 1 and (climbable or obstacle_type == Type.FULL)):
			return false
	# Only when obstacle is beside the player (same Z window as a hit)
	var dz: float = absf(global_position.z - player.global_position.z)
	if dz > _hit_z_half_extent() + 0.35:
		return false
	# Jump / roll / roof clearances match hit rules
	match obstacle_type:
		Type.LOW:
			if _player_clears_low(player) or _player_rising_over_low(player):
				return false
		Type.HIGH:
			if player.get("is_rolling") == true:
				return false
		Type.FULL:
			if _player_on_top(player):
				return false
		_:
			pass
	return true


func _try_hit(body: Node) -> void:
	if not _active or _has_hit or _cleared or paused:
		return
	if body == null:
		return
	var is_player: bool = body.is_in_group("player") or body.has_method("kill")
	if not is_player:
		return

	# Invuln: skip this frame, keep obstacle armed
	if body.get("is_invulnerable") == true:
		return
	if body.get("is_dead") == true:
		return

	# Wrong floor → no hit (street / train top / underground)
	var p_floor: Variant = body.get("floor_level")
	if p_floor != null and int(p_floor) != floor_level:
		# Allow train tops (floor 1) to interact with street FULL when running on roof
		if not (floor_level == 0 and int(p_floor) == 1 and (climbable or obstacle_type == Type.FULL)):
			return

	# Lane: prefer X distance (works mid-tween); integer lane as backup
	if body is Node3D:
		var bx: float = (body as Node3D).global_position.x
		var my_x: float = global_position.x
		# FULL lane-blocks: slightly wider so you cannot graze through
		var lane_half: float = 1.05 if obstacle_type == Type.FULL else 0.95
		if absf(bx - my_x) > lane_half:
			return
	else:
		var p_lane: Variant = body.get("lane")
		if p_lane != null and int(p_lane) != lane:
			return

	# Side entry: bounce (no kill). FULL still bounces — solid hull also stops the body.
	if body.has_method("should_ignore_side_hit") and bool(body.call("should_ignore_side_hit", self)):
		if body.has_method("on_side_blocked_by_obstacle"):
			body.call("on_side_blocked_by_obstacle", self)
		return

	# Tight jump-boost → obstacle: land on the pad, not a clip-through death.
	# True hits (no claimable boost in this lane/Z) still kill; empty bank still kills.
	if body.has_method("jump_boost_blocks_obstacle_hit") and bool(body.call("jump_boost_blocks_obstacle_hit")):
		return

	match obstacle_type:
		Type.LOW:
			if _player_clears_low(body):
				_cleared = true
				return
			if _player_rising_over_low(body):
				return
		Type.HIGH:
			if body.get("is_rolling") == true:
				return
		Type.FULL:
			# Only safe if standing on the roof — jump into the wall = hit
			if _player_on_top(body):
				return
		_:
			pass

	if not body.has_method("kill"):
		return
	var res: Variant = body.call("kill")
	if res == false:
		return
	_has_hit = true
	hit_player.emit(body as Node3D)
	set_deferred("monitoring", false)


func _player_clears_low(body: Node) -> bool:
	if not (body is Node3D):
		return false
	var feet_y: float = (body as Node3D).global_position.y
	var base_y: float = _y_for_floor(floor_level)
	# Barrier top ~0.72; feet origin + capsule bottom ≈ feet_y + 0.27
	# Clear when feet are high enough that the body is over the bar.
	var need: float = base_y + maxf(low_clear_height * 0.55, 0.40)
	if feet_y < need:
		return false
	# Standing on something tall (train) can also clear; same-height stand never reaches need
	return true


func _player_rising_over_low(body: Node) -> bool:
	## Grace only while ascending and already off the ground a bit.
	## Prevents "front-edge kill" when a proper jump is still going up.
	if body.get("is_jumping") != true:
		return false
	if not (body is CharacterBody3D):
		return false
	var cb := body as CharacterBody3D
	if cb.velocity.y <= 0.5:
		return false
	var base_y: float = _y_for_floor(floor_level)
	# Must have left the ground — no frame-1 phasing through
	return cb.global_position.y >= base_y + 0.28


func _player_on_top(body: Node) -> bool:
	if not (body is Node3D):
		return false
	var py: float = (body as Node3D).global_position.y
	var base_y: float = _y_for_floor(floor_level)
	# Must be clearly on the roof — partial jump into the wall still counts as hit
	return py >= base_y + platform_top_y * 0.88


func _body_in_other_lane(body: Node3D) -> bool:
	if lane_positions.is_empty():
		return false
	var x: float = body.global_position.x
	var my_x: float = lane_positions[clampi(lane, 0, lane_positions.size() - 1)]
	# Halfway toward another lane counts as clear
	return absf(x - my_x) > 0.85


func _try_despawn() -> void:
	var player := _find_player()
	if player:
		if global_position.z > player.global_position.z + despawn_z_past_player:
			destroy()
			return
	if global_position.z > despawn_z_absolute:
		destroy()


func _find_player() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("player") as Node3D


## Solid roof so player can run on top (Subway Surfers train).
func _ensure_climb_platform() -> void:
	climbable = true
	if _platform != null and is_instance_valid(_platform):
		return
	_platform = StaticBody3D.new()
	_platform.name = "ClimbPlatform"
	_platform.collision_layer = 4
	_platform.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.65, 0.22, platform_length)
	col.shape = box
	col.position = Vector3(0.0, platform_top_y, 0.0)
	_platform.add_child(col)
	# Long hyperloop: tube + rings own the look. Keep collision; skip cyan slab / crate bands.
	if hyperloop_style and length_multiplier >= 3.0:
		add_child(_platform)
		add_to_group("platforms")
		return
	# Steel deck — not a cyan runway
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(1.7, 0.14, platform_length)
	deck.mesh = dm
	deck.position = Vector3(0.0, platform_top_y, 0.0)
	var deck_e: float = 0.25 if length_multiplier < 2.5 else 0.4
	var mat := _cached_std(Color(0.2, 0.22, 0.3), Color(0.28, 0.32, 0.42), deck_e, 0.7, 0.32)
	deck.material_override = mat
	_platform.add_child(deck)
	# Thin yellow edge rails (matches FULL X, not path-cyan)
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.05, 0.16, platform_length * 0.95)
		rail.mesh = rb
		rail.position = Vector3(side * 0.72, platform_top_y + 0.1, 0.0)
		var rail_e: float = 1.4 if length_multiplier < 2.5 else 1.8
		rail.material_override = _cached_std(Color(1.0, 0.88, 0.15), Color(1.0, 0.85, 0.12), rail_e, 0.0, 1.0)
		_platform.add_child(rail)
	# Long trains: extra mid-body neon rings so length reads clearly
	if length_multiplier >= 3.0:
		var segments: int = clampi(int(length_multiplier) - 1, 2, 8)
		for i in range(segments):
			var t: float = (float(i) + 1.0) / float(segments + 1)
			var z: float = lerpf(-platform_length * 0.45, platform_length * 0.45, t)
			var band := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(1.72, 0.08, 0.18)
			band.mesh = bb
			band.position = Vector3(0.0, platform_top_y * 0.55, z)
			band.material_override = _cached_std(Color(1.0, 0.2, 0.95), Color(1.0, 0.15, 1.0), 2.8, 0.0, 1.0)
			_platform.add_child(band)
	add_child(_platform)
	add_to_group("platforms")


## Stronger body emission when this FULL is a long lane-shutdown unit.
func _apply_long_full_silhouette() -> void:
	if obstacle_type != Type.FULL or length_multiplier < 2.5:
		return
	if _mesh:
		# Same boosted purple as before, but not a mutate of the shared FULL mat.
		_mesh.material_override = _cached_std(Color(0.55, 0.02, 0.85), Color(0.45, 0.08, 0.72), 3.8, 0.55, 0.22)


func _make_type_mat(p_type: Type) -> StandardMaterial3D:
	return _shared_type_mat(p_type)


func _shared_type_mat(p_type: Type) -> StandardMaterial3D:
	## One material per type. LOW red / HIGH orange / FULL purple.
	var albedo := Color(0.85, 0.85, 0.9)
	var emission := Color(0.85, 0.85, 0.9)
	var energy := 2.0
	match p_type:
		Type.LOW:
			albedo = Color(1.0, 0.02, 0.12)
			emission = Color(1.0, 0.0, 0.08)
			energy = 3.6
		Type.HIGH:
			albedo = Color(1.0, 0.38, 0.0)
			emission = Color(1.0, 0.28, 0.0)
			energy = 3.4
		Type.FULL:
			albedo = Color(0.28, 0.04, 0.48)
			emission = Color(0.45, 0.08, 0.72)
			energy = 1.8
	return _cached_std(albedo, emission, energy, 0.55, 0.22)


func _apply_premium_look() -> void:
	if _accent_done:
		return
	_accent_done = true
	# Strong cyberpunk silhouettes — never blend into environment
	if _mesh:
		_mesh.material_override = _make_type_mat(obstacle_type)
	_add_type_accents()


## Underground: paint every body mesh with type colors. Accents (X / beacon) stay.
## Does not restyle HyperloopVisual (street tube look is owned elsewhere).
func _apply_ug_type_look() -> void:
	var mat := _make_type_mat(obstacle_type)
	var body_names: PackedStringArray = PackedStringArray([
		"MeshInstance3D", "PostL", "PostR", "TopBeam", "HangingBar",
		"RingL", "RingR", "Base", "Cab", "Stripe", "NeonL", "NeonR",
	])
	for child in get_children():
		if not (child is MeshInstance3D):
			continue
		var nm: String = String(child.name)
		if nm.begins_with("FrontX") or nm == "WarnBeacon" or nm == "HyperloopVisual":
			continue
		if nm in body_names or child == _mesh:
			(child as MeshInstance3D).material_override = mat
	# Climb deck on UG FULL would read as an untyped cyan slab — paint it too
	if _platform != null and is_instance_valid(_platform) and floor_level == -1:
		for pchild in _platform.get_children():
			if pchild is MeshInstance3D:
				(pchild as MeshInstance3D).material_override = mat


func _add_type_accents() -> void:
	match obstacle_type:
		Type.LOW:
			_add_neon_stripe(Vector3(0.0, 0.55, 0.42), Vector3(1.7, 0.1, 0.08), Color(1.0, 0.95, 0.2), 3.5)
			_add_neon_stripe(Vector3(0.0, 0.35, 0.42), Vector3(1.7, 0.08, 0.06), Color(1.0, 0.15, 0.35), 2.8)
			# Yellow X on front face (toward player / +Z)
			_add_front_x_mark(Vector3(0.0, 0.48, 0.48), 0.55, 0.14, Color(1.0, 0.95, 0.15))
		Type.HIGH:
			_add_neon_stripe(Vector3(0.0, 1.95, 0.0), Vector3(1.9, 0.1, 0.12), Color(1.0, 0.85, 0.15), 3.2)
			_add_neon_stripe(Vector3(0.0, 1.15, 0.2), Vector3(1.4, 0.08, 0.08), Color(1.0, 0.4, 0.05), 2.6)
			# Hot X on hanging beam front
			_add_front_x_mark(Vector3(0.0, 1.55, 0.35), 0.7, 0.16, Color(1.0, 0.92, 0.1))
		Type.FULL:
			# Hyperloop builds its own front X; keep accent X if simple box fallback
			if not hyperloop_style:
				_add_front_x_mark(Vector3(0.0, 0.9, 1.72), 1.2, 0.18, Color(1.0, 0.95, 0.2))
				_add_neon_stripe(Vector3(0.0, 1.35, 1.65), Vector3(1.5, 0.12, 0.1), Color(1.0, 0.2, 0.95), 3.0)
		_:
			pass
	# Hyperloop owns its silhouette — no extra crate beacon
	if obstacle_type == Type.FULL and hyperloop_style:
		return
	# Bright beacon on top of all types
	var beacon := MeshInstance3D.new()
	beacon.name = "WarnBeacon"
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.32
	sph.radial_segments = 16
	sph.rings = 8
	beacon.mesh = sph
	match obstacle_type:
		Type.LOW:
			beacon.position = Vector3(0.0, 0.95, 0.0)
		Type.HIGH:
			beacon.position = Vector3(0.0, 2.15, 0.0)
		_:
			beacon.position = Vector3(0.0, 1.85, 0.0)
	beacon.material_override = _cached_std(Color(1, 1, 0.4), Color(1.0, 0.95, 0.25), 3.8, 0.0, 1.0)
	add_child(beacon)


func _add_neon_stripe(pos: Vector3, size: Vector3, col: Color, emission: float) -> void:
	var stripe := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	stripe.mesh = box
	stripe.position = pos
	stripe.material_override = _cached_std(col, col, emission, 0.3, 0.2)
	add_child(stripe)


## Two diagonal bars = clear X on the face toward the player (+Z).
func _add_front_x_mark(center: Vector3, bar_height: float, bar_thick: float, col: Color) -> void:
	for sign_x in [-1.0, 1.0]:
		var bar := MeshInstance3D.new()
		bar.name = "FrontX"
		var box := BoxMesh.new()
		box.size = Vector3(bar_thick, bar_height, 0.12)
		bar.mesh = box
		bar.position = center
		bar.rotation_degrees = Vector3(0.0, 0.0, 38.0 * sign_x)
		bar.material_override = _cached_std(col, col, 4.2, 0.25, 0.15)
		add_child(bar)


func _has_front_x() -> bool:
	for c in get_children():
		if String(c.name).begins_with("FrontX"):
			return true
	return false


func _ensure_front_x_for_type() -> void:
	if _has_front_x():
		return
	match obstacle_type:
		Type.LOW:
			_add_front_x_mark(Vector3(0.0, 0.48, 0.48), 0.55, 0.14, Color(1.0, 0.95, 0.15))
		Type.HIGH:
			_add_front_x_mark(Vector3(0.0, 1.55, 0.35), 0.7, 0.16, Color(1.0, 0.92, 0.1))
		_:
			pass


func _add_x_mark() -> void:
	_add_front_x_mark(Vector3(0.0, 0.85, 1.72), 1.35, 0.18, Color(1.0, 0.15, 0.95))
