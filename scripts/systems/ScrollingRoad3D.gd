extends Node3D
class_name ScrollingRoad3D
## Dual-floor neon road. Themes match Pro Design refs:
## city = QLNhR cyan/magenta, tunnel = industrial, cyber = dark (izawZ red in hardcore).

signal distance_scrolled(total: float)
signal theme_changed(theme_id: String)

@export var base_speed: float = 12.0
@export var speed_multiplier: float = 1.0
@export var use_speed_source: bool = true
@export var speed_source_path: NodePath
@export var paused: bool = false

@export var segment_length: float = 20.0
## ~3× prior draw distance (more segments + longer wrap)
@export var segment_count: int = 18
@export var road_width: float = 8.0
@export var road_thickness: float = 0.22
@export var upper_floor_y: float = 2.45
## Transparent sky road (third play surface above trucks)
@export var sky_floor_y: float = 4.2
## Under-district floor (deep so jump chase-cam stays below street slab, no tilt)
@export var underground_y: float = -8.5
@export var wrap_past_z: float = 45.0
## Clear height floor → ceiling (spans down to street underside at y≈-0.18)
@export var underground_tunnel_height: float = 8.32

var _street_layers: Array[Node3D] = []
var _mat_sky: StandardMaterial3D

var _external_speed: float = -1.0
var _scroll_distance: float = 0.0
var _segments: Array[Node3D] = []
var _speed_source: Node = null
var _theme_id: String = "city"
var _hardcore: bool = false

var _mat_road: StandardMaterial3D
var _mat_road_upper: StandardMaterial3D
var _mat_lane: StandardMaterial3D
var _mat_edge_lower: StandardMaterial3D
var _mat_edge_upper: StandardMaterial3D
var _mat_side: StandardMaterial3D
var _mat_building: StandardMaterial3D
var _mat_neon_a: StandardMaterial3D
var _mat_neon_b: StandardMaterial3D
var _mat_window: StandardMaterial3D
var _mat_pillar: StandardMaterial3D
var _mat_rail: StandardMaterial3D
var _mat_glow_line: StandardMaterial3D
var _mat_underground: StandardMaterial3D
var _mat_underground_edge: StandardMaterial3D
var _mat_ug_structure: StandardMaterial3D


func _ready() -> void:
	if use_speed_source and speed_source_path != NodePath(""):
		_speed_source = get_node_or_null(speed_source_path)
	_build_materials()
	_apply_theme_palette(_theme_id, _hardcore)
	_build_segments()
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		print("[ScrollingRoad3D] ready segments=", _segments.size(), " theme=", _theme_id)


func _process(delta: float) -> void:
	if paused:
		return
	var speed: float = get_scroll_speed()
	if speed <= 0.0:
		return
	var dz: float = speed * delta
	_scroll_distance += dz
	distance_scrolled.emit(_scroll_distance)
	for seg in _segments:
		if not is_instance_valid(seg):
			continue
		seg.position.z += dz
		if seg.position.z > wrap_past_z:
			seg.position.z -= segment_count * segment_length


func set_scroll_speed(speed: float) -> void:
	_external_speed = speed


func get_scroll_speed() -> float:
	var raw: float
	if _external_speed >= 0.0:
		raw = _external_speed
	elif use_speed_source and _speed_source != null:
		var from_source: Variant = _speed_source.get("speed")
		raw = float(from_source) if from_source != null else base_speed
	else:
		raw = base_speed
	if raw <= 0.0:
		raw = base_speed
	return raw * speed_multiplier


func set_paused(value: bool) -> void:
	paused = value


func get_distance_scrolled() -> float:
	return _scroll_distance


func setup_speed_source(node: Node) -> void:
	_speed_source = node
	use_speed_source = node != null


func get_theme_id() -> String:
	return _theme_id


var _theme_darkness: float = 0.0


func set_environment_theme(theme_id: String, hardcore: bool = false, darkness: float = -1.0) -> void:
	if theme_id.is_empty():
		theme_id = "city"
	var d: float = _theme_darkness if darkness < 0.0 else clampf(darkness, 0.0, 1.0)
	var theme_swap: bool = theme_id != _theme_id or hardcore != _hardcore
	if not theme_swap and absf(d - _theme_darkness) < 0.015:
		return
	_theme_id = theme_id
	_hardcore = hardcore
	_theme_darkness = d
	_apply_theme_palette(_theme_id, _hardcore)
	_apply_darkness_to_palette(_theme_darkness)
	# Full rebuild only on theme/mode swap (shared mats update darkness in place)
	if theme_swap:
		_build_segments()
		theme_changed.emit(_theme_id)
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			print("[ScrollingRoad3D] theme → ", _theme_id, " hardcore=", _hardcore, " dark=", "%.2f" % _theme_darkness)
	else:
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			print("[ScrollingRoad3D] darkness → ", "%.2f" % _theme_darkness)


## Theme swap every 5 levels. Late run uses darker palette ids.
func theme_for_level(level: int) -> String:
	var step: int = int(floor(float(maxi(level, 1) - 1) / 5.0)) # 0@L1, 1@L6, 2@L11…
	# Early: city → tunnel → cyber. Late (from L16 / step≥3): void → ember → abyss
	if step < 3:
		match step % 3:
			0: return "city"
			1: return "tunnel"
			_: return "cyber"
	match step % 3:
		0: return "void" # near-black neon city
		1: return "ember" # dying industrial heat
		_: return "abyss" # deepest purple/black


## Dim road neon / asphalt as level approaches 30.
func _apply_darkness_to_palette(dark: float) -> void:
	dark = clampf(dark, 0.0, 1.0)
	if dark <= 0.001:
		return
	# Asphalt deeper, neon weaker, windows dimmer
	var mul: float = lerpf(1.0, 0.45, dark)
	_mat_road.albedo_color = _mat_road.albedo_color * lerpf(1.0, 0.55, dark)
	_mat_side.albedo_color = _mat_side.albedo_color * lerpf(1.0, 0.5, dark)
	_mat_building.albedo_color = _mat_building.albedo_color * lerpf(1.0, 0.4, dark)
	_mat_lane.emission_energy_multiplier = lerpf(0.55, 0.25, dark)
	_mat_edge_lower.emission_energy_multiplier = lerpf(2.0, 0.9, dark)
	_mat_neon_a.emission_energy_multiplier = lerpf(3.5, 1.4, dark) * mul
	_mat_neon_b.emission_energy_multiplier = lerpf(3.5, 1.4, dark) * mul
	_mat_window.emission_energy_multiplier = lerpf(1.8, 0.55, dark)
	_mat_glow_line.emission_energy_multiplier = lerpf(0.7, 0.3, dark)
	_mat_rail.emission_energy_multiplier = lerpf(1.5, 0.7, dark)


func _build_materials() -> void:
	_mat_road = StandardMaterial3D.new()
	_mat_road.roughness = 0.72
	_mat_road.metallic = 0.35
	# Dark low-sat asphalt so obstacles pop
	_mat_road.albedo_color = Color(0.032, 0.032, 0.04)

	_mat_road_upper = StandardMaterial3D.new()
	_mat_road_upper.roughness = 0.45
	_mat_road_upper.metallic = 0.4
	_mat_road_upper.emission_enabled = true
	_mat_road_upper.emission_energy_multiplier = 0.25

	_mat_lane = StandardMaterial3D.new()
	_mat_lane.emission_enabled = true
	_mat_lane.emission_energy_multiplier = 0.55

	_mat_edge_lower = StandardMaterial3D.new()
	_mat_edge_lower.emission_enabled = true
	_mat_edge_lower.emission_energy_multiplier = 2.2

	_mat_edge_upper = StandardMaterial3D.new()
	_mat_edge_upper.emission_enabled = true
	_mat_edge_upper.emission_energy_multiplier = 1.6

	_mat_side = StandardMaterial3D.new()
	_mat_side.roughness = 1.0

	_mat_building = StandardMaterial3D.new()
	_mat_building.roughness = 0.65
	_mat_building.metallic = 0.2

	_mat_neon_a = StandardMaterial3D.new()
	_mat_neon_a.emission_enabled = true
	_mat_neon_a.emission_energy_multiplier = 3.2

	_mat_neon_b = StandardMaterial3D.new()
	_mat_neon_b.emission_enabled = true
	_mat_neon_b.emission_energy_multiplier = 3.0

	_mat_window = StandardMaterial3D.new()
	_mat_window.emission_enabled = true
	_mat_window.emission_energy_multiplier = 1.6

	_mat_pillar = StandardMaterial3D.new()
	_mat_pillar.roughness = 0.5
	_mat_pillar.metallic = 0.45

	_mat_rail = StandardMaterial3D.new()
	_mat_rail.emission_enabled = true
	_mat_rail.emission_energy_multiplier = 1.5

	_mat_glow_line = StandardMaterial3D.new()
	_mat_glow_line.emission_enabled = true
	_mat_glow_line.emission_energy_multiplier = 0.7

	_mat_underground = StandardMaterial3D.new()
	_mat_underground.roughness = 0.85
	_mat_underground.metallic = 0.25
	_mat_underground.albedo_color = Color(0.03, 0.015, 0.05)
	_mat_underground.emission_enabled = true
	_mat_underground.emission = Color(0.18, 0.02, 0.12)
	_mat_underground.emission_energy_multiplier = 0.18

	_mat_underground_edge = StandardMaterial3D.new()
	_mat_underground_edge.emission_enabled = true
	_mat_underground_edge.emission_energy_multiplier = 2.4
	_mat_underground_edge.albedo_color = Color(0.9, 0.1, 0.4)
	_mat_underground_edge.emission = Color(0.85, 0.05, 0.3)

	# UG ribs/ceiling — faint purple emission so they never read as unlit black boxes
	_mat_ug_structure = StandardMaterial3D.new()
	_mat_ug_structure.roughness = 0.42
	_mat_ug_structure.metallic = 0.5
	_mat_ug_structure.albedo_color = Color(0.08, 0.03, 0.12)
	_mat_ug_structure.emission_enabled = true
	_mat_ug_structure.emission = Color(0.22, 0.06, 0.32)
	_mat_ug_structure.emission_energy_multiplier = 0.35


func _apply_theme_palette(theme_id: String, hardcore: bool) -> void:
	# Floor distinction always: lower = warm amber edge, upper = cool cyan rail
	# Late-game aliases map onto darker base palettes
	match theme_id:
		"void":
			theme_id = "city"
		"ember":
			theme_id = "tunnel"
		"abyss":
			theme_id = "cyber"
	match theme_id:
		"tunnel":
			_mat_road.albedo_color = Color(0.05, 0.045, 0.04)
			_mat_road_upper.albedo_color = Color(0.28, 0.24, 0.18)
			_mat_road_upper.emission = Color(0.9, 0.45, 0.1)
			_mat_lane.albedo_color = Color(1.0, 0.75, 0.2)
			_mat_lane.emission = Color(1.0, 0.55, 0.08)
			_mat_edge_lower.albedo_color = Color(1.0, 0.55, 0.1)
			_mat_edge_lower.emission = Color(1.0, 0.4, 0.05)
			_mat_edge_upper.albedo_color = Color(1.0, 0.7, 0.2)
			_mat_edge_upper.emission = Color(1.0, 0.5, 0.05)
			_mat_side.albedo_color = Color(0.16, 0.14, 0.12)
			_mat_building.albedo_color = Color(0.2, 0.18, 0.15)
			_mat_neon_a.albedo_color = Color(1.0, 0.5, 0.1)
			_mat_neon_a.emission = Color(1.0, 0.4, 0.05)
			_mat_neon_b.albedo_color = Color(1.0, 0.85, 0.2)
			_mat_neon_b.emission = Color(1.0, 0.7, 0.1)
			_mat_window.albedo_color = Color(1.0, 0.7, 0.25)
			_mat_window.emission = Color(1.0, 0.55, 0.1)
			_mat_pillar.albedo_color = Color(0.28, 0.25, 0.2)
			_mat_rail.albedo_color = Color(1.0, 0.55, 0.12)
			_mat_rail.emission = Color(1.0, 0.4, 0.05)
			_mat_glow_line.albedo_color = Color(1.0, 0.6, 0.15)
			_mat_glow_line.emission = Color(1.0, 0.45, 0.05)
		"cyber":
			_mat_road.albedo_color = Color(0.03, 0.035, 0.06)
			_mat_road_upper.albedo_color = Color(0.08, 0.12, 0.22)
			_mat_road_upper.emission = Color(0.3, 0.2, 0.9) if not hardcore else Color(0.9, 0.1, 0.25)
			_mat_lane.albedo_color = Color(0.9, 0.86, 0.58) if not hardcore else Color(1.0, 0.2, 0.35)
			_mat_lane.emission = Color(0.8, 0.74, 0.38) if not hardcore else Color(1.0, 0.12, 0.25)
			_mat_edge_lower.albedo_color = Color(0.7, 0.2, 1.0) if not hardcore else Color(1.0, 0.15, 0.3)
			_mat_edge_lower.emission = Color(0.55, 0.1, 0.95) if not hardcore else Color(1.0, 0.1, 0.2)
			_mat_edge_upper.albedo_color = Color(0.2, 1.0, 0.9) if not hardcore else Color(1.0, 0.25, 0.4)
			_mat_edge_upper.emission = Color(0.15, 0.9, 0.85) if not hardcore else Color(1.0, 0.15, 0.3)
			_mat_side.albedo_color = Color(0.04, 0.05, 0.1)
			_mat_building.albedo_color = Color(0.06, 0.07, 0.14)
			_mat_neon_a.albedo_color = Color(0.2, 1.0, 0.85) if not hardcore else Color(1.0, 0.12, 0.28)
			_mat_neon_a.emission = Color(0.15, 0.95, 0.8) if not hardcore else Color(1.0, 0.08, 0.2)
			_mat_neon_b.albedo_color = Color(0.85, 0.25, 1.0) if not hardcore else Color(1.0, 0.3, 0.15)
			_mat_neon_b.emission = Color(0.7, 0.15, 1.0) if not hardcore else Color(1.0, 0.2, 0.08)
			_mat_window.albedo_color = Color(0.5, 0.7, 1.0) if not hardcore else Color(1.0, 0.35, 0.4)
			_mat_window.emission = Color(0.4, 0.6, 1.0) if not hardcore else Color(1.0, 0.25, 0.3)
			_mat_pillar.albedo_color = Color(0.12, 0.14, 0.2)
			_mat_rail.albedo_color = Color(0.3, 1.0, 0.95) if not hardcore else Color(1.0, 0.2, 0.35)
			_mat_rail.emission = Color(0.2, 0.9, 0.85) if not hardcore else Color(1.0, 0.12, 0.25)
			_mat_glow_line.albedo_color = _mat_lane.albedo_color
			_mat_glow_line.emission = _mat_lane.emission
		_: # cyberpunk city — dark asphalt, thin white/yellow lanes
			_mat_road.albedo_color = Color(0.032, 0.032, 0.04)
			_mat_road_upper.albedo_color = Color(0.08, 0.08, 0.12)
			_mat_road_upper.emission = Color(0.3, 0.2, 0.8)
			_mat_lane.albedo_color = Color(0.92, 0.88, 0.62)
			_mat_lane.emission = Color(0.85, 0.78, 0.4)
			_mat_edge_lower.albedo_color = Color(1.0, 0.2, 0.75)
			_mat_edge_lower.emission = Color(1.0, 0.1, 0.6)
			_mat_edge_upper.albedo_color = Color(0.3, 0.95, 1.0)
			_mat_edge_upper.emission = Color(0.2, 0.9, 1.0)
			_mat_side.albedo_color = Color(0.05, 0.045, 0.08)
			_mat_building.albedo_color = Color(0.08, 0.08, 0.16)
			_mat_neon_a.albedo_color = Color(0.15, 0.95, 1.0)
			_mat_neon_a.emission = Color(0.1, 0.9, 1.0)
			_mat_neon_b.albedo_color = Color(1.0, 0.15, 0.75)
			_mat_neon_b.emission = Color(1.0, 0.08, 0.6)
			_mat_window.albedo_color = Color(0.9, 0.5, 1.0)
			_mat_window.emission = Color(0.75, 0.3, 1.0)
			_mat_pillar.albedo_color = Color(0.12, 0.12, 0.2)
			_mat_rail.albedo_color = Color(0.35, 0.95, 1.0)
			_mat_rail.emission = Color(0.25, 0.9, 1.0)
			_mat_glow_line.albedo_color = Color(0.9, 0.86, 0.55)
			_mat_glow_line.emission = Color(0.82, 0.75, 0.35)
	_mat_lane.emission_energy_multiplier = 0.55
	_mat_edge_lower.emission_energy_multiplier = 2.0
	_mat_neon_a.emission_energy_multiplier = 3.5
	_mat_neon_b.emission_energy_multiplier = 3.5

	if hardcore:
		# izawZ / prompt 25 theme match + aggressive tone
		_mat_road.albedo_color = _mat_road.albedo_color * Color(0.55, 0.4, 0.45)
		_mat_neon_a.albedo_color = Color(1.0, 0.12, 0.28)
		_mat_neon_a.emission = Color(1.0, 0.08, 0.2)
		_mat_neon_a.emission_energy_multiplier = 3.8
		_mat_neon_b.albedo_color = Color(1.0, 0.25, 0.15)
		_mat_neon_b.emission = Color(1.0, 0.15, 0.08)
		_mat_neon_b.emission_energy_multiplier = 3.5
		_mat_lane.emission_energy_multiplier = 2.2
		_mat_edge_lower.albedo_color = Color(1.0, 0.2, 0.25)
		_mat_edge_lower.emission = Color(1.0, 0.1, 0.15)
		_mat_side.albedo_color = Color(0.04, 0.03, 0.06)
	# Horizon interest: stronger far neon always (prompt 24)
	_mat_window.emission_energy_multiplier = maxf(_mat_window.emission_energy_multiplier, 1.8)


func set_street_layer_visible(visible_street: bool) -> void:
	## When underground: hide street slab so jump cam never sees road underside
	for n in _street_layers:
		if is_instance_valid(n):
			n.visible = visible_street


func _build_segments() -> void:
	for c in get_children():
		c.queue_free()
	_segments.clear()
	_street_layers.clear()
	var start_z: float = -segment_length * (segment_count * 0.5) + segment_length * 0.5
	for i in segment_count:
		var seg := _make_segment()
		seg.position = Vector3(0.0, 0.0, start_z + i * segment_length)
		add_child(seg)
		_segments.append(seg)


func _make_segment() -> Node3D:
	var root := Node3D.new()
	root.name = "RoadSegment"

	# Street layer (hide while player is underground)
	var street := Node3D.new()
	street.name = "StreetLayer"
	root.add_child(street)
	_street_layers.append(street)
	_add_road_slab(street, 0.0, _mat_road)
	_add_lane_marks(street, 0.0, false)
	_add_edges(street, 0.0, _mat_edge_lower)
	_add_glow_strips(street, 0.0, false)
	for side in [-1.0, 1.0]:
		var curb := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(3.2, 0.35, segment_length)
		curb.mesh = cb
		curb.position = Vector3(side * (road_width * 0.5 + 1.5), 0.05, 0.0)
		curb.material_override = _mat_side
		street.add_child(curb)
		var grass := MeshInstance3D.new()
		var gb := BoxMesh.new()
		gb.size = Vector3(18.0, 0.2, segment_length)
		grass.mesh = gb
		grass.position = Vector3(side * (road_width * 0.5 + 10.0), -0.2, 0.0)
		grass.material_override = _mat_side
		street.add_child(grass)

	# Sky platforms are SPAWNED per-lane stretches (not a permanent full-width road)

	# Underground metro tunnel floor
	_add_road_slab(root, underground_y, _mat_underground)
	_add_tunnel_lane_marks(root, underground_y)
	_add_edges(root, underground_y, _mat_underground_edge)
	_add_underground_props(root)

	_add_side_props(root)
	_add_far_city_wall(root)
	return root


func _add_sky_road(root: Node3D) -> void:
	if _mat_sky == null:
		_mat_sky = StandardMaterial3D.new()
		_mat_sky.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_sky.albedo_color = Color(0.32, 0.38, 0.46, 0.38)
		_mat_sky.emission_enabled = true
		_mat_sky.emission = Color(0.28, 0.34, 0.42)
		_mat_sky.emission_energy_multiplier = 0.35
		_mat_sky.roughness = 0.15
		_mat_sky.metallic = 0.35
		_mat_sky.cull_mode = BaseMaterial3D.CULL_DISABLED
	var slab := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(road_width * 0.92, 0.08, segment_length * 0.98)
	slab.mesh = box
	slab.position = Vector3(0.0, sky_floor_y - 0.04, 0.0)
	slab.material_override = _mat_sky
	root.add_child(slab)
	# Neon edge rails
	var edge_x: float = road_width * 0.42
	for x in [-edge_x, edge_x]:
		var rail := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.1, 0.06, segment_length * 0.96)
		rail.mesh = rb
		rail.position = Vector3(x, sky_floor_y + 0.02, 0.0)
		rail.material_override = _mat_neon_a if _mat_neon_a else _mat_sky
		root.add_child(rail)
	# Lane dashes on glass
	var half_lane: float = road_width / 6.0
	for x in [-half_lane, half_lane]:
		var line := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.06, 0.03, segment_length * 0.9)
		line.mesh = lb
		line.position = Vector3(x, sky_floor_y + 0.01, 0.0)
		line.material_override = _mat_lane if _mat_lane else _mat_sky
		root.add_child(line)


func _add_underground_props(root: Node3D) -> void:
	# Cyberpunk underground district: tall vault so jump cam never eats the ceiling.
	# Pin slab just under street; extra headroom comes from lowering the floor.
	const STREET_SLAB_UNDERSIDE := -0.18
	var tunnel_h: float = maxf(underground_tunnel_height, STREET_SLAB_UNDERSIDE - underground_y)
	var wall_x: float = road_width * 0.5 + 0.7
	for side in [-1.0, 1.0]:
		# Tall district wall with neon
		var wall := MeshInstance3D.new()
		var wb := BoxMesh.new()
		wb.size = Vector3(1.8, tunnel_h, segment_length * 0.98)
		wall.mesh = wb
		wall.position = Vector3(side * wall_x, underground_y + tunnel_h * 0.5, 0.0)
		wall.material_override = _mat_underground
		root.add_child(wall)
		# Support ribs
		for r in range(4):
			var rib := MeshInstance3D.new()
			var rb := BoxMesh.new()
			rb.size = Vector3(0.28, tunnel_h * 0.92, 0.4)
			rib.mesh = rb
			rib.position = Vector3(
				side * (wall_x - 0.6),
				underground_y + tunnel_h * 0.48,
				-segment_length * 0.4 + r * (segment_length * 0.26)
			)
			rib.material_override = _mat_ug_structure if _mat_ug_structure else _mat_pillar
			root.add_child(rib)
			var strip := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(0.07, tunnel_h * 0.75, 0.09)
			strip.mesh = sb
			strip.position = rib.position + Vector3(side * -0.14, 0.0, 0.0)
			strip.material_override = _mat_underground_edge
			root.add_child(strip)
		# Pipe runs mid-wall (jump-overable visual props sit higher)
		var pipe := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.16, 0.16, segment_length * 0.92)
		pipe.mesh = pb
		pipe.position = Vector3(side * (wall_x - 0.75), underground_y + tunnel_h * 0.55, 0.0)
		pipe.material_override = _mat_underground_edge
		root.add_child(pipe)
		var pipe2 := MeshInstance3D.new()
		var pb2 := BoxMesh.new()
		pb2.size = Vector3(0.12, 0.12, segment_length * 0.92)
		pipe2.mesh = pb2
		pipe2.position = Vector3(side * (wall_x - 0.75), underground_y + tunnel_h * 0.42, 0.0)
		pipe2.material_override = _mat_neon_b if _mat_neon_b else _mat_underground_edge
		root.add_child(pipe2)
		# Holo-sign panels along tall wall (spread over height)
		for k in range(3):
			var sign := MeshInstance3D.new()
			var snb := BoxMesh.new()
			snb.size = Vector3(0.08, 1.1, 2.4)
			sign.mesh = snb
			sign.position = Vector3(
				side * (wall_x - 0.95),
				underground_y + 1.8 + float(k) * 1.4,
				-segment_length * 0.25 + float(k) * 5.0
			)
			sign.material_override = _mat_neon_a if k % 2 == 0 else _mat_neon_b
			root.add_child(sign)
	# Solid ceiling just under street so jumps never poke into world level
	var ceil_y: float = minf(underground_y + tunnel_h, STREET_SLAB_UNDERSIDE)
	var ceil := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(road_width + 2.4, 0.22, segment_length)
	ceil.mesh = cb
	ceil.position = Vector3(0.0, ceil_y, 0.0)
	ceil.material_override = _mat_underground
	root.add_child(ceil)
	# Ceiling ribs high above the runner
	for r in range(5):
		var crib := MeshInstance3D.new()
		var crb := BoxMesh.new()
		crb.size = Vector3(road_width + 1.8, 0.16, 0.3)
		crib.mesh = crb
		crib.position = Vector3(0.0, ceil_y - 0.12, -segment_length * 0.42 + r * (segment_length * 0.2))
		crib.material_override = _mat_ug_structure if _mat_ug_structure else _mat_pillar
		root.add_child(crib)
	# Neon light strips on the high ceiling
	var light := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.4, 0.06, segment_length * 0.9)
	light.mesh = lb
	light.position = Vector3(0.0, ceil_y - 0.28, 0.0)
	light.material_override = _mat_underground_edge
	root.add_child(light)
	# Wall-hugging service boxes — out of lanes, emitting (never untyped black platforms)
	for side in [-1.0, 1.0]:
		var duct := MeshInstance3D.new()
		var db := BoxMesh.new()
		db.size = Vector3(0.42, 0.5, 1.5)
		duct.mesh = db
		duct.position = Vector3(side * (wall_x - 0.55), underground_y + 1.1, -segment_length * 0.18)
		duct.material_override = _mat_underground_edge
		root.add_child(duct)
	# Floor edge rails
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rlb := BoxMesh.new()
		rlb.size = Vector3(0.12, 0.08, segment_length)
		rail.mesh = rlb
		rail.position = Vector3(side * (road_width * 0.42), underground_y + 0.06, 0.0)
		rail.material_override = _mat_underground_edge
		root.add_child(rail)


func _add_road_slab(root: Node3D, y: float, mat: StandardMaterial3D) -> void:
	var road_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(road_width, road_thickness, segment_length)
	road_mesh.mesh = box
	road_mesh.position = Vector3(0.0, y - road_thickness * 0.5, 0.0)
	road_mesh.material_override = mat
	root.add_child(road_mesh)


func _add_tunnel_lane_marks(root: Node3D, y: float) -> void:
	# Sparse service markings — reads as tunnel, not open boulevard
	var half_lane: float = road_width / 6.0
	for x in [-half_lane, half_lane]:
		var line := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.06, 0.02, segment_length * 0.9)
		line.mesh = lb
		line.position = Vector3(x, y + 0.015, 0.0)
		line.material_override = _mat_underground_edge
		root.add_child(line)


func _add_lane_marks(root: Node3D, y: float, upper: bool) -> void:
	# Strong 3-lane separation (prompts 3, 12)
	var half_lane: float = road_width / 6.0
	for x in [-half_lane, half_lane]:
		var line := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.055, 0.022, segment_length * 0.96)
		line.mesh = lb
		line.position = Vector3(x, y + 0.02, 0.0)
		line.material_override = _mat_lane
		root.add_child(line)
	for j in range(6):
		var dash := MeshInstance3D.new()
		var db := BoxMesh.new()
		db.size = Vector3(0.07, 0.02, 1.2)
		dash.mesh = db
		dash.position = Vector3(0.0, y + 0.022, -segment_length * 0.4 + j * (segment_length * 0.16))
		dash.material_override = _mat_glow_line
		root.add_child(dash)


func _add_edges(root: Node3D, y: float, mat: StandardMaterial3D) -> void:
	# Street edges warm/magenta (prompt 16)
	var edge_x: float = road_width * 0.5 - 0.08
	for x in [-edge_x, edge_x]:
		var edge := MeshInstance3D.new()
		var eb := BoxMesh.new()
		eb.size = Vector3(0.18, 0.07, segment_length)
		edge.mesh = eb
		edge.position = Vector3(x, y + 0.03, 0.0)
		edge.material_override = mat
		root.add_child(edge)


func _add_glow_strips(root: Node3D, y: float, upper: bool) -> void:
	# Glow under each lane for instant 3-lane read (prompts 3, 12)
	for x in [-2.0, 0.0, 2.0]:
		var strip := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.05, 0.025, segment_length * 0.98)
		strip.mesh = sb
		strip.position = Vector3(x, y + 0.018, 0.0)
		strip.material_override = _mat_glow_line if absf(x) < 0.1 else _mat_lane
		root.add_child(strip)


func _add_upper_rails(root: Node3D) -> void:
	var rail_x: float = road_width * 0.5 - 0.18
	for x in [-rail_x, rail_x]:
		var rail := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.08, 0.4, segment_length)
		rail.mesh = rb
		rail.position = Vector3(x, upper_floor_y + 0.22, 0.0)
		rail.material_override = _mat_rail
		root.add_child(rail)
		# Top light lip
		var lip := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.1, 0.05, segment_length)
		lip.mesh = lb
		lip.position = Vector3(x, upper_floor_y + 0.42, 0.0)
		lip.material_override = _mat_edge_upper
		root.add_child(lip)


func _add_pillars(root: Node3D) -> void:
	# Solid train-style supports — ties upper path into the street world
	var px: float = road_width * 0.4
	for side in [-1.0, 1.0]:
		for k in range(3):
			var pillar := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.32, upper_floor_y - 0.05, 0.45)
			pillar.mesh = pb
			pillar.position = Vector3(
				side * px,
				upper_floor_y * 0.5,
				-segment_length * 0.35 + k * (segment_length * 0.32)
			)
			pillar.material_override = _mat_pillar
			root.add_child(pillar)
			var brace := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.18, 0.14, 1.1)
			brace.mesh = bb
			brace.position = Vector3(side * (px - 0.15), upper_floor_y * 0.55, pillar.position.z)
			brace.material_override = _mat_pillar
			root.add_child(brace)


func _add_ramp_scaffolding(root: Node3D) -> void:
	# Visual incline suggestion under upper deck (reads as continuous track structure)
	for side in [-1.0, 1.0]:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.2, 0.18, segment_length * 0.9)
		beam.mesh = bm
		beam.position = Vector3(side * (road_width * 0.48), upper_floor_y * 0.35, 0.0)
		beam.material_override = _mat_rail
		root.add_child(beam)


func _add_side_props(root: Node3D) -> void:
	match _theme_id:
		"tunnel":
			for side in [-1.0, 1.0]:
				var wall := MeshInstance3D.new()
				var wb := BoxMesh.new()
				wb.size = Vector3(1.4, 7.0, segment_length * 0.96)
				wall.mesh = wb
				wall.position = Vector3(side * (road_width * 0.5 + 2.4), 3.2, 0.0)
				wall.material_override = _mat_building
				root.add_child(wall)
				# Extra neon strip for readability
				var strip := MeshInstance3D.new()
				var sb2 := BoxMesh.new()
				sb2.size = Vector3(0.1, 0.25, segment_length * 0.85)
				strip.mesh = sb2
				strip.position = Vector3(side * (road_width * 0.5 + 1.55), 2.0, 0.0)
				strip.material_override = _mat_neon_b
				root.add_child(strip)
				var stripe := MeshInstance3D.new()
				var sb := BoxMesh.new()
				sb.size = Vector3(0.18, 0.45, segment_length * 0.9)
				stripe.mesh = sb
				stripe.position = Vector3(side * (road_width * 0.5 + 1.65), 1.3, 0.0)
				stripe.material_override = _mat_neon_a
				root.add_child(stripe)
				# Ceiling pipes
				var pipe := MeshInstance3D.new()
				var pb := CylinderMesh.new()
				pb.top_radius = 0.18
				pb.bottom_radius = 0.18
				pb.height = segment_length * 0.9
				pb.radial_segments = 8
				pipe.mesh = pb
				pipe.rotation_degrees = Vector3(0, 0, 90)
				pipe.position = Vector3(side * 3.5, 6.2, 0.0)
				pipe.material_override = _mat_pillar
				root.add_child(pipe)
		"cyber":
			for side in [-1.0, 1.0]:
				for k in range(3):
					var h: float = 5.0 + float(k) * 2.2
					var spire := MeshInstance3D.new()
					var sb := BoxMesh.new()
					sb.size = Vector3(0.7, h, 0.7)
					spire.mesh = sb
					spire.position = Vector3(
						side * (road_width * 0.5 + 4.2 + float(k) * 0.8),
						h * 0.5,
						-segment_length * 0.35 + k * 6.0
					)
					spire.material_override = _mat_building
					root.add_child(spire)
					var neon := MeshInstance3D.new()
					var nb := BoxMesh.new()
					nb.size = Vector3(0.12, h * 0.85, 0.12)
					neon.mesh = nb
					neon.position = spire.position + Vector3(side * 0.45, 0.0, 0.0)
					neon.material_override = _mat_neon_a if k % 2 == 0 else _mat_neon_b
					root.add_child(neon)
		_:
			# Dense neon city packed close to road (no empty blue void)
			for side in [-1.0, 1.0]:
				var bx: float = side * (road_width * 0.5 + 3.4)
				for k in range(4):
					var h: float = 5.5 + float((k * 5 + int(side + 2)) % 6) * 1.6
					var building := MeshInstance3D.new()
					var bb := BoxMesh.new()
					bb.size = Vector3(2.6, h, 4.2)
					building.mesh = bb
					building.position = Vector3(bx + side * 0.9, h * 0.5, -segment_length * 0.42 + k * (segment_length * 0.24))
					building.material_override = _mat_building
					root.add_child(building)
					var neon := MeshInstance3D.new()
					var nb := BoxMesh.new()
					nb.size = Vector3(0.18, h * 0.85, 0.18)
					neon.mesh = nb
					neon.position = Vector3(bx + side * 0.15, h * 0.5, building.position.z)
					neon.material_override = _mat_neon_a if k % 2 == 0 else _mat_neon_b
					root.add_child(neon)
					var sign := MeshInstance3D.new()
					var snb := BoxMesh.new()
					snb.size = Vector3(0.14, 0.55, 2.2)
					sign.mesh = snb
					sign.position = Vector3(bx + side * 0.05, h * 0.55, building.position.z)
					sign.material_override = _mat_neon_b if k % 2 == 0 else _mat_neon_a
					root.add_child(sign)
					# Mid-range FPS: skip extra facade + per-window meshes (far wall still fills void).


func _add_far_city_wall(root: Node3D) -> void:
	# Continuous skyline so FOV never shows empty void
	for side in [-1.0, 1.0]:
		var wall := MeshInstance3D.new()
		var wb := BoxMesh.new()
		wb.size = Vector3(2.5, 16.0, segment_length * 0.98)
		wall.mesh = wb
		wall.position = Vector3(side * 16.0, 7.5, 0.0)
		wall.material_override = _mat_building
		root.add_child(wall)
		for i in range(3):
			var strip := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(0.2, 10.0, 0.25)
			strip.mesh = sb
			strip.position = Vector3(side * 14.6, 6.0, -segment_length * 0.3 + i * 6.0)
			strip.material_override = _mat_neon_a if i % 2 == 0 else _mat_neon_b
			root.add_child(strip)
		# Light poles / neon arches near road (prompt 106)
		var pole := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.12, 4.5, 0.12)
		pole.mesh = pb
		pole.position = Vector3(side * (road_width * 0.5 + 1.8), 2.25, 0.0)
		pole.material_override = _mat_pillar
		root.add_child(pole)
		var lamp := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.8, 0.12, 0.12)
		lamp.mesh = lb
		lamp.position = Vector3(side * (road_width * 0.5 + 1.4), 4.4, 0.0)
		lamp.material_override = _mat_neon_a if side < 0.0 else _mat_neon_b
		root.add_child(lamp)
