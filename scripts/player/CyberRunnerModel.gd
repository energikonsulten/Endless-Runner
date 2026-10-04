extends Node3D
class_name CyberRunnerModel
## Meshy AI cyber runner — rigged biped with full movement set.
## Instances base mesh once, merges all GLB clips into one AnimationPlayer.

signal animation_finished(state: StringName)

const MODEL_DIR := "res://assets/player/Meshy_AI_cyber_runner_rigged_biped/"

## Friendly state → source GLB file
const CLIP_SOURCES: Dictionary = {
	&"idle": "Meshy_AI_cyber_runner_rigged_biped_Animation_Idle_12_withSkin.glb",
	&"walk": "Meshy_AI_cyber_runner_rigged_biped_Animation_Walking_withSkin.glb",
	&"run": "Meshy_AI_cyber_runner_rigged_biped_Animation_Running_withSkin.glb",
	&"run_fast": "Meshy_AI_cyber_runner_rigged_biped_Animation_RunFast_withSkin.glb",
	&"jump": "Meshy_AI_cyber_runner_rigged_biped_Animation_Jump_Over_Obstacle_withSkin.glb",
	&"roll": "Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Jump_and_Roll_withSkin.glb",
	&"turn_left": "Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Turn_Left_withSkin.glb",
	&"turn_right": "Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Turn_Right_withSkin.glb",
	&"death": "Meshy_AI_cyber_runner_rigged_biped_Animation_Knock_Down_1_withSkin.glb",
	&"stumble": "Meshy_AI_cyber_runner_rigged_biped_Animation_Stumble_Walk_withSkin.glb",
	&"skill": "Meshy_AI_cyber_runner_rigged_biped_Animation_Skill_01_withSkin.glb",
}

const LOOP_STATES: Array[StringName] = [&"idle", &"walk", &"run", &"run_fast"]
const SHARED_ALBEDO: Texture2D = preload("res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Running_withSkin_texture_0.png")

## Pristine clip copies filled by the loading-screen warmup. Merge duplicates these.
static var _anim_cache: Dictionary = {}

## Load these first so the run can start without waiting for every Meshy GLB (~25–35 MB each).
const CORE_CLIPS: Array[StringName] = [&"run", &"jump", &"roll", &"death"]
## Loaded one-per-frame after build so first-frame hitches less.
const DEFER_CLIPS: Array[StringName] = [
	&"run_fast", &"turn_left", &"turn_right", &"idle", &"walk", &"stumble", &"skill",
]

## World-height target (meters). Source bind pose is ~1.7m with Armature scale fixed to 1.
@export var target_height: float = 1.55
## Face run direction (-Z). Meshy/Unity often faces +Z → 180° yaw.
@export var yaw_degrees: float = 180.0
@export var blend_seconds: float = 0.1
@export var emission_boost: float = 1.0

var _root: Node3D = null
var _ap: AnimationPlayer = null
var _armature: Node3D = null
var _mesh: MeshInstance3D = null
var _library: AnimationLibrary = null
var _current: StringName = &""
var _locked: bool = false ## one-shots that shouldn't be interrupted (death)
var _base_scale: float = 1.0
var _ready_built: bool = false
var _base_emission: float = 0.5
var _speed_emit: float = 0.0
var _defer_i: int = 0


func is_ready_model() -> bool:
	return _ready_built and _ap != null


func get_current_state() -> StringName:
	return _current


func build() -> bool:
	if _ready_built:
		return true
	var base_path: String = MODEL_DIR + str(CLIP_SOURCES[&"run"])
	if not ResourceLoader.exists(base_path):
		push_error("[CyberRunnerModel] missing base: ", base_path)
		return false
	var packed: PackedScene = load(base_path) as PackedScene
	if packed == null:
		return false
	_root = packed.instantiate() as Node3D
	if _root == null:
		return false
	_root.name = "CyberRunner"
	add_child(_root)

	_armature = _root.get_node_or_null("Armature") as Node3D
	# CRITICAL: keep imported Armature scale (usually 0.01 = cm→m).
	# Skeleton rest is in cm (Hips.y ≈ 100). Forcing scale to 1.0 makes the
	# character ~100× too tall and off-screen.
	if _armature and _armature.scale.is_equal_approx(Vector3.ONE):
		# Some reimports drop unit scale — restore Meshy/cm convention
		_armature.scale = Vector3(0.01, 0.01, 0.01)

	_mesh = _find_mesh(_root)
	_ap = _root.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if _ap == null:
		push_error("[CyberRunnerModel] no AnimationPlayer")
		return false

	_library = AnimationLibrary.new()
	_ap.add_animation_library("cyber", _library)
	# Core only at spawn — rest of Meshy packs load over following frames
	_merge_clips(CORE_CLIPS)
	_configure_loops()
	# Remove lateral/forward root motion so gameplay owns lanes & depth
	_strip_root_motion_from_library()

	# World height with default import: ~1.7 m (armature 0.01 × skeleton cm).
	# Do NOT use mesh AABB alone — it ignores armature unit scale.
	var natural_height_m: float = _estimate_natural_height_m()
	_base_scale = target_height / maxf(natural_height_m, 0.1)
	_root.scale = Vector3.ONE * _base_scale
	_root.rotation_degrees = Vector3(0.0, yaw_degrees, 0.0)
	_root.position = Vector3.ZERO

	if not _ap.animation_finished.is_connected(_on_ap_finished):
		_ap.animation_finished.connect(_on_ap_finished)

	_apply_premium_materials()
	# Plant feet on ground (Y=0 of player) — Meshy bind often sits slightly low
	_align_feet_to_ground()
	_ready_built = true
	_defer_i = 0
	# Clips are decoded on the loading screen. Merge still waits until play()
	# asks, but that path copies a cached Animation and does not instantiate.
	set_process(false)
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p(
			"[CyberRunnerModel] ready (core clips) target_h=", "%.2f" % target_height,
			" natural_h=", "%.2f" % natural_height_m,
			" root_scale=", "%.3f" % _base_scale,
			" arm_scale=", _armature.scale if _armature else Vector3.ONE,
			" y_off=", _root.position.y if _root else 0.0,
			" clips=", _library.get_animation_list()
		)
	return true


## Height in meters with imported armature scale (before our root_scale).
func _estimate_natural_height_m() -> float:
	var arm_s: float = 1.0
	if _armature:
		arm_s = absf(_armature.scale.y)
		if arm_s < 0.0001:
			arm_s = 1.0
	# Prefer skeleton: Hips rest Y is ~100 cm on Meshy bipeds
	var sk := _find_skeleton(_root)
	if sk and sk.get_bone_count() > 0:
		var hips_i: int = sk.find_bone("Hips")
		if hips_i < 0:
			hips_i = 0
		var hips_y: float = absf(sk.get_bone_rest(hips_i).origin.y)
		# Full height ≈ hips × 1.7 (hips ~59% of height)
		if hips_y > 1.0:
			var approx: float = (hips_y * 1.7) * arm_s
			if approx > 0.3 and approx < 3.5:
				return approx
	# Fallback: mesh AABB × armature unit scale
	if _mesh:
		var mh: float = _mesh.get_aabb().size.y * arm_s
		# If AABB looks like meters already while armature is 0.01, don't double-shrink
		if arm_s < 0.05 and mh < 0.1:
			# AABB is in skeleton cm-space already scaled? use 1.7m default
			return 1.7
		if mh > 0.3:
			return mh
	return 1.7


## QA only: leg bones in model space (x = sideways, y = up, z = depth) for pose checks.
## sep_* = left minus right; a sign flip against the run cycle means the legs cross.
func debug_legs() -> String:
	var sk := _find_skeleton(_root)
	if sk == null:
		return ""
	var p: Dictionary = {}
	for bn in ["Hips", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]:
		var bi: int = sk.find_bone(bn)
		if bi < 0:
			return "missing_bone_" + bn
		p[bn] = to_local((sk.global_transform * sk.get_bone_global_pose(bi)).origin)
	var cur: String = String(_current)
	var pos: float = _ap.current_animation_position if _ap else 0.0
	return "anim=%s t=%.2f spd=%.2f hips_y=%.2f sep_thigh=%.2f sep_knee=%.2f sep_foot=%.2f foot_y=%.2f/%.2f foot_z=%.2f/%.2f" % [
		cur, pos, _ap.speed_scale if _ap else 0.0, p["Hips"].y,
		p["LeftUpLeg"].x - p["RightUpLeg"].x, p["LeftLeg"].x - p["RightLeg"].x, p["LeftFoot"].x - p["RightFoot"].x,
		p["LeftFoot"].y, p["RightFoot"].y, p["LeftFoot"].z, p["RightFoot"].z]


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f := _find_skeleton(c)
		if f:
			return f
	return null


func play(state: StringName, force: bool = false, custom_speed: float = 1.0) -> void:
	if not is_ready_model():
		return
	if _locked and state != &"death" and not force:
		return
	# Already on this loop state — only update speed (no restart = no twitch)
	if state == _current and not force and LOOP_STATES.has(state):
		if _ap:
			_ap.speed_scale = custom_speed
			# Ensure looping anim didn't stop
			var key0 := "cyber/%s" % String(state)
			if not _ap.is_playing() and _ap.has_animation(key0):
				_ap.play(key0)
		return
	var key := "cyber/%s" % String(state)
	if not _ap.has_animation(key):
		# Lazy-load missing clip once (e.g. walk/run_fast) without blocking every frame
		if CLIP_SOURCES.has(state) and _library and not _library.has_animation(state):
			_merge_clips([state])
			if state in LOOP_STATES and _library.has_animation(state):
				var al: Animation = _library.get_animation(state)
				if al:
					al.loop_mode = Animation.LOOP_LINEAR
			_strip_root_motion_anim(state)
		if not _ap.has_animation(key):
			return
	_current = state
	_locked = (state == &"death")
	_ap.speed_scale = custom_speed
	# Force loop mode every time we start a loop locomotion clip
	if LOOP_STATES.has(state) and _library and _library.has_animation(state):
		var anim_res: Animation = _library.get_animation(state)
		if anim_res:
			anim_res.loop_mode = Animation.LOOP_LINEAR
	var blend: float = blend_seconds
	if state == &"jump" or state == &"roll":
		blend = 0.05
	elif state == &"death":
		blend = 0.04
	elif LOOP_STATES.has(state):
		blend = 0.08
	if blend > 0.0 and _ap.is_playing():
		_ap.play(key, blend)
	else:
		_ap.play(key)


## Fit a one-shot into duration (full clip from start).
func play_timed(state: StringName, duration: float, force: bool = false) -> void:
	if not is_ready_model():
		return
	var key := "cyber/%s" % String(state)
	if not _ap.has_animation(key):
		return
	var anim: Animation = _ap.get_animation(key)
	var len: float = maxf(anim.length, 0.05)
	var spd: float = len / maxf(duration, 0.05)
	play(state, force, clampf(spd, 0.5, 4.0))


## Jump: finish vault before landing — compress full useful range into air time.
func play_jump_action(air_time: float = 0.75) -> void:
	if not is_ready_model():
		return
	var key := "cyber/jump"
	if not _ap.has_animation(key):
		return
	var anim: Animation = _ap.get_animation(key)
	var len: float = maxf(anim.length, 0.05)
	# Use most of the vault (through mid-air) so it finishes before feet land
	var use_len: float = minf(len * 0.85, len)
	var spd: float = use_len / maxf(air_time * 0.92, 0.28)
	_current = &"jump"
	_locked = false
	_ap.speed_scale = clampf(spd, 1.0, 3.5)
	_ap.play(key, 0.04)
	_ap.seek(0.0, true)


## Fast-fall pose: the crouch/tuck frame of the roll clip (feet together, knees bent,
## no cross-over), frozen while diving. The jump clip's early frames (0.1-0.3 s) swap
## the feet across the body, so freezing that frame made the legs look crossed.
const FAST_FALL_TUCK_FRAC := 0.56 ## 1.95 s of the 3.47 s Run_Jump_and_Roll clip

func hold_jump_pose() -> void:
	if not is_ready_model() or _ap == null:
		return
	var key := "cyber/roll"
	if not _ap.has_animation(key):
		return
	_current = &"jump"
	_locked = false
	var anim: Animation = _ap.get_animation(key)
	var len: float = maxf(anim.length, 0.05)
	_ap.play(key, 0.0)
	_ap.seek(len * FAST_FALL_TUCK_FRAC, true)
	_ap.speed_scale = 0.0 # freeze pose while diving


## Roll/duck: Run_Jump_and_Roll is a long combo — seek to the slide portion.
func play_roll_action(duration: float = 0.6) -> void:
	if not is_ready_model():
		return
	var key := "cyber/roll"
	if not _ap.has_animation(key):
		play_timed(&"roll", duration, true)
		return
	var anim: Animation = _ap.get_animation(key)
	var len: float = maxf(anim.length, 0.05)
	var start_t: float = 0.0
	if len > 1.2:
		start_t = len * 0.48
	var remain: float = maxf(len - start_t, 0.25)
	var spd: float = remain / maxf(duration, 0.35)
	_current = &"roll"
	_locked = false
	_ap.speed_scale = clampf(spd, 0.7, 2.8)
	_ap.play(key, 0.04)
	_ap.seek(start_t, true)


## Death at natural pace; returns clip length in seconds (for UI delay).
func play_death_action() -> float:
	if not is_ready_model():
		return 0.8
	var key := "cyber/death"
	if not _ap.has_animation(key):
		play(&"death", true, 1.0)
		return 0.8
	# Freeze XZ root motion but keep vertical collapse so body falls onto the road
	_strip_root_motion_death_keep_fall()
	var anim: Animation = _ap.get_animation(key)
	var len: float = maxf(anim.length, 0.5)
	_current = &"death"
	_locked = true
	_ap.speed_scale = 1.0
	_ap.play(key, 0.03)
	_ap.seek(0.0, true)
	if _root:
		_root.position.x = 0.0
		_root.position.z = 0.0
	return len


## Death-only strip: lock lateral slide, allow hips Y to drop toward ground.
func _strip_root_motion_death_keep_fall() -> void:
	if _library == null or not _library.has_animation(&"death"):
		return
	var anim: Animation = _library.get_animation(&"death")
	if anim == null:
		return
	for ti in anim.get_track_count():
		var path := String(anim.track_get_path(ti))
		var ttype := anim.track_get_type(ti)
		var is_hips := path.contains("Hips") or path.ends_with(":Hips")
		var is_root := path.contains("Armature") and not path.contains("Skeleton")
		if not (is_hips or is_root):
			continue
		if ttype == Animation.TYPE_POSITION_3D:
			if anim.track_get_key_count(ti) < 1:
				continue
			var base: Vector3 = anim.track_get_key_value(ti, 0)
			var min_y: float = base.y
			for ki in anim.track_get_key_count(ti):
				var v: Vector3 = anim.track_get_key_value(ti, ki)
				min_y = minf(min_y, v.y)
			# Scale fall so body ends near ground without going under
			var fall_span: float = maxf(base.y - min_y, 0.001)
			var target_drop: float = minf(fall_span, absf(base.y) * 0.85 + 0.15)
			for ki in anim.track_get_key_count(ti):
				var v2: Vector3 = anim.track_get_key_value(ti, ki)
				var t: float = clampf((base.y - v2.y) / fall_span, 0.0, 1.0)
				var new_y: float = base.y - t * target_drop
				anim.track_set_key_value(ti, ki, Vector3(base.x, new_y, base.z))
		elif ttype == Animation.TYPE_VALUE and path.ends_with(":position"):
			if anim.track_get_key_count(ti) < 1:
				continue
			var base_v: Variant = anim.track_get_key_value(ti, 0)
			if base_v is Vector3:
				var base3: Vector3 = base_v
				for ki in anim.track_get_key_count(ti):
					var pv: Variant = anim.track_get_key_value(ti, ki)
					if pv is Vector3:
						var p3: Vector3 = pv
						anim.track_set_key_value(ti, ki, Vector3(base3.x, p3.y, base3.z))


## Clear death lock and return to run (new run / revive).
func reset_from_death() -> void:
	_locked = false
	_current = &""
	if not is_ready_model():
		return
	if _ap:
		_ap.speed_scale = 1.0
		_ap.stop()
	if _root:
		_root.position.x = 0.0
		_root.position.z = 0.0
	play(&"run", true, 1.0)


## Stumble only for life-loss — full clip, not tiny speed-up blur.
func play_stumble_action(duration: float = 1.25) -> void:
	if not is_ready_model():
		return
	var key := "cyber/stumble"
	if not _ap.has_animation(key):
		return
	_strip_root_motion_anim(&"stumble")
	var anim: Animation = _ap.get_animation(key)
	var len: float = maxf(anim.length, 0.2)
	# Stretch stumble to fill recovery window (readable, not sped-up blur)
	var use_len: float = minf(len * 0.75, len)
	_current = &"stumble"
	_locked = false
	_ap.speed_scale = clampf(use_len / maxf(duration, 0.5), 0.45, 1.6)
	_ap.play(key, 0.05)
	_ap.seek(0.0, true)


## Freeze hips/root translation so feet don't sink or slide under the road.
func _strip_root_motion_from_library() -> void:
	if _library == null:
		return
	for anim_name in _library.get_animation_list():
		_strip_root_motion_anim(StringName(anim_name))


func _strip_root_motion_anim(anim_name: StringName) -> void:
	if _library == null or not _library.has_animation(anim_name):
		return
	var anim: Animation = _library.get_animation(anim_name)
	if anim == null:
		return
	# Only jump/roll keep vertical bob; death/stumble/run fully frozen (no sink / twitch)
	var allow_y_bob: bool = String(anim_name) in ["jump", "roll"]
	for ti in anim.get_track_count():
		var path := String(anim.track_get_path(ti))
		var ttype := anim.track_get_type(ti)
		var is_hips := path.contains("Hips") or path.ends_with(":Hips")
		var is_root := path.contains("Armature") and not path.contains("Skeleton")
		if ttype == Animation.TYPE_POSITION_3D and (is_hips or is_root):
			if anim.track_get_key_count(ti) < 1:
				continue
			var base: Vector3 = anim.track_get_key_value(ti, 0)
			for ki in anim.track_get_key_count(ti):
				var v: Vector3 = anim.track_get_key_value(ti, ki)
				if allow_y_bob:
					anim.track_set_key_value(ti, ki, Vector3(base.x, v.y, base.z))
				else:
					# Full freeze — prevents sink under road + periodic run twitch
					anim.track_set_key_value(ti, ki, base)
		if ttype == Animation.TYPE_VALUE and path.ends_with(":position"):
			if is_hips or is_root or path.contains("Armature"):
				if anim.track_get_key_count(ti) < 1:
					continue
				var base_v: Variant = anim.track_get_key_value(ti, 0)
				if base_v is Vector3:
					var base3: Vector3 = base_v
					for ki in anim.track_get_key_count(ti):
						var pv: Variant = anim.track_get_key_value(ti, ki)
						if pv is Vector3:
							var p3: Vector3 = pv
							if allow_y_bob:
								anim.track_set_key_value(ti, ki, Vector3(base3.x, p3.y, base3.z))
							else:
								anim.track_set_key_value(ti, ki, base3)


func _align_feet_to_ground() -> void:
	if _root == null:
		return
	var sk := _find_skeleton(_root)
	if sk == null:
		# Fallback: lift clear of asphalt — Meshy often sits low after unit scale
		_root.position.y = 0.14
		return
	# Apply a neutral run pose so feet settle
	if _ap and _ap.has_animation("cyber/run"):
		_ap.play("cyber/run")
		_ap.seek(0.0, true)
	sk.force_update_all_bone_transforms()
	var min_y := 999.0
	for bone_name in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase", "LeftLeg", "RightLeg"]:
		var bi: int = sk.find_bone(bone_name)
		if bi < 0:
			continue
		var bone_g: Transform3D = sk.global_transform * sk.get_bone_global_pose(bi)
		# Relative to this CyberRunnerModel node
		var local_y: float = to_local(bone_g.origin).y
		min_y = minf(min_y, local_y)
	if min_y < 900.0:
		# Plant soles clearly above road surface (Meshy feet often clip asphalt)
		_root.position.y = -min_y + 0.14
	else:
		_root.position.y = 0.16
	# Spawn in run pose so silhouette is readable immediately
	if _ap and _ap.has_animation("cyber/run"):
		_ap.play("cyber/run")
		_ap.seek(0.05, true)


func set_run_speed_scale(world_speed: float) -> void:
	if _ap == null:
		return
	# Natural run clip ~0.67s; faster world → faster legs (capped for weight)
	var base: float = 12.0
	var t: float = clampf(world_speed / base, 0.75, 1.85)
	if _current == &"run" or _current == &"run_fast" or _current == &"walk":
		_ap.speed_scale = t
	# Do not unfreeze jump here — fast-fall holds speed_scale at 0 until land/locomotion
	# Emission reacts to speed
	_speed_emit = clampf((world_speed - 12.0) / 16.0, 0.0, 1.0)
	_update_speed_emission()


func set_speed_emission(amount: float) -> void:
	_speed_emit = clampf(amount, 0.0, 1.0)
	_update_speed_emission()


## Street ~0.4 · UG ~0.9 — visor/accents only, body stays silver.
func set_emission_boost(amount: float) -> void:
	var v: float = maxf(amount, 0.1)
	if is_equal_approx(emission_boost, v):
		return
	emission_boost = v
	_update_speed_emission()


func apply_skin_tint(accent: Color, shell: Color) -> void:
	# Soft albedo shift only — do not flood the body with accent (visor stays cyan).
	if _mesh == null:
		return
	var mat: Material = _mesh.get_active_material(0)
	if mat == null and _mesh.mesh and _mesh.mesh.get_surface_count() > 0:
		mat = _mesh.mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		sm.albedo_texture = SHARED_ALBEDO
		sm.albedo_color = sm.albedo_color.lerp(shell, 0.28)
		sm.metallic = clampf(sm.metallic + 0.22, 0.0, 1.0)
		sm.roughness = clampf(sm.roughness * 0.9, 0.18, 0.7)
		sm.emission_enabled = true
		# Dim silver body glow — accent is a whisper only (visor stays the neon)
		sm.emission = Color(0.72, 0.78, 0.86).lerp(shell, 0.35).lerp(accent, 0.1)
		_base_emission = 0.18
		sm.emission_energy_multiplier = (_base_emission + _speed_emit * 0.25) * emission_boost
		_mesh.material_override = sm
	elif mat != null:
		_mesh.material_override = mat.duplicate()


func _apply_premium_materials() -> void:
	if _mesh == null:
		return
	# Silver / light-metal body — no full-mesh cyan emission
	var mat: Material = _mesh.get_active_material(0)
	if mat == null and _mesh.mesh and _mesh.mesh.get_surface_count() > 0:
		mat = _mesh.mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		sm.albedo_color = sm.albedo_color.lerp(Color(0.82, 0.86, 0.92), 0.35)
		sm.metallic = maxf(sm.metallic, 0.62)
		sm.roughness = minf(sm.roughness, 0.38)
		sm.emission_enabled = true
		sm.emission = Color(0.7, 0.76, 0.84)
		_base_emission = 0.16
		sm.emission_energy_multiplier = _base_emission * emission_boost
		sm.albedo_texture = SHARED_ALBEDO
		sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_mesh.material_override = sm
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_mesh.visibility_range_end = 0.0
	_mesh.visible = true
	if _root:
		_root.visible = true


func _update_speed_emission() -> void:
	if _mesh == null:
		return
	var mat := _mesh.material_override as StandardMaterial3D
	if mat == null:
		return
	mat.emission_enabled = true
	mat.emission_energy_multiplier = (_base_emission + _speed_emit * 0.28) * emission_boost


func set_visible_model(v: bool) -> void:
	if _root:
		_root.visible = v


# ---------------------------------------------------------------------------
# Internals
# ---------------------------------------------------------------------------

func _merge_all_clips() -> void:
	var all: Array[StringName] = []
	for k in CLIP_SOURCES.keys():
		all.append(k as StringName)
	_merge_clips(all)


## Instance one clip for shader warmup and keep a pristine Animation copy.
static func warm_clip_instance(state: StringName) -> Node:
	if not CLIP_SOURCES.has(state):
		return null
	var path := MODEL_DIR + str(CLIP_SOURCES[state])
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	if not _anim_cache.has(state):
		var anim := _extract_clip_anim(inst)
		if anim != null:
			_anim_cache[state] = anim
	_flag_warmup_shader(inst)
	return inst


## Match the run material feature flags so the visible shader compiles off-screen.
static func _flag_warmup_shader(inst: Node) -> void:
	var mi := _first_mesh(inst)
	if mi == null:
		return
	var mat: Material = mi.get_active_material(0)
	if mat == null and mi.mesh and mi.mesh.get_surface_count() > 0:
		mat = mi.mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		sm.albedo_texture = SHARED_ALBEDO
		sm.emission_enabled = true
		sm.metallic = maxf(sm.metallic, 0.62)
		sm.roughness = minf(sm.roughness, 0.38)
		mi.material_override = sm


static func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n as MeshInstance3D
	for c in n.get_children():
		var found := _first_mesh(c)
		if found:
			return found
	return null


static func _extract_clip_anim(inst: Node) -> Animation:
	var sap := inst.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if sap == null:
		return null
	var list := sap.get_animation_list()
	if list.is_empty():
		return null
	var pick := list[0]
	for n in list:
		if String(n).contains("baselayer") or String(n).contains("|"):
			pick = n
			break
	var src := sap.get_animation(pick)
	if src == null:
		return null
	return src.duplicate(true) as Animation


func _merge_clips(states: Array) -> void:
	for state_v in states:
		var state: StringName = state_v as StringName
		if _library and _library.has_animation(state):
			continue
		var cached: Animation = _anim_cache.get(state) as Animation
		if cached != null:
			_library.add_animation(state, cached.duplicate(true) as Animation)
			continue
		if not CLIP_SOURCES.has(state):
			continue
		var file: String = str(CLIP_SOURCES[state])
		var path: String = MODEL_DIR + file
		if not ResourceLoader.exists(path):
			Log.w("[CyberRunnerModel] skip missing ", path)
			continue
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			continue
		var inst: Node = packed.instantiate()
		var anim := _extract_clip_anim(inst)
		inst.queue_free()
		if anim == null:
			continue
		_anim_cache[state] = anim
		_library.add_animation(state, anim.duplicate(true) as Animation)


func _configure_loops() -> void:
	for state in LOOP_STATES:
		if not _library.has_animation(state):
			continue
		var a: Animation = _library.get_animation(state)
		a.loop_mode = Animation.LOOP_LINEAR


func _on_ap_finished(anim_name: StringName) -> void:
	# anim_name may be "cyber/jump"
	var short: String = String(anim_name)
	if short.contains("/"):
		short = short.get_slice("/", 1)
	var st := StringName(short)
	if st == &"death":
		# Stay on last frame
		_locked = true
		if _ap:
			_ap.pause()
	animation_finished.emit(st)


func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n as MeshInstance3D
	for c in n.get_children():
		var f := _find_mesh(c)
		if f:
			return f
	return null
