extends Area3D
class_name PowerUp3D
## 3D power-up pickup. Uses PowerUp.Type for compatibility with 2D controller logic.

signal collected(type: int, duration: float, body: Node3D)
signal despawned

## Mirror PowerUp.Type: 0 MAGNET, 1 SHIELD, 2 DOUBLE, 3 EXTRA_LIFE, 4 TIMESTOP, 5 SPEEDBOOST
@export_enum("Magnet", "Shield", "DoubleCoins", "ExtraLife", "TimeStop", "SpeedBoost") var powerup_type: int = 0
@export var duration: float = 8.0
@export var lane: int = 1
@export var lane_positions: Array[float] = [-2.0, 0.0, 2.0]
@export var floor_level: int = 0
@export var floor_y_lower: float = 0.0
@export var floor_y_upper: float = 2.45
@export var floor_y_underground: float = -8.5
@export var floor_y_sky: float = 4.2

var _scroll_speed: float = -1.0
@export var base_speed: float = 12.0
@export var paused: bool = false
@export var despawn_z_past_player: float = 12.0
@export var despawn_z_absolute: float = 40.0

var _pooled: bool = false
var _active: bool = true
var _collected: bool = false
var _bob_t: float = 0.0
var _glow_mat: StandardMaterial3D = null
var _glow_base_color: Color = Color(1, 1, 1, 0.5)

@onready var _mesh: MeshInstance3D = get_node_or_null("MeshInstance3D") as MeshInstance3D
@onready var _glow: MeshInstance3D = get_node_or_null("Glow") as MeshInstance3D
@onready var _collision: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D

var _icon_root: Node3D = null
var _icon_built: bool = false
## Drop-in Meshy mesh. First existing path wins. Prefer remesh — never `*_hi.glb`.
const SPEEDBOOST_MESH: PackedScene = preload("res://assets/models/speedboost_pickup.glb")
const SPEEDBOOST_MESH_PATHS: PackedStringArray = [
	"res://assets/models/speedboost_pickup.glb",
	"res://assets/powerups/speedboost.glb",
	"res://assets/models/speedboost.glb",
	"res://assets/powerups/SpeedBoost.glb",
]
static var _boost_fallback: Resource = null
static var _boost_fallback_checked: bool = false
## Cached once. Instantiate per pickup — never load() on spawn.
const DOUBLE_MESH: PackedScene = preload("res://assets/models/double_pickup.glb")
## Glb longest side is 0.35 m (flat, normal +Y). 1.85 reads ~0.65 m, like the shield/cube.
const DOUBLE_MESH_SCALE := 1.85
const DOUBLE_EMISSION_ENERGY := 3.5
static var _double_mat: StandardMaterial3D = null
static var _double_mesh_logged: bool = false
var _double_shot_sent: bool = false


func _ready() -> void:
	add_to_group("powerups")
	collision_layer = 8
	collision_mask = 1
	monitoring = true
	monitorable = true
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_apply_lane()
	_apply_type_colors()


func _physics_process(delta: float) -> void:
	if not _active or paused or _collected:
		return
	var speed: float = get_scroll_speed()
	if speed > 0.0:
		global_position.z += speed * delta

	_bob_t += delta
	var bob_y: float = 0.7 + sin(_bob_t * 4.0) * 0.12
	var spin: float = _bob_t * 2.0
	if _icon_root:
		_icon_root.position.y = bob_y
		_icon_root.rotation.y = spin
	elif _mesh:
		_mesh.position.y = bob_y
		_mesh.rotation.y = spin
	if powerup_type == 2 and not _double_shot_sent and global_position.z > -7.5 and global_position.z < -3.5:
		_double_shot_sent = true
		_notify_double_shot("double_pickup")
	# Same overlap as coins — Area body_entered can miss while the runner rolls.
	if powerup_type == 2:
		_poll_double_collect()
	# MeshInstance3D has no CanvasItem.modulate — pulse material alpha instead
	if _glow_mat:
		var a: float = 0.25 + 0.35 * (0.5 + 0.5 * sin(_bob_t * 5.0))
		_glow_mat.albedo_color = Color(_glow_base_color.r, _glow_base_color.g, _glow_base_color.b, a)

	_try_despawn()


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


func setup(p_lane: int, spawn_z: float, speed: float = -1.0, p_floor: int = 0) -> void:
	lane = clampi(p_lane, 0, maxi(lane_positions.size() - 1, 0))
	floor_level = p_floor
	_apply_lane()
	global_position.z = spawn_z
	match floor_level:
		2:
			global_position.y = floor_y_sky
		1:
			global_position.y = floor_y_upper
		-1:
			# Same floor as the player — street Y while underground is unreachable
			global_position.y = floor_y_underground
		_:
			global_position.y = floor_y_lower
	if speed >= 0.0:
		_scroll_speed = speed
	_collected = false
	_active = true
	paused = false
	visible = true
	monitoring = true
	scale = Vector3.ONE
	set_physics_process(true)
	if _collision:
		_collision.set_deferred("disabled", false)
	_apply_type_colors()


func get_powerup_type() -> int:
	return powerup_type


func deactivate() -> void:
	_active = false
	monitoring = false
	visible = false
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


func _apply_type_colors() -> void:
	var col := Color(0.3, 0.8, 1.0)
	match powerup_type:
		0: # MAGNET — cobalt, not path-cyan
			col = Color(0.28, 0.32, 1.0)
		1: # SHIELD — ice rim, not lime (boosts own lime)
			col = Color(0.55, 0.92, 1.0)
		2: # DOUBLE
			col = Color(1.0, 0.85, 0.2)
		3: # EXTRA LIFE
			col = Color(1.0, 0.25, 0.4)
		4: # TIMESTOP
			col = Color(0.85, 0.55, 1.0)
		5: # SPEEDBOOST — amber, not magnet-cobalt / battery-cyan
			col = Color(1.0, 0.52, 0.1)
	# Build readable icons for magnet / shield / double / heart / boost
	match powerup_type:
		0, 1, 2, 3, 5:
			if _mesh:
				_mesh.visible = false
			_build_type_icon(col)
		_:
			if _mesh:
				_mesh.visible = true
				var mat := StandardMaterial3D.new()
				mat.albedo_color = col
				mat.emission_enabled = true
				mat.emission = col
				mat.emission_energy_multiplier = 1.4
				mat.roughness = 0.3
				_mesh.material_override = mat
	if _glow:
		var gm := StandardMaterial3D.new()
		_glow_base_color = Color(col.r, col.g, col.b, 0.35)
		gm.albedo_color = _glow_base_color
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.emission_enabled = true
		gm.emission = col
		gm.emission_energy_multiplier = 0.55
		_glow.material_override = gm
		_glow_mat = gm


func _pu_mat(col: Color, emission: float = 2.2) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = 0.45
	mat.roughness = 0.28
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = emission
	return mat


func _clear_icon() -> void:
	if _icon_root != null and is_instance_valid(_icon_root):
		_icon_root.queue_free()
	_icon_root = null
	_icon_built = false


func _build_type_icon(col: Color) -> void:
	if powerup_type == 2 and _icon_root != null and is_instance_valid(_icon_root) and _icon_root.get_node_or_null("DoubleMesh") != null:
		_icon_built = true
		return
	_clear_icon()
	_icon_root = Node3D.new()
	_icon_root.name = "IconRoot"
	_icon_root.position = Vector3(0.0, 0.7, 0.0)
	add_child(_icon_root)
	match powerup_type:
		0:
			_build_magnet_icon(col)
		1:
			_build_shield_icon(col)
		2:
			_try_attach_double_mesh()
		3:
			_build_heart_icon(col)
		5:
			if not _try_attach_speedboost_mesh():
				_build_boost_icon(col)
	_icon_built = true


## Hex plate lies on XZ (normal +Y). +90° X turns the face toward the camera (+Z).
func _try_attach_double_mesh() -> void:
	if _icon_root == null:
		return
	var inst := DOUBLE_MESH.instantiate() as Node3D
	if inst == null:
		return
	inst.name = "DoubleMesh"
	inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	inst.scale = Vector3(DOUBLE_MESH_SCALE, DOUBLE_MESH_SCALE, DOUBLE_MESH_SCALE)
	# Sit the plate just in front of the gold glow so the emblem stays readable.
	inst.position = Vector3(0.0, 0.0, 0.12)
	_apply_double_emission(inst)
	_icon_root.add_child(inst)
	if _mesh:
		_mesh.visible = false
	if not _double_mesh_logged:
		_double_mesh_logged = true
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			print("[PowerUp3D] double mesh res://assets/models/double_pickup.glb")


func _apply_double_emission(root: Node) -> void:
	if root is MeshInstance3D:
		(root as MeshInstance3D).material_override = _double_emission_material(root as MeshInstance3D)
	for c in root.get_children():
		_apply_double_emission(c)


func _double_emission_material(mi: MeshInstance3D) -> StandardMaterial3D:
	if _double_mat != null:
		return _double_mat
	var src: Material = null
	if mi.mesh != null and mi.mesh.get_surface_count() > 0:
		src = mi.mesh.surface_get_material(0)
	if src == null:
		src = mi.get_active_material(0)
	var mat: StandardMaterial3D
	if src is StandardMaterial3D:
		mat = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		mat = StandardMaterial3D.new()
	# Albedo is the emission map: black plate stays dark, gold and green pop.
	mat.emission_enabled = true
	if mat.albedo_texture != null:
		mat.emission_texture = mat.albedo_texture
	mat.emission = Color(1.0, 1.0, 1.0)
	mat.emission_energy_multiplier = DOUBLE_EMISSION_ENERGY
	_double_mat = mat
	return mat


func _notify_double_shot(tag: String) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var sc := tree.root.get_node_or_null("ScreenshotCapture")
	if sc and sc.has_method("is_enabled") and bool(sc.is_enabled()) and sc.has_method("notify_event"):
		sc.notify_event(tag)


## Horseshoe magnet — red U + silver pole tips (readable silhouette).
func _build_magnet_icon(col: Color) -> void:
	var body_col := Color(0.95, 0.12, 0.18)
	var pole_col := Color(0.88, 0.92, 0.98)
	for side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var ab := BoxMesh.new()
		ab.size = Vector3(0.18, 0.58, 0.24)
		arm.mesh = ab
		arm.position = Vector3(side * 0.24, 0.06, 0.0)
		arm.material_override = _pu_mat(body_col, 2.2)
		_icon_root.add_child(arm)
		var tip := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.2, 0.15, 0.26)
		tip.mesh = tb
		tip.position = Vector3(side * 0.24, 0.4, 0.0)
		tip.material_override = _pu_mat(pole_col, 1.8)
		_icon_root.add_child(tip)
	var bridge := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.66, 0.18, 0.24)
	bridge.mesh = bb
	bridge.position = Vector3(0.0, -0.24, 0.0)
	bridge.material_override = _pu_mat(body_col, 2.2)
	_icon_root.add_child(bridge)
	# Field arc (simple boxes as magnetic lines)
	for i in range(3):
		var arc := MeshInstance3D.new()
		var arc_b := BoxMesh.new()
		var w: float = 0.35 + float(i) * 0.12
		arc_b.size = Vector3(w, 0.05, 0.08)
		arc.mesh = arc_b
		arc.position = Vector3(0.0, 0.22 + float(i) * 0.1, 0.12)
		arc.material_override = _pu_mat(col, 1.6)
		_icon_root.add_child(arc)


## Shield: kite/heater plate (wide top, point bottom) + boss gem.
func _build_shield_icon(col: Color) -> void:
	# Main face (tapered look via stacked boxes)
	var top := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(0.7, 0.28, 0.12)
	top.mesh = tb
	top.position = Vector3(0.0, 0.28, 0.0)
	top.material_override = _pu_mat(col, 2.5)
	_icon_root.add_child(top)
	var mid := MeshInstance3D.new()
	var mb := BoxMesh.new()
	mb.size = Vector3(0.58, 0.28, 0.12)
	mid.mesh = mb
	mid.position = Vector3(0.0, 0.02, 0.0)
	mid.material_override = _pu_mat(col, 2.4)
	_icon_root.add_child(mid)
	var bot := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.36, 0.28, 0.12)
	bot.mesh = bb
	bot.position = Vector3(0.0, -0.24, 0.0)
	bot.material_override = _pu_mat(col, 2.3)
	_icon_root.add_child(bot)
	var tip := MeshInstance3D.new()
	var tip_b := BoxMesh.new()
	tip_b.size = Vector3(0.18, 0.16, 0.12)
	tip.mesh = tip_b
	tip.position = Vector3(0.0, -0.42, 0.0)
	tip.material_override = _pu_mat(col, 2.2)
	_icon_root.add_child(tip)
	# Boss
	var gem := MeshInstance3D.new()
	var gs := SphereMesh.new()
	gs.radius = 0.1
	gs.height = 0.2
	gem.mesh = gs
	gem.position = Vector3(0.0, 0.08, 0.1)
	gem.material_override = _pu_mat(Color(0.95, 1.0, 0.9), 3.0)
	_icon_root.add_child(gem)
	# Gold rim
	var rim := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(0.62, 0.06, 0.08)
	rim.mesh = rb
	rim.position = Vector3(0.0, 0.38, 0.08)
	rim.material_override = _pu_mat(Color(1.0, 0.9, 0.35), 2.8)
	_icon_root.add_child(rim)


func _try_attach_speedboost_mesh() -> bool:
	if _icon_root == null:
		return false
	if _attach_speedboost_resource(SPEEDBOOST_MESH):
		return true
	if not _boost_fallback_checked:
		_boost_fallback_checked = true
		for p in SPEEDBOOST_MESH_PATHS:
			if p.contains("_hi") or p.ends_with("speedboost_pickup.glb"):
				continue
			if not ResourceLoader.exists(p):
				continue
			_boost_fallback = load(p)
			break
	return _boost_fallback != null and _attach_speedboost_resource(_boost_fallback)


func _attach_speedboost_resource(res: Resource) -> bool:
	if res is PackedScene:
		var inst := (res as PackedScene).instantiate() as Node3D
		if inst == null:
			return false
		_hide_speedboost_placeholder()
		inst.name = "SpeedBoostMesh"
		inst.scale = Vector3(0.85, 0.85, 0.85)
		_icon_root.add_child(inst)
		return true
	if res is Mesh:
		var mi := MeshInstance3D.new()
		mi.name = "SpeedBoostMesh"
		mi.mesh = res as Mesh
		mi.scale = Vector3(0.85, 0.85, 0.85)
		_hide_speedboost_placeholder()
		_icon_root.add_child(mi)
		return true
	return false


func _hide_speedboost_placeholder() -> void:
	if _mesh:
		_mesh.visible = false
	if _glow:
		_glow.visible = false


## Lightning bolt — amber chevron, readable from chase-cam.
func _build_boost_icon(col: Color) -> void:
	var bolt := Color(1.0, 0.55, 0.1)
	var core := Color(1.0, 0.92, 0.45)
	var upper := MeshInstance3D.new()
	var um := BoxMesh.new()
	um.size = Vector3(0.22, 0.46, 0.14)
	upper.mesh = um
	upper.position = Vector3(0.1, 0.2, 0.0)
	upper.rotation_degrees = Vector3(0.0, 0.0, -28.0)
	upper.material_override = _pu_mat(bolt, 2.8)
	_icon_root.add_child(upper)
	var zig := MeshInstance3D.new()
	var zm := BoxMesh.new()
	zm.size = Vector3(0.42, 0.12, 0.14)
	zig.mesh = zm
	zig.position = Vector3(0.0, 0.02, 0.0)
	zig.material_override = _pu_mat(core, 3.2)
	_icon_root.add_child(zig)
	var lower := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.2, 0.46, 0.14)
	lower.mesh = lm
	lower.position = Vector3(-0.1, -0.22, 0.0)
	lower.rotation_degrees = Vector3(0.0, 0.0, -28.0)
	lower.material_override = _pu_mat(bolt, 2.8)
	_icon_root.add_child(lower)
	var tip := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.12, 0.18, 0.12)
	tip.mesh = tm
	tip.position = Vector3(-0.2, -0.46, 0.0)
	tip.rotation_degrees = Vector3(0.0, 0.0, -28.0)
	tip.material_override = _pu_mat(core, 3.0)
	_icon_root.add_child(tip)
	var spark := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	spark.mesh = sm
	spark.position = Vector3(0.0, 0.04, 0.12)
	spark.material_override = _pu_mat(col, 3.4)
	_icon_root.add_child(spark)


## Heart: two lobes + pointed base.
func _build_heart_icon(_col: Color) -> void:
	var pink := Color(1.0, 0.22, 0.42)
	var deep := Color(0.85, 0.08, 0.28)
	for side in [-1.0, 1.0]:
		var lobe := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.2
		sm.height = 0.4
		sm.radial_segments = 14
		sm.rings = 8
		lobe.mesh = sm
		lobe.position = Vector3(side * 0.15, 0.2, 0.0)
		lobe.material_override = _pu_mat(pink, 2.8)
		_icon_root.add_child(lobe)
	# Pointed bottom (stacked boxes taper)
	var b1 := MeshInstance3D.new()
	var b1m := BoxMesh.new()
	b1m.size = Vector3(0.42, 0.18, 0.28)
	b1.mesh = b1m
	b1.position = Vector3(0.0, -0.02, 0.0)
	b1.material_override = _pu_mat(deep, 2.5)
	_icon_root.add_child(b1)
	var b2 := MeshInstance3D.new()
	var b2m := BoxMesh.new()
	b2m.size = Vector3(0.28, 0.16, 0.24)
	b2.mesh = b2m
	b2.position = Vector3(0.0, -0.18, 0.0)
	b2.material_override = _pu_mat(deep, 2.4)
	_icon_root.add_child(b2)
	var b3 := MeshInstance3D.new()
	var b3m := BoxMesh.new()
	b3m.size = Vector3(0.14, 0.14, 0.18)
	b3.mesh = b3m
	b3.position = Vector3(0.0, -0.32, 0.0)
	b3.material_override = _pu_mat(deep, 2.3)
	_icon_root.add_child(b3)
	var hl := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.07
	hs.height = 0.14
	hl.mesh = hs
	hl.position = Vector3(-0.1, 0.3, 0.14)
	hl.material_override = _pu_mat(Color(1.0, 0.75, 0.85), 3.2)
	_icon_root.add_child(hl)


func _poll_double_collect() -> void:
	var player := _find_player()
	if player == null:
		return
	var dz: float = absf(global_position.z - player.global_position.z)
	var dx: float = absf(global_position.x - player.global_position.x)
	var dy: float = absf(global_position.y - player.global_position.y)
	if dz < 0.85 and dx < 0.75 and dy < 1.35:
		_try_collect(player)


func _on_body_entered(body: Node3D) -> void:
	_try_collect(body)


func _try_collect(body: Node) -> void:
	if not _active or _collected or paused:
		return
	if body == null:
		return
	if not (body.is_in_group("player") or body.has_method("kill")):
		return

	_collected = true
	set_deferred("monitoring", false)
	if _collision:
		_collision.set_deferred("disabled", true)

	collected.emit(powerup_type, duration, body as Node3D)
	_play_collect_fx()


func _play_collect_fx() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector3(1.5, 1.5, 1.5), 0.1)
	if _icon_root:
		tw.tween_property(_icon_root, "scale", Vector3(0.1, 0.1, 0.1), 0.15)
	elif _mesh:
		tw.tween_property(_mesh, "scale", Vector3(0.1, 0.1, 0.1), 0.15)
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
