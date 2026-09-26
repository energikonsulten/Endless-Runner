extends StaticBody3D
class_name SkyPlatform3D
## Lane-scoped glass sky platform. Scrolls +Z with world_speed.
## Collision on layer 5 so player can one-way pass through while rising.

signal despawned

const LAYER_SKY := 16 # physics layer 5 (bit 4 → value 16)

## Lime slabs only. Fragments at the chase lens go clear so a side-lane step
## cannot fill the portrait frame. A pad the runner is standing on sits ~3.4 m
## under the lens and stays opaque. 1.5 m was not enough: the low step is ~2.2 m
## from that lens, and those fragments were the green wash.
const LIME_NEAR_FADE := """shader_type spatial;
render_mode blend_mix, cull_back, depth_prepass_alpha;

uniform vec4 albedo_color : source_color = vec4(0.42, 1.0, 0.12, 0.55);
uniform vec4 emission_color : source_color = vec4(0.5, 1.0, 0.14, 1.0);
uniform float emission_energy = 2.2;
uniform float metallic : hint_range(0.0, 1.0) = 0.55;
uniform float roughness : hint_range(0.0, 1.0) = 0.28;
uniform float fade_near = 3.05;
uniform float fade_far = 3.55;

void fragment() {
	float dist = length(VERTEX);
	float fade = smoothstep(fade_near, fade_far, dist);
	if (fade < 0.02) {
		discard;
	}
	ALBEDO = albedo_color.rgb;
	ALPHA = albedo_color.a * fade;
	EMISSION = emission_color.rgb * emission_energy * fade;
	METALLIC = metallic;
	ROUGHNESS = roughness;
}
"""

static var _lime_fade_shader: Shader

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
	var lime: bool = chain_step > 0
	if lime:
		mesh.material_override = _lime_fade_material(Color(0.42, 1.0, 0.12, 0.55), Color(0.5, 1.0, 0.14), 2.2)
	else:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.32, 0.38, 0.46, 0.42)
		mat.emission_enabled = true
		mat.emission = Color(0.28, 0.34, 0.42)
		mat.emission_energy_multiplier = 0.35
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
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
		if lime:
			edge.material_override = _lime_fade_material(Color(0.7, 1.0, 0.2, 1.0), Color(0.55, 1.0, 0.12), 2.8)
		else:
			var em := StandardMaterial3D.new()
			em.emission_enabled = true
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
			ch.material_override = _lime_fade_material(Color(0.75, 1.0, 0.2, 1.0), Color(0.6, 1.0, 0.15), 3.2)
			add_child(ch)


func _lime_fade_material(albedo: Color, emission: Color, energy: float) -> ShaderMaterial:
	if _lime_fade_shader == null:
		_lime_fade_shader = Shader.new()
		_lime_fade_shader.code = LIME_NEAR_FADE
	var mat := ShaderMaterial.new()
	mat.shader = _lime_fade_shader
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("emission_color", emission)
	mat.set_shader_parameter("emission_energy", energy)
	return mat


func _try_despawn() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and global_position.z > player.global_position.z + despawn_z_past_player:
		_active = false
		despawned.emit()
		queue_free()
