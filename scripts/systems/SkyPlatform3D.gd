extends StaticBody3D
class_name SkyPlatform3D
## Lane-scoped glass sky platform. Scrolls +Z with world_speed.
## Collision on layer 5 so player can one-way pass through while rising.

signal despawned

const LAYER_SKY := 16 # physics layer 5 (bit 4 → value 16)

@export var lane: int = 1
@export var lane_positions: Array[float] = [-2.0, 0.0, 2.0]
@export var floor_y: float = 4.2
@export var platform_length: float = 5.0
@export var platform_width: float = 2.1
@export var base_speed: float = 12.0
@export var despawn_z_past_player: float = 14.0
## 0 = sky glass. 1–4 = jump-chain step (lime pad).
@export var chain_step: int = 0

var _scroll_speed: float = -1.0
var _active: bool = true
var paused: bool = false
var _visual_hidden: bool = false


func _ready() -> void:
	add_to_group("sky_platforms")
	collision_layer = LAYER_SKY
	collision_mask = 0
	_build_visual()


func _physics_process(delta: float) -> void:
	if not _active or paused:
		return
	var speed: float = get_scroll_speed()
	if speed > 0.0:
		global_position.z += speed * delta
	_hide_mesh_if_camera_inside()
	_try_despawn()


func setup(p_lane: int, spawn_z: float, speed: float, length: float = 5.0, p_floor_y: float = -999.0, p_chain_step: int = 0) -> void:
	lane = clampi(p_lane, 0, 2)
	platform_length = length
	chain_step = p_chain_step
	if p_floor_y > -900.0:
		floor_y = p_floor_y
	if not lane_positions.is_empty():
		global_position.x = lane_positions[clampi(lane, 0, lane_positions.size() - 1)]
	global_position.y = floor_y
	global_position.z = spawn_z
	if speed >= 0.0:
		_scroll_speed = speed
	_active = true
	paused = false
	visible = true
	# Rebuild collision to match length
	_clear_shapes()
	_build_visual()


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


func _clear_shapes() -> void:
	for c in get_children():
		c.queue_free()


func _build_visual() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# Thin slab — top surface at floor_y (body origin)
	box.size = Vector3(platform_width, 0.12, platform_length)
	col.shape = box
	col.position = Vector3(0.0, -0.06, 0.0)
	add_child(col)

	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(platform_width * 0.98, 0.08, platform_length * 0.98)
	mesh.mesh = bm
	mesh.position = Vector3(0.0, -0.04, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var lime: bool = chain_step > 0
	if lime:
		mat.albedo_color = Color(0.42, 1.0, 0.12, 0.55)
		mat.emission = Color(0.5, 1.0, 0.14)
		mat.emission_energy_multiplier = 2.2
		# Back faces only. Inside the slab the chase cam must not see a green room.
		mat.cull_mode = BaseMaterial3D.CULL_BACK
	else:
		mat.albedo_color = Color(0.32, 0.38, 0.46, 0.42)
		mat.emission = Color(0.28, 0.34, 0.42)
		mat.emission_energy_multiplier = 0.35
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.roughness = 0.28
	mat.metallic = 0.55
	mesh.material_override = mat
	add_child(mesh)

	# Thin edge — lime on jump-chain, cyan on sky glass
	for side in [-1.0, 1.0]:
		var edge := MeshInstance3D.new()
		var eb := BoxMesh.new()
		eb.size = Vector3(0.05, 0.04, platform_length * 0.95)
		edge.mesh = eb
		edge.position = Vector3(side * platform_width * 0.45, 0.01, 0.0)
		var em := StandardMaterial3D.new()
		em.emission_enabled = true
		if lime:
			em.albedo_color = Color(0.7, 1.0, 0.2)
			em.emission = Color(0.55, 1.0, 0.12)
			em.emission_energy_multiplier = 2.8
			em.cull_mode = BaseMaterial3D.CULL_BACK
		else:
			em.albedo_color = Color(0.35, 0.9, 1.0)
			em.emission = Color(0.25, 0.85, 1.0)
			em.emission_energy_multiplier = 1.35
		edge.material_override = em
		add_child(edge)
	if lime:
		for i in 2:
			var ch := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(0.55 - float(i) * 0.12, 0.07, 0.16)
			ch.mesh = cb
			ch.position = Vector3(0.0, 0.12, 0.35 - float(i) * 0.4)
			ch.rotation_degrees = Vector3(-30.0, 0.0, 0.0)
			var cm := StandardMaterial3D.new()
			cm.emission_enabled = true
			cm.albedo_color = Color(0.75, 1.0, 0.2)
			cm.emission = Color(0.6, 1.0, 0.15)
			cm.emission_energy_multiplier = 3.2
			cm.cull_mode = BaseMaterial3D.CULL_BACK
			ch.material_override = cm
			add_child(ch)
	_visual_hidden = false
	_hide_mesh_if_camera_inside()


## Chase cam sits ~7 m behind the runner. A long lime step can contain that point.
## Hide the mesh (collision stays) so the frame is not a solid green slab.
func _hide_mesh_if_camera_inside() -> void:
	if chain_step <= 0:
		return
	var cam := get_viewport().get_camera_3d()
	var hide := false
	if cam != null:
		var p := cam.global_position
		var half_x := platform_width * 0.5 + 0.25
		var half_z := platform_length * 0.5 + 0.35
		if absf(p.x - global_position.x) <= half_x and absf(p.z - global_position.z) <= half_z:
			var top := global_position.y + 0.06
			var bot := global_position.y - 0.14
			var band := maxf(cam.near, 0.05) + 0.9
			if p.y <= top + band and p.y >= bot - 0.25:
				hide = true
	if hide == _visual_hidden:
		return
	_visual_hidden = hide
	for c in get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = not hide


func _try_despawn() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and global_position.z > player.global_position.z + despawn_z_past_player:
		_active = false
		despawned.emit()
		queue_free()
