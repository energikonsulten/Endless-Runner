extends StaticBody3D
class_name SkyPlatform3D
## Lane-scoped glass sky platform. Scrolls +Z with world_speed.
## Collision on layer 5 so player can one-way pass through while rising.

signal despawned

const LAYER_SKY := 16 # physics layer 5 (bit 4 → value 16)

## Neon bridge parts (lime pads here, ramp pads in FloorPortal3D) fade as they come
## close to the lens: alpha 1.0 at 4 m and beyond, down to 0.15 at 1 m and closer. Visual
## only, never a camera move. One shader and one cached material per colour (see
## neon_fade_material), so nothing is created per frame or per pad. The pad the runner
## stands on is ~3.4 m under the lens and stays almost fully visible.
const NEON_NEAR_FADE := """shader_type spatial;
render_mode blend_mix, cull_back, depth_prepass_alpha;

uniform vec4 albedo_color : source_color = vec4(0.42, 1.0, 0.12, 0.55);
uniform vec4 emission_color : source_color = vec4(0.5, 1.0, 0.14, 1.0);
uniform float emission_energy = 2.2;
uniform float metallic : hint_range(0.0, 1.0) = 0.55;
uniform float roughness : hint_range(0.0, 1.0) = 0.28;
uniform float fade_near = 1.0;
uniform float fade_far = 4.0;
uniform float min_fade = 0.15;

void fragment() {
	float dist = length(VERTEX);
	float fade = mix(min_fade, 1.0, smoothstep(fade_near, fade_far, dist));
	ALBEDO = albedo_color.rgb;
	ALPHA = albedo_color.a * fade;
	// Glow dims faster than alpha so a close pad cannot read as a green wash.
	EMISSION = emission_color.rgb * emission_energy * fade * fade;
	METALLIC = metallic;
	ROUGHNESS = roughness;
}
"""
static var _neon_fade_shader: Shader
static var _unit_box: BoxMesh
static var _mat_cache: Dictionary = {}
static var _glass_mat: StandardMaterial3D
static var _glass_edge_mat: StandardMaterial3D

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
var _visual_built: bool = false
var _col: CollisionShape3D
var _body_mesh: MeshInstance3D
var _edge_l: MeshInstance3D
var _edge_r: MeshInstance3D


func _ready() -> void:
	add_to_group("sky_platforms")
	collision_layer = LAYER_SKY
	collision_mask = 0
	# Visual is built in setup() so add_child + setup is one build, not two.


func _physics_process(delta: float) -> void:
	if not _active or paused:
		return
	var speed: float = get_scroll_speed()
	if speed > 0.0:
		global_position.z += speed * delta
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
	if _visual_built:
		_apply_sizes()
	else:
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


func _shared_unit_box() -> BoxMesh:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	return _unit_box


func _shared_glass() -> StandardMaterial3D:
	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
		_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_mat.albedo_color = Color(0.32, 0.38, 0.46, 0.42)
		_glass_mat.emission_enabled = true
		_glass_mat.emission = Color(0.28, 0.34, 0.42)
		_glass_mat.emission_energy_multiplier = 0.35
		_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glass_mat.roughness = 0.28
		_glass_mat.metallic = 0.55
	return _glass_mat


func _shared_glass_edge() -> StandardMaterial3D:
	if _glass_edge_mat == null:
		_glass_edge_mat = StandardMaterial3D.new()
		_glass_edge_mat.emission_enabled = true
		_glass_edge_mat.albedo_color = Color(0.35, 0.9, 1.0)
		_glass_edge_mat.emission = Color(0.25, 0.85, 1.0)
		_glass_edge_mat.emission_energy_multiplier = 1.35
	return _glass_edge_mat


func _apply_sizes() -> void:
	if _col != null and _col.shape is BoxShape3D:
		(_col.shape as BoxShape3D).size = Vector3(platform_width, 0.12, platform_length)
	if _body_mesh != null:
		_body_mesh.scale = Vector3(platform_width * 0.98, 0.08, platform_length * 0.98)
	if _edge_l != null:
		_edge_l.scale = Vector3(0.05, 0.04, platform_length * 0.95)
		_edge_l.position = Vector3(-platform_width * 0.45, 0.01, 0.0)
	if _edge_r != null:
		_edge_r.scale = Vector3(0.05, 0.04, platform_length * 0.95)
		_edge_r.position = Vector3(platform_width * 0.45, 0.01, 0.0)


func _build_visual() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# Thin slab — top surface at floor_y (body origin)
	box.size = Vector3(platform_width, 0.12, platform_length)
	col.shape = box
	col.position = Vector3(0.0, -0.06, 0.0)
	add_child(col)
	_col = col

	var mesh := MeshInstance3D.new()
	mesh.mesh = _shared_unit_box()
	mesh.scale = Vector3(platform_width * 0.98, 0.08, platform_length * 0.98)
	mesh.position = Vector3(0.0, -0.04, 0.0)
	var lime: bool = chain_step > 0
	if lime:
		mesh.material_override = neon_fade_material(Color(0.42, 1.0, 0.12, 0.55), Color(0.5, 1.0, 0.14), 2.2)
	else:
		mesh.material_override = _shared_glass()
	add_child(mesh)
	_body_mesh = mesh

	# Thin edge — lime on jump-chain, cyan on sky glass
	var edge_mat: Material = (
		neon_fade_material(Color(0.7, 1.0, 0.2, 1.0), Color(0.55, 1.0, 0.12), 2.8)
		if lime else _shared_glass_edge()
	)
	for side in [-1.0, 1.0]:
		var edge := MeshInstance3D.new()
		edge.mesh = _shared_unit_box()
		edge.scale = Vector3(0.05, 0.04, platform_length * 0.95)
		edge.position = Vector3(side * platform_width * 0.45, 0.01, 0.0)
		edge.material_override = edge_mat
		add_child(edge)
		if side < 0.0:
			_edge_l = edge
		else:
			_edge_r = edge
	if lime:
		var chev_mat: Material = neon_fade_material(Color(0.75, 1.0, 0.2, 1.0), Color(0.6, 1.0, 0.15), 3.2)
		for i in 2:
			var ch := MeshInstance3D.new()
			ch.mesh = _shared_unit_box()
			ch.scale = Vector3(0.55 - float(i) * 0.12, 0.07, 0.16)
			ch.position = Vector3(0.0, 0.12, 0.35 - float(i) * 0.4)
			ch.rotation_degrees = Vector3(-30.0, 0.0, 0.0)
			ch.material_override = chev_mat
			add_child(ch)
	_visual_built = true


## Shared fade material, cached by colour. Safe to call from other scripts.
static func neon_fade_material(albedo: Color, emission: Color, energy: float, metallic: float = 0.55, roughness: float = 0.28) -> ShaderMaterial:
	if _neon_fade_shader == null:
		_neon_fade_shader = Shader.new()
		_neon_fade_shader.code = NEON_NEAR_FADE
	var key := "%s|%s|%.2f|%.2f|%.2f" % [albedo, emission, energy, metallic, roughness]
	var existing: Variant = _mat_cache.get(key)
	if existing is ShaderMaterial:
		return existing as ShaderMaterial
	var mat := ShaderMaterial.new()
	mat.shader = _neon_fade_shader
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("emission_color", emission)
	mat.set_shader_parameter("emission_energy", energy)
	mat.set_shader_parameter("metallic", metallic)
	mat.set_shader_parameter("roughness", roughness)
	_mat_cache[key] = mat
	return mat

func _try_despawn() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and global_position.z > player.global_position.z + despawn_z_past_player:
		_active = false
		despawned.emit()
		queue_free()
