extends Area3D
class_name FloorPortal3D
## Subway Surfers-style floor transition pad.
## RAMP_UP: lower floor → upper. HOLE / RAMP_DOWN: upper → lower.
## Scrolls +Z with world_speed like obstacles.

signal used(kind: int)
signal approaching(kind: int)
signal despawned

enum Kind {
	RAMP_UP,
	HOLE,
	RAMP_DOWN,
	UNDERGROUND_DROP, ## Street → underground (optional risk/reward)
	UNDERGROUND_EXIT, ## Underground → street
	SKY_RAMP, ## Street/truck → glass sky road
}

@export var portal_kind: Kind = Kind.RAMP_UP
@export var lane: int = 1
@export var lane_positions: Array[float] = [-2.0, 0.0, 2.0]
@export var floor_y_lower: float = 0.0
@export var floor_y_upper: float = 2.45
@export var floor_y_underground: float = -8.5
@export var floor_y_sky: float = 4.2

var _scroll_speed: float = -1.0
@export var base_speed: float = 12.0
@export var paused: bool = false
@export var despawn_z_past_player: float = 14.0
@export var despawn_z_absolute: float = 42.0
@export var warn_distance: float = 18.0

var _active: bool = true
var _consumed: bool = false
var _pooled: bool = false
var _pulse_t: float = 0.0
var _base_scale: Vector3 = Vector3.ONE
var _approach_signaled: bool = false
var _shaft_mat: StandardMaterial3D
var _rim_mat: StandardMaterial3D
## Shared pad/rail mats. Pulse mutates shaft/rim copies, never the cache.
static var _mat_cache: Dictionary = {}
## Skip a second material walk when a pooled pad is reused as the same kind.
var _painted_kind: int = -1
## True while painting a lime boost pad (RAMP_UP / SKY_RAMP): its parts use the near-lens fade.
var _fade_near: bool = false

@onready var _mesh: MeshInstance3D = get_node_or_null("MeshInstance3D") as MeshInstance3D
@onready var _arrow: MeshInstance3D = get_node_or_null("Arrow") as MeshInstance3D
@onready var _glow: MeshInstance3D = get_node_or_null("Glow") as MeshInstance3D
@onready var _collision: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D


func _ready() -> void:
	add_to_group("floor_portals")
	collision_layer = 0
	collision_mask = 1 # player
	monitoring = true
	monitorable = false
	_base_scale = scale
	_apply_lane()
	_apply_visuals()
	_painted_kind = int(portal_kind)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if not _active or paused:
		return
	var speed: float = get_scroll_speed()
	if speed > 0.0:
		global_position.z += speed * delta
	_update_warn_pulse(delta)
	# Jump-boost: Area body_entered can miss while airborne/fast-falling above the pad
	_poll_jump_boost_overlap()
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


func setup(p_lane: int, spawn_z: float, scroll_speed: float, kind: int = Kind.RAMP_UP) -> void:
	lane = p_lane
	portal_kind = kind as Kind
	_apply_lane()
	global_position.z = spawn_z
	match portal_kind:
		Kind.RAMP_UP, Kind.UNDERGROUND_DROP, Kind.SKY_RAMP:
			global_position.y = floor_y_lower + 0.02
		Kind.UNDERGROUND_EXIT:
			global_position.y = floor_y_underground + 0.02
		_:
			global_position.y = floor_y_upper
	if scroll_speed >= 0.0:
		_scroll_speed = scroll_speed
	_active = true
	_consumed = false
	_approach_signaled = false
	_pulse_t = 0.0
	visible = true
	monitoring = true
	scale = Vector3.ONE
	_base_scale = Vector3.ONE
	if _collision:
		_collision.set_deferred("disabled", false)
	if _painted_kind != int(portal_kind):
		_apply_visuals()
		_painted_kind = int(portal_kind)


func set_pooled(value: bool) -> void:
	_pooled = value


func deactivate() -> void:
	_active = false
	monitoring = false
	visible = false
	if _collision:
		_collision.set_deferred("disabled", true)
	if is_in_group("qa_intro_portals"):
		remove_from_group("qa_intro_portals")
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


func _apply_visuals() -> void:
	var col_main := Color(0.42, 1.0, 0.1)
	var col_glow := Color(0.55, 1.0, 0.18)
	var is_boost_up := false
	match portal_kind:
		Kind.RAMP_UP:
			col_main = Color(0.42, 1.0, 0.1)
			col_glow = Color(0.6, 1.0, 0.18)
			is_boost_up = true
			if _arrow:
				_arrow.rotation_degrees = Vector3(0, 0, 0)
				_arrow.position = Vector3(0, 0.9, 0)
		Kind.HOLE:
			col_main = Color(1.0, 0.45, 0.12)
			col_glow = Color(1.0, 0.3, 0.1)
			if _arrow:
				_arrow.rotation_degrees = Vector3(180, 0, 0)
				_arrow.position = Vector3(0, 0.15, 0)
		Kind.RAMP_DOWN:
			col_main = Color(1.0, 0.75, 0.15)
			col_glow = Color(1.0, 0.6, 0.1)
			if _arrow:
				_arrow.rotation_degrees = Vector3(180, 0, 0)
				_arrow.position = Vector3(0, 0.35, 0)
		Kind.UNDERGROUND_DROP:
			# Dark well + magenta neon rim (cyber portal, not a flat magenta disc)
			col_main = Color(0.08, 0.01, 0.05)
			col_glow = Color(1.0, 0.12, 0.55)
			if _arrow:
				_arrow.rotation_degrees = Vector3(180, 0, 0)
				_arrow.position = Vector3(0, 0.22, 0)
		Kind.UNDERGROUND_EXIT:
			# Climb-out marker (white/amber — not lime, not cyan)
			col_main = Color(0.12, 0.08, 0.03)
			col_glow = Color(1.0, 0.88, 0.4)
			if _arrow:
				_arrow.rotation_degrees = Vector3(0, 0, 0)
				_arrow.position = Vector3(0, 0.85, 0)
		Kind.SKY_RAMP:
			# Sky ramp onto cyan glass sky road — electric cyan-teal, distinct from lime jump pad
			col_main = Color(0.10, 0.86, 1.0)
			col_glow = Color(0.45, 0.96, 1.0)
			is_boost_up = true
			if _arrow:
				_arrow.rotation_degrees = Vector3(0, 0, 0)
				_arrow.position = Vector3(0, 1.38, -0.35)
	_fade_near = is_boost_up
	var ug: bool = _is_ug_portal()
	# Paint pad + rails/slope so leftover cyan scene mats cannot leak
	for child in get_children():
		if not (child is MeshInstance3D):
			continue
		var mi := child as MeshInstance3D
		var nm: String = String(mi.name)
		if nm == "PortalShaft":
			continue
		if nm == "Arrow" or nm.begins_with("ChevronUp"):
			_set_mat(mi, col_glow, 3.2)
		elif nm == "Glow":
			_set_mat(mi, Color(col_glow.r, col_glow.g, col_glow.b, 0.4), 1.8 if ug else 1.4, true)
			mi.visible = ug
		elif nm == "Ring" and ug:
			_set_mat(mi, col_glow, 4.2)
			# Pulse mutates emission — keep a unique copy, not the shared cache.
			if mi.material_override is StandardMaterial3D:
				_rim_mat = (mi.material_override as StandardMaterial3D).duplicate()
				mi.material_override = _rim_mat
			else:
				_rim_mat = null
		elif ug and nm == "MeshInstance3D":
			_set_mat(mi, col_main, 0.45)
		else:
			_set_mat(mi, col_main, 2.6 if is_boost_up else 1.2)
	if is_boost_up:
		_ensure_up_chevrons(col_glow)
		_apply_boost_silhouette(col_main, col_glow)
	else:
		_clear_boost_silhouette()
		for c in get_children():
			if String(c.name).begins_with("ChevronUp"):
				c.queue_free()
	if ug:
		_ensure_cyber_portal_fx(col_glow, portal_kind == Kind.UNDERGROUND_DROP)
	else:
		_clear_cyber_portal_fx()


func _is_ug_portal() -> bool:
	return portal_kind == Kind.UNDERGROUND_DROP or portal_kind == Kind.UNDERGROUND_EXIT


func _set_mat(mi: MeshInstance3D, col: Color, emission: float, transparent: bool = false) -> void:
	if mi == null:
		return
	# Ramp / sky pads stay opaque. Alpha on a shared mat made the slab glassy
	# after the cache started reusing one StandardMaterial3D.
	var use_alpha := transparent or col.a < 0.99
	var paint := col
	if not use_alpha:
		paint.a = 1.0
	if _fade_near and not use_alpha:
		# Lime boost pad: shared near-lens fade material (visual only, alpha 1 when far).
		mi.material_override = SkyPlatform3D.neon_fade_material(paint, Color(paint.r, paint.g, paint.b), emission, 0.35, 0.25)
		return
	var key := "%s|%.3f|%d" % [paint, emission, 1 if use_alpha else 0]
	var existing: Variant = _mat_cache.get(key)
	var mat: StandardMaterial3D
	if existing is StandardMaterial3D:
		mat = existing as StandardMaterial3D
	else:
		mat = StandardMaterial3D.new()
		mat.albedo_color = paint
		mat.metallic = 0.35
		mat.roughness = 0.25
		mat.emission_enabled = true
		mat.emission = Color(paint.r, paint.g, paint.b)
		mat.emission_energy_multiplier = emission
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if use_alpha else BaseMaterial3D.TRANSPARENCY_DISABLED
		_mat_cache[key] = mat
	mi.material_override = mat


func _ensure_cyber_portal_fx(col: Color, going_down: bool) -> void:
	var shaft: MeshInstance3D = get_node_or_null("PortalShaft") as MeshInstance3D
	if shaft == null:
		shaft = MeshInstance3D.new()
		shaft.name = "PortalShaft"
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.07 if going_down else 0.11
		cyl.bottom_radius = 0.4 if going_down else 0.22
		cyl.height = 3.6
		cyl.radial_segments = 8
		shaft.mesh = cyl
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shaft)
	shaft.position = Vector3(0.0, 0.2 if going_down else 1.65, 0.0)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.albedo_color = Color(col.r, col.g, col.b, 0.3)
	smat.emission_enabled = true
	smat.emission = col
	smat.emission_energy_multiplier = 2.5
	shaft.material_override = smat
	_shaft_mat = smat

	var light: OmniLight3D = get_node_or_null("PortalLight") as OmniLight3D
	if light == null:
		light = OmniLight3D.new()
		light.name = "PortalLight"
		light.shadow_enabled = false
		add_child(light)
	light.light_color = col
	light.light_energy = 1.35
	light.omni_range = 4.2
	light.position = Vector3(0.0, 0.7 if going_down else 1.2, 0.0)

	var sparks: GPUParticles3D = get_node_or_null("PortalSparks") as GPUParticles3D
	if sparks == null:
		sparks = GPUParticles3D.new()
		sparks.name = "PortalSparks"
		sparks.amount = 8
		sparks.lifetime = 0.55
		sparks.explosiveness = 0.18
		sparks.visibility_aabb = AABB(Vector3(-2, -4, -2), Vector3(4, 8, 4))
		sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sparks)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, -1.0 if going_down else 1.0, 0.0)
	pm.spread = 18.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 3.2
	pm.gravity = Vector3(0.0, -1.6 if going_down else 1.4, 0.0)
	pm.scale_min = 0.04
	pm.scale_max = 0.1
	pm.color = col
	sparks.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.2)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(col.r, col.g, col.b, 0.85)
	pmat.emission_enabled = true
	pmat.emission = col
	pmat.emission_energy_multiplier = 2.5
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = pmat
	sparks.draw_pass_1 = qm
	sparks.emitting = true


func _clear_cyber_portal_fx() -> void:
	_shaft_mat = null
	_rim_mat = null
	for nm in ["PortalShaft", "PortalLight", "PortalSparks"]:
		var n := get_node_or_null(nm)
		if n:
			n.queue_free()
	if _glow:
		_glow.visible = false


func _play_consume_burst() -> void:
	if _shaft_mat:
		_shaft_mat.emission_energy_multiplier = 5.5
		_shaft_mat.albedo_color.a = 0.55
	if _rim_mat:
		_rim_mat.emission_energy_multiplier = 6.0
	var sparks := get_node_or_null("PortalSparks") as GPUParticles3D
	if sparks:
		sparks.explosiveness = 0.95
		sparks.restart()
	var light := get_node_or_null("PortalLight") as OmniLight3D
	if light:
		light.light_energy = 2.4


## Short-lived rim + shaft at a world point (auto-surface / transit beat). FPS-cheap.
static func spawn_portal_burst(host: Node3D, world_pos: Vector3, going_down: bool) -> void:
	if host == null or not is_instance_valid(host):
		return
	var col := Color(1.0, 0.12, 0.55) if going_down else Color(1.0, 0.88, 0.4)
	var root := Node3D.new()
	root.name = "PortalBurst"
	host.add_child(root)
	root.global_position = world_pos

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.48
	torus.outer_radius = 0.78
	torus.rings = 10
	torus.ring_segments = 16
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = col
	rmat.emission_enabled = true
	rmat.emission = col
	rmat.emission_energy_multiplier = 4.4
	ring.material_override = rmat
	ring.position = Vector3(0.0, 0.08, 0.0)
	root.add_child(ring)

	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06 if going_down else 0.1
	cyl.bottom_radius = 0.32 if going_down else 0.18
	cyl.height = 3.4
	cyl.radial_segments = 8
	shaft.mesh = cyl
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.albedo_color = Color(col.r, col.g, col.b, 0.38)
	smat.emission_enabled = true
	smat.emission = col
	smat.emission_energy_multiplier = 3.2
	shaft.material_override = smat
	shaft.position = Vector3(0.0, 0.4 if going_down else 1.5, 0.0)
	root.add_child(shaft)

	var sparks := GPUParticles3D.new()
	sparks.amount = 10
	sparks.lifetime = 0.45
	sparks.one_shot = true
	sparks.explosiveness = 0.9
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, -1.0 if going_down else 1.0, 0.0)
	pm.spread = 22.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0.0, -4.0 if going_down else 2.0, 0.0)
	pm.scale_min = 0.05
	pm.scale_max = 0.12
	pm.color = col
	sparks.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.1, 0.18)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(col.r, col.g, col.b, 0.9)
	pmat.emission_enabled = true
	pmat.emission = col
	pmat.emission_energy_multiplier = 2.8
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = pmat
	sparks.draw_pass_1 = qm
	sparks.emitting = true
	root.add_child(sparks)

	var light := OmniLight3D.new()
	light.shadow_enabled = false
	light.light_color = col
	light.light_energy = 1.8
	light.omni_range = 3.8
	light.position = Vector3(0.0, 0.9, 0.0)
	root.add_child(light)

	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3(1.15, 1.25, 1.15), 0.12)
	tw.set_parallel(true)
	tw.tween_property(smat, "albedo_color:a", 0.0, 0.55)
	tw.tween_property(light, "light_energy", 0.0, 0.55)
	tw.set_parallel(false)
	tw.tween_callback(func () -> void:
		if is_instance_valid(root):
			root.queue_free()
	)


func _ensure_up_chevrons(col: Color) -> void:
	var is_sky: bool = portal_kind == Kind.SKY_RAMP
	for i in 3:
		var nm: String = "ChevronUp%d" % i
		var ch: MeshInstance3D = get_node_or_null(nm) as MeshInstance3D
		if ch == null:
			ch = MeshInstance3D.new()
			ch.name = nm
			var box := BoxMesh.new()
			box.size = Vector3(0.78 - float(i) * 0.08, 0.09, 0.2)
			ch.mesh = box
			add_child(ch)
		if is_sky:
			# Ascending chevrons climbing the steep sky ramp
			ch.position = Vector3(0.0, 0.42 + float(i) * 0.28, 0.85 - float(i) * 0.65)
			ch.rotation_degrees = Vector3(-34.0, 0.0, 0.0)
			ch.visible = true
		else:
			# Low flat bounce bars on the street jump pad
			ch.position = Vector3(0.0, 0.26, 0.65 - float(i) * 0.65)
			ch.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
			ch.visible = i < 2
		_set_mat(ch, col, 3.6)


func _apply_boost_silhouette(_col_main: Color, col_glow: Color) -> void:
	var is_sky: bool = portal_kind == Kind.SKY_RAMP
	var slope := get_node_or_null("Slope") as MeshInstance3D
	if slope != null:
		if is_sky:
			slope.visible = true
			slope.scale = Vector3(1.0, 1.25, 1.15)
			slope.position = Vector3(0.0, 0.98, -0.2)
		else:
			# Street jump pad: compact low-profile deck rather than a steep ramp
			slope.visible = false
	if is_sky:
		var old_ring := get_node_or_null("PadRing")
		if old_ring != null:
			old_ring.queue_free()
		# Tall cyan launch-lip gate pylons + crossbar so sky ramp reads at a glance
		for side_i in 2:
			var side: float = -1.0 if side_i == 0 else 1.0
			var pnm: String = "SkyBeaconL" if side_i == 0 else "SkyBeaconR"
			var pylon := get_node_or_null(pnm) as MeshInstance3D
			if pylon == null:
				pylon = MeshInstance3D.new()
				pylon.name = pnm
				var pb := BoxMesh.new()
				pb.size = Vector3(0.14, 1.48, 0.22)
				pylon.mesh = pb
				pylon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(pylon)
			pylon.position = Vector3(side * 0.92, 0.96, -1.25)
			_set_mat(pylon, col_glow, 3.6)
		var bar := get_node_or_null("SkyBeaconTop") as MeshInstance3D
		if bar == null:
			bar = MeshInstance3D.new()
			bar.name = "SkyBeaconTop"
			var bb := BoxMesh.new()
			bb.size = Vector3(1.98, 0.12, 0.18)
			bar.mesh = bb
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(bar)
		bar.position = Vector3(0.0, 1.66, -1.25)
		_set_mat(bar, col_glow, 4.0)
	else:
		for bnm in ["SkyBeaconL", "SkyBeaconR", "SkyBeaconTop"]:
			var bn := get_node_or_null(bnm)
			if bn != null:
				bn.queue_free()
		# Flat glowing bounce ring on the street jump pad deck
		var ring := get_node_or_null("PadRing") as MeshInstance3D
		if ring == null:
			ring = MeshInstance3D.new()
			ring.name = "PadRing"
			var tm := TorusMesh.new()
			tm.inner_radius = 0.56
			tm.outer_radius = 0.78
			tm.rings = 10
			tm.ring_segments = 16
			ring.mesh = tm
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(ring)
		ring.position = Vector3(0.0, 0.24, 0.0)
		_set_mat(ring, col_glow, 4.0)


func _clear_boost_silhouette() -> void:
	var slope := get_node_or_null("Slope") as MeshInstance3D
	if slope != null:
		slope.visible = true
		slope.scale = Vector3.ONE
		slope.position = Vector3(0.0, 0.85, -0.2)
	for nm in ["PadRing", "SkyBeaconL", "SkyBeaconR", "SkyBeaconTop"]:
		var n := get_node_or_null(nm)
		if n != null:
			n.queue_free()


func _update_warn_pulse(delta: float) -> void:
	if _consumed:
		return
	var player := _find_player()
	if player == null:
		return
	var ahead: float = player.global_position.z - global_position.z
	# Portal ahead of player
	if global_position.z < player.global_position.z - 1.0 and ahead < warn_distance:
		if not _approach_signaled:
			_approach_signaled = true
			approaching.emit(portal_kind as int)
		var prox: float = clampf(1.0 - ahead / warn_distance, 0.0, 1.0)
		_pulse_t += delta * (8.0 + prox * 10.0)
		var pulse_amp: float = (0.04 + 0.08 * prox) if _is_ug_portal() else (0.06 + 0.12 * prox)
		var pulse: float = 1.0 + pulse_amp * sin(_pulse_t)
		scale = _base_scale * pulse
		if _arrow:
			var base_ay: float = 0.9
			match portal_kind:
				Kind.UNDERGROUND_EXIT, Kind.RAMP_UP, Kind.SKY_RAMP:
					base_ay = 0.9
				_:
					base_ay = 0.2
			_arrow.position.y = base_ay + sin(_pulse_t * 1.5) * 0.12
		if _shaft_mat:
			_shaft_mat.emission_energy_multiplier = 2.2 + prox * 2.4 + sin(_pulse_t) * (0.35 + prox * 0.7)
			_shaft_mat.albedo_color.a = 0.22 + prox * 0.22
		if _rim_mat:
			_rim_mat.emission_energy_multiplier = 3.6 + prox * 2.2 + sin(_pulse_t * 1.2) * 0.8
		var shaft_n := get_node_or_null("PortalShaft") as MeshInstance3D
		if shaft_n:
			var wobble: float = 1.0 + 0.06 * sin(_pulse_t)
			shaft_n.scale = Vector3(1.0 + prox * 0.12, wobble, 1.0 + prox * 0.12)
		var light := get_node_or_null("PortalLight") as OmniLight3D
		if light:
			light.light_energy = 1.1 + prox * 1.1 + sin(_pulse_t) * 0.25
	else:
		scale = _base_scale
		var shaft_idle := get_node_or_null("PortalShaft") as MeshInstance3D
		if shaft_idle:
			shaft_idle.scale = Vector3.ONE


var _floor_skip_logged: bool = false


func is_jump_boost() -> bool:
	return portal_kind == Kind.RAMP_UP or portal_kind == Kind.SKY_RAMP


func is_jump_boost_claimable() -> bool:
	return _active and not _consumed and not paused and is_jump_boost()


func boost_hit_half_z() -> float:
	if _collision and _collision.shape is BoxShape3D:
		return (_collision.shape as BoxShape3D).size.z * 0.5 + 0.10
	return 1.8


func _poll_jump_boost_overlap() -> void:
	if not is_jump_boost_claimable():
		return
	var player := _find_player()
	if player == null:
		return
	# XZ occupancy — Y is ignored so a dive above the 1.5 m box still lands on the pad
	if absf(global_position.x - player.global_position.x) > 0.95:
		return
	if absf(global_position.z - player.global_position.z) > boost_hit_half_z():
		return
	_try_use(player)


func _on_body_entered(body: Node3D) -> void:
	_try_use(body)


func _try_use(body: Node) -> void:
	if not _active or _consumed or paused or body == null:
		return
	if not (body.is_in_group("player") or body.has_method("take_ramp_up")):
		return
	# Jump pads lie on the street. A player on the sky glass, a roof or underground
	# is on another floor: the pad below/above must not launch them (XZ overlap only).
	if is_jump_boost():
		var pfl: Variant = body.get("floor_level")
		if pfl != null and int(pfl) != 0:
			if not _floor_skip_logged and OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
				_floor_skip_logged = true
				Log.p("[JumpAudit] PAD_IGNORED player floor=%d pad kind=%d (pad is on the street floor)" % [int(pfl), portal_kind as int])
			return
	# Lane check — must be roughly on same lane
	var p_lane: Variant = body.get("lane")
	if p_lane != null and abs(int(p_lane) - lane) > 0:
		# Allow if X is close enough (during lane tween)
		if body is Node3D:
			if absf((body as Node3D).global_position.x - global_position.x) > 0.95:
				return
		else:
			return

	var ok := false
	match portal_kind:
		Kind.RAMP_UP:
			if body.has_method("take_ramp_up"):
				ok = bool(body.call("take_ramp_up"))
		Kind.SKY_RAMP:
			if body.has_method("take_sky_ramp"):
				ok = bool(body.call("take_sky_ramp"))
			elif body.has_method("take_ramp_up"):
				ok = bool(body.call("take_ramp_up"))
		Kind.HOLE, Kind.RAMP_DOWN:
			if body.has_method("fall_to_lower"):
				ok = bool(body.call("fall_to_lower"))
		Kind.UNDERGROUND_DROP:
			if body.has_method("enter_underground"):
				ok = bool(body.call("enter_underground"))
		Kind.UNDERGROUND_EXIT:
			if body.has_method("exit_underground"):
				ok = bool(body.call("exit_underground"))
	if not ok:
		return
	if (portal_kind == Kind.RAMP_UP or portal_kind == Kind.SKY_RAMP) and body is Node3D and OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		var st := get_stack()
		var via := str(st[1].get("function", "?")) if st.size() > 1 else "?"
		var pl := body as Node3D
		Log.p("[JumpAudit] PAD_TRIGGER kind=%d via=%s pad_y=%.2f player_y=%.2f dy=%.2f dx=%.2f dz=%.2f" % [portal_kind as int, via, global_position.y, pl.global_position.y, pl.global_position.y - global_position.y, pl.global_position.x - global_position.x, pl.global_position.z - global_position.z])
	_consumed = true
	used.emit(portal_kind as int)
	set_deferred("monitoring", false)
	_play_consume_burst()
	# Quick dissolve
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(0.2, 0.2, 0.2), 0.18)
	tw.tween_callback(func () -> void: destroy())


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
