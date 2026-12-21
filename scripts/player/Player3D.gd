extends CharacterBody3D
class_name Player3D
## Stylized 3D runner — lanes, jump, roll, skins, trail, camera juice.
## Main character: Meshy AI cyber runner (rigged biped) when use_cyber_runner is on.

const CyberRunnerModelScript = preload("res://scripts/player/CyberRunnerModel.gd")

signal died
## Fired when death starts (for pausing world while death anim plays)
signal dying
signal coin_collected(amount: int)
signal shield_hit
signal extra_life_used(remaining: int)
signal lane_changed(lane: int)
signal jumped
signal rolled

@export var lane: int = 1
@export var lane_positions: Array[float] = [-2.0, 0.0, 2.0]
@export var speed: float = 12.0
@export var jump_force: float = 11.5
@export var gravity: float = 34.0
@export var roll_duration: float = 0.62
@export var lane_change_duration: float = 0.11
## Side input waits this long for a blocked lane to clear, then cancels
@export var lane_input_buffer: float = 0.2
@export var swipe_threshold: float = 48.0
@export var control_scheme: String = "swipe"
@export var trail_speed_threshold: float = 11.0
## Heroic chase cam — character large, clear view ahead (SS-style premium)
@export var camera_base_fov: float = 50.0
@export var camera_max_fov: float = 55.0
@export var camera_distance: float = 6.85
@export var camera_height: float = 3.4
@export var camera_pitch_deg: float = -18.0
@export var visual_scale: float = 1.0
## Use Meshy cyber runner rigged biped as main character
@export var use_cyber_runner: bool = true
@export var cyber_target_height: float = 1.55
@export var cyber_yaw_degrees: float = 180.0
## Switch to sprint clip above this world speed
@export var run_fast_speed_threshold: float = 16.0
## Ground Y. 0 street · 1 truck · 2 sky glass · -1 underground
@export var floor_y_lower: float = 0.0
@export var floor_y_underground: float = -8.5
@export var floor_y_sky: float = 4.2
@export var platform_height_threshold: float = 0.75
@export var sky_height_threshold: float = 3.4
@export var coyote_time: float = 0.14
@export var jump_buffer_time: float = 0.14
## 1 = snappy; keep ≤1 to avoid overshoot feel
@export var lane_change_smooth: float = 1.0

## 0 = street, 1 = train/platform top, 2 = sky glass road, -1 = underground
var floor_level: int = 0
signal floor_changed(level: int)
signal ramp_used
signal hole_fallen
signal underground_entered
signal underground_exited
signal sky_entered

var is_jumping: bool = false
var is_rolling: bool = false
var is_dead: bool = false
var controls_locked: bool = false
## Hold S / swipe down mid-air for a hard dive
var _fast_falling: bool = false
var has_shield: bool = false
var extra_lives: int = 0
const MAX_EXTRA_LIVES: int = 1
var is_invulnerable: bool = false
## CLI/debug only (--qa / --god). Hits skip kill without invuln blink.
var qa_god: bool = false
## With --qa-scan, god mode still runs the lane-block obstacle scan.
var qa_scan: bool = false
var current_skin_id: String = "default"
## Kept for API compat (no more dual-floor tween world)
var is_changing_floor: bool = false
var floor_transition_kind: String = "none"
var ramp_fov_kick: float = 0.0
## Portal transit only — local Y dip/lift. Never pitch (no ug_lift jump tilt).
var _portal_cam_dip: float = 0.0
var _portal_fov: float = 0.0
var _body_lean_z: float = 0.0
var _visor_pulse: float = 0.0
var _cam_push: float = 0.0
var _ready_pose_t: float = 0.0

## External juice (set by Game3D)
var camera_shake: float = 0.0
var camera_shake_decay: float = 8.0

var _swipe_start: Vector2 = Vector2.ZERO
var _is_swiping: bool = false
var _lane_x: float = 0.0
var _lane_tween: Tween
## Enter/exit UG Y tween — kill on reset so continue cannot finish a drop/surface mid-street
var _floor_tween: Tween
## Pending side input while target lane is blocked (−1 / 0 / +1)
var _lane_buf_dir: int = 0
var _lane_buf_t: float = 0.0
## Lane we left when a change started (for side-hit bounce-back)
var _lane_origin: int = 1
var _lane_changing: bool = false
var _roll_timer: SceneTreeTimer
var _invuln_timer: float = 0.0
var _standing_col_height: float = 1.15
var _standing_col_radius: float = 0.38
var _anim_t: float = 0.0
var _cam_x: float = 0.0
var _cam_y: float = 3.4
var _cam_tilt: float = 0.0
var _floor_y: float = 0.0 ## street reference only
var _jump_t: float = 0.0
var _roll_t: float = 0.0
var _coyote: float = 0.0
var _jump_buf: float = 0.0
var _body_color: Color = Color(0.12, 0.14, 0.2)
var _accent_color: Color = Color(0.15, 0.95, 1.0)
var _shell_color: Color = Color(0.12, 0.14, 0.2)
var _skin_color: Color = Color(0.96, 0.78, 0.68)

## Meshy cyber runner visual (optional main character)
var _cyber: Node = null # CyberRunnerModel
var _use_model: bool = false
var _turn_t: float = 0.0
var _turn_dir: int = 0
var _one_shot_t: float = 0.0 ## stumble / skill lockout
var _one_shot_kind: StringName = &""

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _camera: Camera3D = $Camera3D
@onready var _visual: Node3D = $Visual
@onready var _mesh: MeshInstance3D = $Visual/BodyMesh
@onready var _head_mesh: MeshInstance3D = $Visual/HeadMesh
@onready var _leg_l: MeshInstance3D = $Visual/LegL
@onready var _leg_r: MeshInstance3D = $Visual/LegR
@onready var _arm_l: MeshInstance3D = $Visual/ArmL
@onready var _arm_r: MeshInstance3D = $Visual/ArmR
@onready var _visor: MeshInstance3D = $Visual/Visor
@onready var _stripe: MeshInstance3D = $Visual/ChestStripe
@onready var _shield_bubble: MeshInstance3D = $Visual/ShieldBubble
@onready var _trail: GPUParticles3D = $SpeedTrail
@onready var _eye_l: MeshInstance3D = get_node_or_null("Visual/EyeL") as MeshInstance3D
@onready var _eye_r: MeshInstance3D = get_node_or_null("Visual/EyeR") as MeshInstance3D
@onready var _leg_l_light: MeshInstance3D = get_node_or_null("Visual/LegLLight") as MeshInstance3D
@onready var _leg_r_light: MeshInstance3D = get_node_or_null("Visual/LegRLight") as MeshInstance3D
@onready var _leg_l_shin: MeshInstance3D = get_node_or_null("Visual/LegLShin") as MeshInstance3D
@onready var _leg_r_shin: MeshInstance3D = get_node_or_null("Visual/LegRShin") as MeshInstance3D


func _ready() -> void:
	add_to_group("player")
	collision_layer = 1
	# 4 = street/ug/trucks · 16 = sky glass (one-way via _update_sky_collision_mask)
	collision_mask = 4
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(50.0)

	lane = clampi(lane, 0, lane_positions.size() - 1)
	_lane_x = lane_positions[lane]
	floor_level = 0
	_floor_y = floor_y_lower
	global_position = Vector3(_lane_x, 0.12, 0.0)
	velocity = Vector3.ZERO

	if _collision and _collision.shape is CapsuleShape3D:
		var cap := _collision.shape as CapsuleShape3D
		_standing_col_height = cap.height
		_standing_col_radius = cap.radius

	if _visual:
		_visual.scale = Vector3.ONE * visual_scale
	if _camera:
		_camera.current = true
		_camera.fov = camera_base_fov
		# Behind player (+Z), look toward -Z (run direction)
		_camera.position = Vector3(0.0, camera_height, camera_distance)
		_camera.rotation_degrees = Vector3(camera_pitch_deg, 0.0, 0.0)
		_cam_y = camera_height
	if _shield_bubble:
		_shield_bubble.visible = false
	if _trail:
		_trail.emitting = false
		_trail.visible = false
	_ensure_contact_shadow()
	_ensure_ug_shadow_blob()

	_setup_cyber_runner()
	if not _use_model:
		_ensure_antenna()

	apply_skin(current_skin_id)
	# Visible immediately — short idle then run (no long invisible pose)
	if _visual:
		_visual.visible = true
	_ready_pose_t = 0.25 if _use_model else 0.2
	_set_visual_run()
	if _use_model and _cyber:
		_cyber.call("play", &"run")
	_cam_push = 1.0
	_coyote = coyote_time
	# Ensure street start (slightly elevated so soles clear road mesh)
	floor_level = 0
	global_position.y = 0.12
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Player3D] ready model=", _use_model, " scale=", visual_scale, " cam_z=", camera_distance)
	_drop_dual_material_overrides(self)


## Godot 4.7 logs four "material is null" lines on free if both overrides are set.
func _drop_dual_material_overrides(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.material_override != null and mi.mesh:
			for i in mi.mesh.get_surface_count():
				if mi.get_surface_override_material(i) != null:
					mi.set_surface_override_material(i, null)
	for c in n.get_children():
		_drop_dual_material_overrides(c)


func _setup_cyber_runner() -> void:
	_use_model = false
	_cyber = null
	if not use_cyber_runner or _visual == null:
		return
	var model: Node = CyberRunnerModelScript.new()
	model.name = "CyberRunnerModel"
	if "target_height" in model:
		model.set("target_height", cyber_target_height)
	if "yaw_degrees" in model:
		model.set("yaw_degrees", cyber_yaw_degrees)
	if "emission_boost" in model:
		model.set("emission_boost", 0.4)
	_visual.add_child(model)
	if not bool(model.call("build")):
		model.queue_free()
		Log.w("[Player3D] cyber runner failed — fallback procedural")
		return
	_cyber = model
	_use_model = true
	_hide_procedural_meshes()
	# Extra plant so soles clear the neon road mesh
	if _cyber is Node3D:
		(_cyber as Node3D).position.y = 0.04
	# Shield sits around torso of ~1.3m character
	if _shield_bubble:
		_shield_bubble.position = Vector3(0.0, cyber_target_height * 0.55, 0.0)
		_shield_bubble.scale = Vector3(0.95, 1.05, 0.95)
	if _cyber.has_signal("animation_finished") and not _cyber.animation_finished.is_connected(_on_cyber_anim_finished):
		_cyber.animation_finished.connect(_on_cyber_anim_finished)
	# Start in run so character is clearly visible on spawn
	_cyber.call("play", &"run")
	if _visual:
		_visual.visible = true
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Player3D] main character = Meshy cyber runner")


func _hide_procedural_meshes() -> void:
	if _visual == null:
		return
	for child in _visual.get_children():
		if child == _cyber or child == _shield_bubble:
			continue
		if child is MeshInstance3D:
			(child as MeshInstance3D).visible = false
		elif child is Node3D and child.name != "CyberRunnerModel":
			# Hide nested procedural parts but keep structure
			if child.name.begins_with("Antenna") or child is MeshInstance3D:
				(child as Node3D).visible = false


func _on_cyber_anim_finished(state: StringName) -> void:
	if is_dead:
		return
	if state == &"turn_left" or state == &"turn_right":
		_turn_t = 0.0
	if state == &"stumble" or state == &"skill":
		_one_shot_t = 0.0
		_one_shot_kind = &""
	# Jump clip ending mid-air (esp. fast-fall) must NOT snap into run
	if is_jumping or _fast_falling or not is_on_floor():
		if state == &"jump" and _use_model and _cyber and _cyber.has_method("hold_jump_pose"):
			_cyber.call("hold_jump_pose")
		return
	# Return to locomotion if nothing higher priority
	if not is_rolling and _ready_pose_t <= 0.0:
		_play_locomotion()


func _physics_process(delta: float) -> void:
	if is_dead:
		# Stay planted on current floor — death clip must not pull under road / into barrier
		_pin_to_floor()
		velocity = Vector3.ZERO
		return

	_update_invulnerability(delta)
	_anim_t += delta * (1.0 + speed * 0.04)
	_jump_buf = maxf(_jump_buf - delta, 0.0)
	_process_lane_buffer(delta)
	_resolve_side_lane_block()

	# Gravity (+ optional fast-fall dive — physics only, no anim restart)
	if not is_on_floor():
		_coyote = maxf(_coyote - delta, 0.0)
		var g: float = gravity * (0.9 if velocity.y > 0.0 else 1.35)
		if _fast_falling:
			g = gravity * 2.85
		velocity.y -= g * delta
		if _fast_falling and velocity.y > -jump_force * 1.05:
			# Soft clamp once — avoid per-frame teleports that look glitchy
			velocity.y = lerpf(velocity.y, -jump_force * 1.2, 1.0 - exp(-14.0 * delta))
		# Airborne+down: snap onto a jump-boost in this lane instead of diving through it
		if _fast_falling:
			_try_claim_jump_boost(true)
	else:
		_coyote = coyote_time
		var was_fast: bool = _fast_falling
		_fast_falling = false
		# Guard against stale is_on_floor() on the jump takeoff frame before move_and_slide() lifts off.
		if is_jumping and velocity.y <= 0.0:
			is_jumping = false
			_jump_t = 0.0
			# Subtle landing punch — reuse FOV kick + cam push (no extra shake)
			if not is_rolling:
				ramp_fov_kick = maxf(ramp_fov_kick, 1.0)
				_cam_push = maxf(_cam_push, 0.32)
			# Landing squash + recovery (procedural only)
			if not _use_model and _visual and not is_rolling:
				_visual.scale = Vector3(1.15, 0.78, 1.15) * visual_scale
				var land_tw := create_tween()
				land_tw.tween_property(_visual, "scale", Vector3.ONE * visual_scale, 0.12)
			if not is_rolling:
				_set_visual_run()
			if was_fast and _use_model and _cyber and _cyber.has_method("set_run_speed_scale"):
				_cyber.call("set_run_speed_scale", speed)
		if velocity.y < 0.0:
			velocity.y = 0.0

	_update_sky_collision_mask()

	# Buffered jump — always responsive when grounded recently
	if _jump_buf > 0.0 and _can_jump():
		_do_jump()

	velocity.x = 0.0
	velocity.z = 0.0
	_audit_vy_prev = velocity.y
	_launch_flag = false
	move_and_slide()
	if velocity.y > 1.0 and _audit_vy_prev <= 0.5 and not _launch_flag:
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("[JumpAudit] UNEXPLAINED_UP t=%.2f y=%.2f vy_before=%.2f vy_after=%.2f floor=%d" % [Time.get_ticks_msec() / 1000.0, global_position.y, _audit_vy_prev, velocity.y, floor_level])
	# Keep lane X / depth; Y is free physics (street + train tops + underground)
	global_position.x = _lane_x
	global_position.z = 0.0
	# Safety: never fall through the world (allow underground floor)
	var min_y: float = floor_y_underground - 1.2 if floor_level == -1 or is_changing_floor else -0.5
	if global_position.y < min_y:
		if floor_level == -1:
			global_position.y = _standing_y_on_floor(floor_y_underground)
		else:
			global_position.y = _standing_y_on_floor(floor_y_lower)
		velocity.y = 0.0

	_update_floor_level_from_height()

	if is_jumping:
		_jump_t += delta
	if is_rolling:
		_roll_t += delta
	if _turn_t > 0.0:
		_turn_t = maxf(_turn_t - delta, 0.0)
	if _one_shot_t > 0.0:
		_one_shot_t = maxf(_one_shot_t - delta, 0.0)

	_update_run_anim(delta)
	_update_trail()
	_apply_camera_pose(delta)


## QA/debug only (not --perf): one line per upward launch with its cause.
var _launch_flag: bool = false
var _audit_vy_prev: float = 0.0


func _jump_audit(kind: String, note: String = "") -> void:
	_launch_flag = true
	if not OS.is_debug_build() or OS.get_cmdline_user_args().has("--perf"):
		return
	var st := get_stack()
	var chain := ""
	for i in range(2, mini(st.size(), 5)):
		chain += "%s:%d<" % [str(st[i].get("function", "?")), int(st[i].get("line", 0))]
	Log.p("[JumpAudit] %s t=%.2f y=%.2f floor=%d on_floor=%s vy=%.2f jumping=%s %s via=%s" % [kind, Time.get_ticks_msec() / 1000.0, global_position.y, floor_level, str(is_on_floor()), velocity.y, str(is_jumping), note, chain])


func _can_jump() -> bool:
	if is_dead or controls_locked:
		return false
	# Jump may cancel an active roll at any time
	if is_rolling:
		return true
	return is_on_floor() or _coyote > 0.0


var _jump_buf_was: float = 0.0


func _do_jump() -> void:
	_jump_buf_was = _jump_buf
	# Override roll immediately — stand collision + jump anim
	if is_rolling:
		_cancel_roll(false)
	_jump_buf = 0.0
	_coyote = 0.0
	is_jumping = true
	_fast_falling = false
	_jump_t = 0.0
	_turn_t = 0.0
	velocity.y = jump_force
	_jump_audit("JUMP", "buf=%s" % str(_jump_buf_was))
	jumped.emit()
	_audio_play("jump")
	_set_visual_jump()


## End roll early. If restore_run, return to run pose (false when jumping instead).
func _cancel_roll(restore_run: bool = true) -> void:
	if not is_rolling:
		return
	is_rolling = false
	_roll_t = 0.0
	_set_collision_rolling(false)
	# Timer may still fire — _end_roll is a no-op when is_rolling is false
	if restore_run and not is_dead and not is_jumping:
		_set_visual_run()


func _update_floor_level_from_height() -> void:
	if is_changing_floor:
		return
	var prev: int = floor_level
	# Underground is sticky until auto-exit (or y reaches street)
	if floor_level == -1:
		if global_position.y < -0.35:
			return
		if global_position.y >= -0.2:
			floor_level = 0
			_floor_y = floor_y_lower
	elif is_on_floor() and global_position.y >= sky_height_threshold:
		floor_level = 2
		_floor_y = floor_y_sky
	elif global_position.y >= platform_height_threshold and (
		is_on_floor() or (not is_jumping and velocity.y <= 1.0)
	):
		# Train/truck roof. Scrolling FULL floors flicker is_on_floor — still TRAIN.
		floor_level = 1
	elif global_position.y < platform_height_threshold * 0.55 and global_position.y > floor_y_underground + 1.0:
		floor_level = 0
		_floor_y = floor_y_lower
	if floor_level != prev:
		if floor_level == 2:
			sky_entered.emit()
		floor_changed.emit(floor_level)


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or controls_locked:
		return
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		var fake := InputEventScreenTouch.new()
		fake.pressed = mb.pressed
		fake.position = mb.position
		_handle_touch(fake)
	if event.is_pressed() and not event.is_echo() and event is InputEventKey:
		var key := event as InputEventKey
		match key.physical_keycode:
			KEY_A, KEY_LEFT:
				change_lane(-1)
			KEY_D, KEY_RIGHT:
				change_lane(1)
			KEY_W, KEY_UP, KEY_SPACE:
				jump()
			KEY_S, KEY_DOWN:
				if is_jumping or not is_on_floor():
					try_fast_fall()
				else:
					roll()


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_swipe_start = event.position
		_is_swiping = true
	elif _is_swiping:
		_is_swiping = false
		_resolve_swipe(event.position - _swipe_start)


func _resolve_swipe(d: Vector2) -> void:
	if d.length() < swipe_threshold:
		return
	if absf(d.x) > absf(d.y):
		change_lane(1 if d.x > 0.0 else -1)
	elif d.y < 0.0:
		jump() # swipe up = jump
	else:
		# Swipe down: fast-fall if airborne, else roll
		if is_jumping or not is_on_floor():
			try_fast_fall()
		else:
			roll()


func change_lane(direction: int) -> void:
	if is_dead or controls_locked:
		return
	if direction == 0:
		return
	# Lane change allowed while rolling (side dodge during slide)
	var max_lane: int = maxi(lane_positions.size() - 1, 0)
	var target: int = clampi(lane + direction, 0, max_lane)
	if target == lane:
		# Edge of road — drop any pending buffer the other way
		_clear_lane_buffer()
		return
	# Blocked by obstacle in target lane → queue 0.2 s (new input overwrites)
	# qa_god AFK wander must still leave the lane (hits do not kill)
	if _is_lane_blocked(target) and not qa_god:
		_lane_buf_dir = direction
		_lane_buf_t = lane_input_buffer
		return
	_clear_lane_buffer()
	_apply_lane_change(target, direction)


func _apply_lane_change(target: int, direction: int) -> void:
	_lane_origin = lane
	lane = target
	_lane_changing = true
	_tween_to_lane(lane)
	lane_changed.emit(lane)
	# Short lean only — no turn clips (they root-slide and overshoot)
	_cam_tilt = float(direction) * -4.5
	_cam_push = maxf(_cam_push, 0.2)
	_body_lean_z = float(direction) * -0.22
	_turn_dir = direction
	_turn_t = 0.0 # do not lock locomotion on long turn anims
	if _visual and not _use_model:
		_visual.rotation.y = float(direction) * -0.08
	# Keep run cycle playing; lean is visual only
	if _use_model and _cyber and not is_jumping and not is_rolling:
		_play_locomotion()
	_audio_play("lane")


func _clear_lane_buffer() -> void:
	_lane_buf_dir = 0
	_lane_buf_t = 0.0


func _process_lane_buffer(delta: float) -> void:
	if _lane_buf_dir == 0 or _lane_buf_t <= 0.0:
		return
	_lane_buf_t -= delta
	var max_lane: int = maxi(lane_positions.size() - 1, 0)
	var target: int = clampi(lane + _lane_buf_dir, 0, max_lane)
	if target == lane:
		_clear_lane_buffer()
		return
	# Obstacle cleared → fire immediately
	if not _is_lane_blocked(target):
		var d: int = _lane_buf_dir
		_clear_lane_buffer()
		_apply_lane_change(target, d)
		return
	# Window expired → stay on current lane
	if _lane_buf_t <= 0.0:
		_clear_lane_buffer()


## True if target lane has a solid obstacle beside the player right now.
func _is_lane_blocked(target_lane: int) -> bool:
	var pz: float = global_position.z
	for n in Obstacle3D.live_list():
		if not is_instance_valid(n):
			continue
		var obs := n as Node3D
		var window := 1.0
		if obs.has_method("lane_block_z_window"):
			window = float(obs.call("lane_block_z_window"))
		var dz: float = absf(obs.global_position.z - pz)
		if dz > window:
			continue
		if obs.has_method("blocks_lane_entry"):
			if bool(obs.call("blocks_lane_entry", self, target_lane)):
				return true
			continue
		# Fallback without helper
		var ol: int = int(obs.get("lane")) if obs.get("lane") != null else -99
		if ol != target_lane:
			continue
		if dz > 1.0:
			continue
		return true
	return false


## Mid-slide into a blocked lane → snap back (no side-kill).
func _resolve_side_lane_block() -> void:
	if is_dead or (qa_god and not qa_scan):
		return
	# Fully settled on lane center — front hits only
	if not _lane_changing and absf(_lane_x - _lane_center_x(lane)) < 0.08:
		return
	# Only bounce while entering / mid-slide into a blocked target
	if not _is_lane_blocked(lane):
		return
	# If change finished and we're seated, allow normal front collision
	if not _lane_changing and absf(_lane_x - _lane_center_x(lane)) < 0.18:
		return
	_bounce_to_lane(_lane_origin, true)


func _lane_center_x(lane_i: int) -> float:
	if lane_positions.is_empty():
		return 0.0
	return lane_positions[clampi(lane_i, 0, lane_positions.size() - 1)]


func _bounce_to_lane(back_lane: int, rebuffer: bool) -> void:
	var max_lane: int = maxi(lane_positions.size() - 1, 0)
	back_lane = clampi(back_lane, 0, max_lane)
	var tried_dir: int = 0
	if lane != back_lane:
		tried_dir = signi(lane - back_lane)
	elif _turn_dir != 0:
		tried_dir = _turn_dir
	lane = back_lane
	_lane_changing = true
	_tween_to_lane(back_lane)
	lane_changed.emit(lane)
	if rebuffer and tried_dir != 0:
		# Keep the intent: execute right after obstacle if it clears within window
		_lane_buf_dir = tried_dir
		_lane_buf_t = lane_input_buffer


## Obstacle asks: pure side scrape? (don't kill — bounce instead)
func should_ignore_side_hit(obs: Node) -> bool:
	if obs == null or is_dead:
		return false
	var obs_lane: int = int(obs.get("lane")) if obs.get("lane") != null else -1
	if obs_lane < 0:
		return false
	var obs_x: float = (obs as Node3D).global_position.x if obs is Node3D else _lane_center_x(obs_lane)
	var dist_x: float = absf(_lane_x - obs_x)
	# Clearly on this lane center → real front hit
	if dist_x < 0.28 and lane == obs_lane and not _lane_changing:
		return false
	if dist_x < 0.22 and lane == obs_lane and absf(_lane_x - _lane_center_x(lane)) < 0.18:
		return false
	# Mid lane-change / still sliding in from the side
	if _lane_changing or dist_x > 0.28:
		return true
	if lane != obs_lane:
		return true
	return false


func on_side_blocked_by_obstacle(_obs: Node) -> void:
	_bounce_to_lane(_lane_origin, true)


func _tween_to_lane(target_lane: int) -> void:
	var target_x: float = _lane_center_x(target_lane)
	if _lane_tween != null and is_instance_valid(_lane_tween) and _lane_tween.is_running():
		_lane_tween.kill()
	_lane_tween = create_tween()
	# Linear-ish snap: no cubic overshoot past lane center
	_lane_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var dur: float = maxf(lane_change_duration * lane_change_smooth, 0.08)
	_lane_tween.tween_property(self, "_lane_x", target_x, dur)
	_lane_tween.finished.connect(_on_lane_tween_finished, CONNECT_ONE_SHOT)


func _on_lane_tween_finished() -> void:
	_lane_changing = false
	# Snap exactly to lane center
	_lane_x = _lane_center_x(lane)


func jump() -> void:
	# Buffer so W works even slightly early/late vs floor contact
	_jump_buf = jump_buffer_time
	if _can_jump():
		_do_jump()


func roll() -> void:
	if is_dead or is_rolling:
		return
	# Mid-air down is fast-fall, not roll
	if is_jumping or (not is_on_floor() and _coyote <= 0.0):
		if not is_on_floor():
			try_fast_fall()
		return
	is_rolling = true
	_fast_falling = false
	_roll_t = 0.0
	_turn_t = 0.0
	_one_shot_t = 0.0
	_set_collision_rolling(true)
	_set_visual_roll()
	if not _use_model:
		_spawn_roll_ghost()
	rolled.emit()
	_audio_play("roll")
	if _roll_timer != null and is_instance_valid(_roll_timer):
		# previous timer may still fire — guarded in _end_roll
		pass
	_roll_timer = get_tree().create_timer(roll_duration)
	_roll_timer.timeout.connect(_end_roll, CONNECT_ONE_SHOT)


func _spawn_roll_ghost() -> void:
	# Short after-image for roll readability
	if _mesh == null:
		return
	var ghost := MeshInstance3D.new()
	ghost.mesh = _mesh.mesh
	ghost.global_transform = _mesh.global_transform
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.4)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = _accent_color
	mat.emission_energy_multiplier = 1.2
	ghost.material_override = mat
	var parent := get_parent()
	if parent:
		parent.add_child(ghost)
		var tw := create_tween()
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.22)
		tw.tween_callback(ghost.queue_free)


## Ramp pad: boost jump onto trains (not a second world teleport).
func take_ramp_up() -> bool:
	if is_dead or is_rolling:
		return false
	# Strong upward launch onto trains (prompts 54, 81, 166–169)
	# Must clear fast-fall: otherwise the dive lerp cancels this launch and we
	# clip through the pad into the obstacle packed behind it.
	is_jumping = true
	_fast_falling = false
	_jump_t = 0.0
	_coyote = 0.0
	velocity.y = jump_force * 1.35
	_jump_audit("RAMP_UP")
	ramp_fov_kick = 3.5
	add_camera_shake(0.1)
	start_invulnerability(0.45)
	if _visual and not _use_model:
		var tw := create_tween()
		tw.tween_property(_visual, "rotation_degrees:x", -18.0, 0.12)
		tw.tween_property(_visual, "rotation_degrees:x", 0.0, 0.22)
	ramp_used.emit()
	_audio_play("jump")
	_set_visual_jump()
	_spawn_floor_fx(Color(0.45, 1.0, 0.12))
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Player3D] RAMP BOOST")
	return true


## Sky ramp: launch onto the glass aerial road (one-way platforms on layer 5)
func take_sky_ramp() -> bool:
	if is_dead or is_rolling:
		return false
	is_jumping = true
	_fast_falling = false
	_jump_t = 0.0
	_coyote = 0.0
	# Arc onto the glass (~4.2 m), not a 10 m launch
	velocity.y = jump_force * 1.52
	_jump_audit("SKY_RAMP")
	ramp_fov_kick = 3.2
	add_camera_shake(0.12)
	start_invulnerability(0.7)
	# Allow sky floor collision while we arc (re-enabled every frame by mask update)
	collision_mask = 4 | 16
	ramp_used.emit()
	_audio_play("jump")
	_set_visual_jump()
	_spawn_floor_fx(Color(0.5, 1.0, 0.18))
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Player3D] SKY RAMP v=", velocity.y)
	return true


## Dive quickly to the ground while airborne (S / down / swipe down).
## Physics-only — keep jump pose; never start roll (that caused weird mid-air motion).
func try_fast_fall() -> void:
	if is_dead or is_rolling:
		return
	if is_on_floor() and not is_jumping:
		return
	# Down over a jump-boost: land/launch on the pad, do not skip its volume
	if _try_claim_jump_boost(true):
		return
	if _fast_falling:
		return
	_fast_falling = true
	is_jumping = true
	# Cut upward arc once
	if velocity.y > 0.0:
		velocity.y = 0.0
	velocity.y = -jump_force * 1.05
	# Hold current jump pose (no new clip / no roll)
	if _use_model and _cyber and _cyber.has_method("hold_jump_pose"):
		_cyber.call("hold_jump_pose")
	elif _visual and not _use_model:
		# Mild tuck — no roll flip
		_visual.rotation = Vector3(0.25, 0.0, _body_lean_z)
		_visual.scale = Vector3(1.05, 0.92, 1.05) * visual_scale


## Tight boost→obstacle: resolve onto the pad (Obstacle3D defers kill while this is true).
func jump_boost_blocks_obstacle_hit() -> bool:
	return _try_claim_jump_boost(false)


## Claim RAMP_UP / SKY_RAMP occupying this lane+Z even if we are above the thin pad box.
## include_lead: also claim a pad just ahead so down-cancel cannot skip its volume.
func _try_claim_jump_boost(include_lead: bool = true) -> bool:
	var pad: Node = _find_claimable_jump_boost(include_lead)
	if pad == null or not pad.has_method("_try_use"):
		return false
	pad.call("_try_use", self)
	if pad.has_method("is_jump_boost_claimable"):
		return not bool(pad.call("is_jump_boost_claimable"))
	return not _fast_falling


func _find_claimable_jump_boost(include_lead: bool) -> Node:
	# Pads belong to the street floor (see FloorPortal3D._try_use).
	if floor_level != 0:
		return null
	var tree := get_tree()
	if tree == null:
		return null
	var lead: float = 0.55 if include_lead else 0.0
	var trail: float = 1.0 # packaged gap after pad (Game3D ramp_to_train uses +1.0)
	for n in tree.get_nodes_in_group("floor_portals"):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		if not n.has_method("is_jump_boost_claimable") or not bool(n.call("is_jump_boost_claimable")):
			continue
		var pad := n as Node3D
		if absf(pad.global_position.x - global_position.x) > 0.95:
			continue
		var half_z: float = 1.8
		if n.has_method("boost_hit_half_z"):
			half_z = float(n.call("boost_hit_half_z"))
		var dz: float = pad.global_position.z - global_position.z
		# Player z≈0; pad ahead dz<0, pad past dz>0
		if dz < -(half_z + lead):
			continue
		if dz > half_z + trail:
			continue
		return n
	return null


## Layer 4 = street/ug/trucks · Layer 5 (16) = one-way pads (sky + jump chain)
func _update_sky_collision_mask() -> void:
	if is_dead or is_changing_floor:
		return
	# Catch pads while falling once we have left the street (jump chain + sky)
	var want_sky: bool = velocity.y <= 0.15 and global_position.y > 0.55
	if want_sky:
		collision_mask = 4 | 16
	else:
		# Rising through one-way pads — pass through
		collision_mask = 4


## Fall off train / sky — just apply gravity (SS style).
func fall_to_lower() -> bool:
	if is_dead:
		return false
	if floor_level != 1 and floor_level != 2 and global_position.y < platform_height_threshold:
		return false
	# Step off: small hop down / release floor
	if is_on_floor():
		global_position.y += 0.05
		velocity.y = -1.5
	if floor_level == 2:
		floor_level = 1 if global_position.y > 1.2 else 0
	else:
		floor_level = 0
	hole_fallen.emit()
	add_camera_shake(0.15)
	_spawn_floor_fx(Color(1.0, 0.7, 0.2))
	if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
		Log.p("[Player3D] DROP OFF PLATFORM")
	return true


## Optional drop into underground (risk/reward). Street only.
func enter_underground() -> bool:
	if is_dead or is_changing_floor:
		return false
	if floor_level == -1:
		return false
	if floor_level == 1:
		# Must be on street to drop into undergrid
		return false
	is_changing_floor = true
	floor_transition_kind = "underground_drop"
	collision_mask = 0 # pass through street floor
	start_invulnerability(1.1)
	velocity.y = 0.0
	is_jumping = false
	_fast_falling = false
	_jump_buf = 0.0
	# Snap cam local height immediately (avoid lerping from street values)
	_cam_y = camera_height + 0.38
	# Capsule origin sits ~0.275 above sole; land with soles on UG floor top
	var target_y: float = _standing_y_on_floor(floor_y_underground)
	if _floor_tween != null and is_instance_valid(_floor_tween):
		_floor_tween.kill()
	_floor_tween = create_tween()
	var tw := _floor_tween
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "global_position:y", target_y, 0.55)
	tw.tween_callback(func () -> void:
		floor_level = -1
		_floor_y = floor_y_underground
		collision_mask = 4 # ground layer only
		is_changing_floor = false
		floor_transition_kind = "none"
		velocity.y = 0.0
		global_position.y = target_y
		# One extra settle frame so CharacterBody snaps to floor
		floor_snap_length = 0.45
		underground_entered.emit()
		floor_changed.emit(floor_level)
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("[Player3D] ENTER UNDERGROUND y=", global_position.y)
	)
	add_camera_shake(0.18)
	ramp_fov_kick = 0.0
	_portal_fov = -4.0
	_portal_cam_dip = -0.42
	_cam_push = 0.55
	_spawn_floor_fx(Color(1.0, 0.12, 0.55))
	FloorPortal3D.spawn_portal_burst(self, global_position, true)
	_audio_play("roll")
	_audio_play("whoosh_down")
	return true


## Player origin Y so capsule sole rests on a floor surface at floor_surface_y.
func _standing_y_on_floor(floor_surface_y: float) -> float:
	var col_y: float = 0.95
	var half_h: float = _standing_col_height * 0.5
	if _collision:
		col_y = _collision.position.y
		if _collision.shape is CapsuleShape3D:
			half_h = (_collision.shape as CapsuleShape3D).height * 0.5
	# origin + col_y - half_h = sole ≈ floor_surface
	return floor_surface_y - col_y + half_h + 0.02


## Climb back to street from underground.
func exit_underground() -> bool:
	if is_dead or is_changing_floor:
		return false
	if floor_level != -1:
		return false
	is_changing_floor = true
	floor_transition_kind = "underground_exit"
	collision_mask = 0
	start_invulnerability(0.85)
	velocity.y = 0.0
	var target_y: float = _standing_y_on_floor(floor_y_lower)
	if _floor_tween != null and is_instance_valid(_floor_tween):
		_floor_tween.kill()
	_floor_tween = create_tween()
	var tw := _floor_tween
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position:y", target_y, 0.45)
	tw.tween_callback(func () -> void:
		floor_level = 0
		_floor_y = floor_y_lower
		collision_mask = 4
		is_changing_floor = false
		floor_transition_kind = "none"
		velocity.y = 0.0
		global_position.y = target_y
		floor_snap_length = 0.2
		underground_exited.emit()
		floor_changed.emit(floor_level)
		if OS.is_debug_build() and not OS.get_cmdline_user_args().has("--perf"):
			Log.p("[Player3D] EXIT UNDERGROUND")
	)
	add_camera_shake(0.12)
	ramp_fov_kick = 0.0
	_portal_fov = 4.0
	_portal_cam_dip = 0.36
	_cam_push = 0.45
	_spawn_floor_fx(Color(1.0, 0.88, 0.4))
	FloorPortal3D.spawn_portal_burst(self, global_position, false)
	_audio_play("jump")
	_audio_play("whoosh_up")
	return true


func change_floor(target: int) -> void:
	if target == 1:
		take_ramp_up()
	elif target == 0:
		if floor_level == -1:
			exit_underground()
		else:
			fall_to_lower()
	elif target == -1:
		enter_underground()


## Timed jump-chain coin: extra lift so the next pad is reachable.
func apply_jump_chain_boost(amount: float = 2.8) -> void:
	if is_dead or is_changing_floor:
		return
	is_jumping = true
	_fast_falling = false
	velocity.y = maxf(velocity.y, 0.0) + maxf(amount, 1.2)
	_jump_audit("CHAIN_BOOST", "amount=%.1f" % amount)
	ramp_fov_kick = maxf(ramp_fov_kick, 2.0)
	add_camera_shake(0.08)


func _spawn_floor_fx(col: Color) -> void:
	var burst := GPUParticles3D.new()
	burst.one_shot = true
	burst.emitting = true
	burst.amount = 8
	burst.lifetime = 0.4
	burst.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 6.0
	pm.gravity = Vector3(0, -8, 0)
	pm.scale_min = 0.05
	pm.scale_max = 0.14
	pm.color = col
	burst.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.12, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(col.r, col.g, col.b, 0.9)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = mat
	burst.draw_pass_1 = qm
	burst.position = global_position + Vector3(0, 0.6, 0)
	var parent := get_parent()
	if parent:
		parent.add_child(burst)
		get_tree().create_timer(0.55).timeout.connect(burst.queue_free)


func _end_roll() -> void:
	_cancel_roll(true)


## Returns true if a real hit was applied (death, shield break, or life loss).
func kill() -> bool:
	if qa_god:
		return false
	if is_dead or is_invulnerable:
		return false
	if has_shield:
		_consume_shield_hit()
		return true
	if extra_lives > 0:
		_consume_extra_life()
		return true
	is_dead = true
	is_invulnerable = false
	_invuln_timer = 0.0
	controls_locked = true
	is_jumping = false
	is_rolling = false
	velocity = Vector3.ZERO
	_one_shot_t = 0.0
	_one_shot_kind = &""
	if _trail:
		_trail.emitting = false
	if _shield_bubble:
		_shield_bubble.visible = false
	_set_visual_opacity(1.0)
	# Plant body origin on floor; death anim is then sunk onto the road surface
	_pin_to_floor()
	if _visual:
		_visual.position = Vector3.ZERO
		_visual.rotation = Vector3.ZERO
		_visual.scale = Vector3.ONE * visual_scale
	# Keep animating while Game freezes the rest of the world
	process_mode = Node.PROCESS_MODE_ALWAYS
	_audio_play("death")
	dying.emit()
	# Play full death clip, then notify Game for Game Over UI
	var wait_s: float = 0.9
	if _use_model and _cyber and _cyber.has_method("play_death_action"):
		wait_s = float(_cyber.call("play_death_action"))
		wait_s = clampf(wait_s, 1.2, 3.5)
	elif _use_model and _cyber:
		_cyber.call("play", &"death", true, 1.0)
		wait_s = 2.4
	elif _visual:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_visual, "rotation_degrees:z", 70.0, 0.4)
		tw.tween_property(_visual, "scale", Vector3(1.1, 0.7, 1.1) * visual_scale, 0.35)
		tw.tween_property(_visual, "position:y", -0.15, 0.35)
		wait_s = 0.9
	# Collapse onto asphalt — knock-down clip freezes hips high without this sink
	if _use_model and _visual:
		var fall_tw := create_tween()
		fall_tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		# Drop model so torso/hips meet the road instead of floating mid-air
		fall_tw.tween_property(_visual, "position:y", -0.55, minf(wait_s * 0.55, 0.85))
	elif _visual and not _use_model:
		pass
	# process_always so timer fires even if something pauses the tree
	get_tree().create_timer(wait_s, true, true).timeout.connect(func () -> void:
		if is_instance_valid(self):
			died.emit()
	, CONNECT_ONE_SHOT)
	return true


func _pin_to_floor() -> void:
	global_position.x = _lane_x
	global_position.z = 0.0
	match floor_level:
		-1:
			global_position.y = _standing_y_on_floor(floor_y_underground)
		2:
			global_position.y = _standing_y_on_floor(floor_y_sky)
		1:
			global_position.y = maxf(global_position.y, platform_height_threshold)
		_:
			global_position.y = _standing_y_on_floor(floor_y_lower)


func add_extra_life() -> bool:
	if is_dead or extra_lives >= MAX_EXTRA_LIVES:
		return false
	extra_lives += 1
	return true


func get_extra_lives() -> int:
	return extra_lives


func clear_extra_lives() -> void:
	extra_lives = 0


func revive_from_ad(invuln_seconds: float = 2.0) -> void:
	reset_for_new_run()
	start_invulnerability(invuln_seconds)


## Full cleanup after death / before a new run (pose, lock, process mode).
func reset_for_new_run() -> void:
	is_dead = false
	controls_locked = false
	has_shield = false
	is_jumping = false
	is_rolling = false
	is_changing_floor = false
	floor_transition_kind = "none"
	is_invulnerable = false
	_invuln_timer = 0.0
	# qa_god is CLI-owned — do not clear
	floor_level = 0
	_floor_y = floor_y_lower
	collision_mask = 4
	lane = 1
	_lane_origin = 1
	_lane_changing = false
	_clear_lane_buffer()
	if _lane_tween != null and is_instance_valid(_lane_tween):
		_lane_tween.kill()
	if _floor_tween != null and is_instance_valid(_floor_tween):
		_floor_tween.kill()
		_floor_tween = null
	if lane_positions.size() > 1:
		_lane_x = lane_positions[1]
	else:
		_lane_x = 0.0
	global_position = Vector3(_lane_x, 0.12, 0.0)
	velocity = Vector3.ZERO
	_snap_camera_to_street()
	_clear_portal_bursts()
	_coyote = coyote_time
	_jump_buf = 0.0
	_jump_t = 0.0
	_roll_t = 0.0
	_turn_t = 0.0
	_one_shot_t = 0.0
	_one_shot_kind = &""
	_ready_pose_t = 0.0
	process_mode = Node.PROCESS_MODE_INHERIT
	if _shield_bubble:
		_shield_bubble.visible = false
	if _trail:
		_trail.emitting = false
	_set_collision_rolling(false)
	# Unlock death pose and force run on cyber model
	if _use_model and _cyber:
		if _cyber.has_method("reset_from_death"):
			_cyber.call("reset_from_death")
		else:
			_cyber.call("play", &"run", true, 1.0)
	else:
		_set_visual_run()
	_set_visual_opacity(1.0)
	if _visual:
		_visual.visible = true
		_visual.scale = Vector3.ONE * visual_scale
		_visual.position = Vector3.ZERO
		_visual.rotation = Vector3.ZERO


func _snap_camera_to_street() -> void:
	_portal_cam_dip = 0.0
	_portal_fov = 0.0
	_cam_push = 0.0
	_cam_y = camera_height
	_cam_x = 0.0
	_cam_tilt = 0.0
	ramp_fov_kick = 0.0
	camera_shake = 0.0
	if _camera:
		_camera.fov = camera_base_fov
		_camera.position = Vector3(0.0, camera_height, camera_distance)
		_camera.rotation_degrees = Vector3(camera_pitch_deg, 0.0, 0.0)


func _clear_portal_bursts() -> void:
	for child in get_children():
		if child is Node3D and str(child.name).begins_with("PortalBurst"):
			child.queue_free()


func set_shield_active(active: bool) -> void:
	has_shield = active
	if _shield_bubble:
		_shield_bubble.visible = active
		var mid_y: float = cyber_target_height * 0.55 if _use_model else 0.95
		var base_s: Vector3 = Vector3(0.95, 1.05, 0.95) if _use_model else Vector3(0.88, 0.95, 0.88) * visual_scale
		_shield_bubble.scale = base_s
		_shield_bubble.position = Vector3(0.0, mid_y, 0.0)
		if active:
			var tw := create_tween().set_loops()
			tw.tween_property(_shield_bubble, "scale", base_s * 1.08, 0.35)
			tw.tween_property(_shield_bubble, "scale", base_s, 0.35)


## Power-up visual: visor/body glow tint (PowerUp.Type ints)
func set_powerup_visual(type: int, active: bool) -> void:
	if not active:
		_apply_colors()
		return
	# Tint only — no skill one-shot (looked like random stumble)
	if _use_model and _cyber and active:
		match type:
			0:
				_cyber.call("apply_skin_tint", Color(0.28, 0.32, 1.0), _shell_color)
			1:
				_cyber.call("apply_skin_tint", Color(0.55, 0.92, 1.0), _shell_color)
			2:
				_cyber.call("apply_skin_tint", Color(1.0, 0.85, 0.2), _shell_color)
			5:
				_cyber.call("apply_skin_tint", Color(1.0, 0.52, 0.1), _shell_color)
		return
	match type:
		0: # magnet
			_set_mesh_color(_visor, Color(0.28, 0.32, 1.0), 4.0, 0.2, 0.1)
			_set_mesh_color(_stripe, Color(0.28, 0.32, 1.0), 3.5, 0.2, 0.1)
		1: # shield
			_set_mesh_color(_visor, Color(0.55, 0.92, 1.0), 4.0, 0.2, 0.1)
			_set_mesh_color(_stripe, Color(0.55, 0.92, 1.0), 3.5, 0.2, 0.1)
		2: # double coins
			_set_mesh_color(_visor, Color(1.0, 0.85, 0.2), 4.5, 0.2, 0.1)
			_set_mesh_color(_stripe, Color(1.0, 0.85, 0.2), 4.0, 0.2, 0.1)
		5: # speedboost
			_set_mesh_color(_visor, Color(1.0, 0.52, 0.1), 4.5, 0.2, 0.1)
			_set_mesh_color(_stripe, Color(1.0, 0.52, 0.1), 4.0, 0.2, 0.1)
		_:
			pass


func play_near_miss_react() -> void:
	# Near-miss: tiny lean only — never full stumble (that is life-loss only)
	if is_dead or _visual == null:
		return
	_body_lean_z = 0.12 if randf() > 0.5 else -0.12
	var tw := create_tween()
	tw.tween_property(_visual, "rotation_degrees:z", 6.0, 0.05)
	tw.tween_property(_visual, "rotation_degrees:z", -5.0, 0.06)
	tw.tween_property(_visual, "rotation_degrees:z", 0.0, 0.08)


func play_victory_pose() -> void:
	if _use_model and _cyber:
		_cyber.call("play", &"skill", true)
		return
	# Short highscore flourish
	if _visual == null:
		return
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3(1.08, 1.15, 1.08) * visual_scale, 0.15)
	tw.tween_property(_visual, "rotation_degrees:y", 20.0, 0.12)
	tw.tween_property(_visual, "rotation_degrees:y", -20.0, 0.12)
	tw.tween_property(_visual, "rotation_degrees:y", 0.0, 0.12)
	tw.tween_property(_visual, "scale", Vector3.ONE * visual_scale, 0.12)


func _consume_shield_hit() -> void:
	has_shield = false
	set_shield_active(false)
	start_invulnerability(1.2)
	add_camera_shake(0.35)
	# Shield break: flash only, no stumble walk
	if _visual:
		var tw := create_tween()
		tw.tween_property(_visual, "scale", Vector3(1.08, 0.92, 1.08) * visual_scale, 0.07)
		tw.tween_property(_visual, "scale", Vector3.ONE * visual_scale, 0.12)
	_spawn_floor_fx(Color(0.4, 1.0, 0.6))
	shield_hit.emit()


## Stumble recovery length (seconds). World slows for this duration.
const STUMBLE_RECOVERY_SEC: float = 1.35


func _consume_extra_life() -> void:
	extra_lives = maxi(extra_lives - 1, 0)
	# Stumble + recovery: invuln covers the whole window
	var rec: float = STUMBLE_RECOVERY_SEC
	if _use_model and _cyber and _cyber.has_method("play_stumble_action"):
		_one_shot_kind = &"stumble"
		_one_shot_t = rec
		_cyber.call("play_stumble_action", rec)
	elif _use_model and _cyber:
		_one_shot_kind = &"stumble"
		_one_shot_t = rec
		_cyber.call("play_timed", &"stumble", rec)
	else:
		_one_shot_kind = &"stumble"
		_one_shot_t = rec
	start_invulnerability(rec + 0.15)
	add_camera_shake(0.35)
	extra_life_used.emit(extra_lives)


func start_invulnerability(duration: float = 1.5) -> void:
	is_invulnerable = true
	_invuln_timer = maxf(duration, 0.05)


func _update_invulnerability(delta: float) -> void:
	if not is_invulnerable:
		return
	_invuln_timer -= delta
	# Node3D has NO modulate in Godot 4 — blinking via scale pulse (never hide)
	if _visual:
		_visual.visible = true
		var flash: bool = fmod(_invuln_timer * 10.0, 1.0) > 0.4
		var s: float = 1.0 if flash else 0.92
		_visual.scale = Vector3.ONE * visual_scale * s
	if _invuln_timer <= 0.0:
		is_invulnerable = false
		_invuln_timer = 0.0
		_set_visual_opacity(1.0)


## Safe visual reset (Node3D cannot use Color modulate).
func _set_visual_opacity(_alpha: float) -> void:
	if _visual:
		_visual.visible = true
		_visual.scale = Vector3.ONE * visual_scale


func collect_coin(amount: int = 1) -> void:
	if is_dead:
		return
	_visor_pulse = 1.0
	coin_collected.emit(amount)


func pulse_visor() -> void:
	_visor_pulse = 1.0


func trigger_cam_push(amount: float = 1.2) -> void:
	_cam_push = maxf(_cam_push, amount)


func set_controls_locked(locked: bool) -> void:
	controls_locked = locked


func set_control_scheme(scheme: String) -> void:
	if scheme != "swipe" and scheme != "buttons":
		scheme = "swipe"
	control_scheme = scheme


func set_lane_positions(positions: Array[float]) -> void:
	if positions.size() < 3:
		return
	lane_positions = positions
	lane = clampi(lane, 0, lane_positions.size() - 1)
	_lane_x = lane_positions[lane]
	global_position.x = _lane_x


func apply_skin(skin_id: String) -> void:
	current_skin_id = skin_id if not skin_id.is_empty() else "default"
	match current_skin_id:
		"skin_a": # Ember cyber suit
			_shell_color = Color(0.18, 0.1, 0.12)
			_body_color = _shell_color
			_accent_color = Color(1.0, 0.4, 0.12)
			_skin_color = Color(0.95, 0.76, 0.66)
		"skin_b": # Neon green runner
			_shell_color = Color(0.08, 0.16, 0.12)
			_body_color = _shell_color
			_accent_color = Color(0.25, 1.0, 0.45)
			_skin_color = Color(0.94, 0.8, 0.7)
		_: # Default: light silver body, cyan visor only
			_shell_color = Color(0.78, 0.82, 0.90)
			_body_color = _shell_color
			_accent_color = Color(0.15, 0.95, 1.0)
			_skin_color = Color(0.96, 0.78, 0.68)
	_apply_colors()
	if _use_model and _cyber:
		_cyber.call("apply_skin_tint", _accent_color, _shell_color)


func add_camera_shake(amount: float) -> void:
	camera_shake = maxf(camera_shake, amount)


# ===========================================================================
# Visuals
# ===========================================================================

func _apply_colors() -> void:
	# Human face/hands + dark cyber suit + neon accents
	_set_mesh_color(_mesh, _shell_color, 0.06, 0.78, 0.28)
	_set_mesh_color(_head_mesh, _skin_color, 0.02, 0.05, 0.55)
	_set_mesh_color(_arm_l, _shell_color, 0.04, 0.72, 0.28)
	_set_mesh_color(_arm_r, _shell_color, 0.04, 0.72, 0.28)
	_set_mesh_color(_leg_l, _shell_color, 0.04, 0.72, 0.28)
	_set_mesh_color(_leg_r, _shell_color, 0.04, 0.72, 0.28)
	_set_mesh_color(_leg_l_shin, _shell_color, 0.05, 0.72, 0.26)
	_set_mesh_color(_leg_r_shin, _shell_color, 0.05, 0.72, 0.26)
	_set_mesh_color(_stripe, _accent_color, 3.5, 0.2, 0.12)
	_set_mesh_color(_visor, _accent_color, 2.8, 0.25, 0.1)
	_set_mesh_color(_eye_l, _accent_color, 4.0, 0.05, 0.08)
	_set_mesh_color(_eye_r, _accent_color, 4.0, 0.05, 0.08)
	_set_mesh_color(_leg_l_light, _accent_color, 3.5, 0.1, 0.1)
	var mag := Color(1.0, 0.2, 0.75)
	_set_mesh_color(_leg_r_light, mag, 3.2, 0.1, 0.1)
	# Hands stay skin-toned
	var hl := get_node_or_null("Visual/HandL") as MeshInstance3D
	var hr := get_node_or_null("Visual/HandR") as MeshInstance3D
	_set_mesh_color(hl, _skin_color, 0.03, 0.05, 0.55)
	_set_mesh_color(hr, _skin_color, 0.03, 0.05, 0.55)
	if _trail and _trail.process_material is ParticleProcessMaterial:
		(_trail.process_material as ParticleProcessMaterial).color = Color(
			_accent_color.r, _accent_color.g, _accent_color.b, 0.85
		)


func _set_mesh_color(mi: MeshInstance3D, col: Color, emission: float, metallic: float = 0.35, roughness: float = 0.3) -> void:
	if mi == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = metallic
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(col.r, col.g, col.b)
		mat.emission_energy_multiplier = emission
	mi.material_override = mat


func _update_run_anim(delta: float) -> void:
	if is_dead:
		return

	# --- Rigged Meshy cyber runner drives all motion poses ---
	if _use_model and _cyber:
		_update_cyber_anim(delta)
		return

	# Ready pose: slight crouch then explode into run
	if _ready_pose_t > 0.0:
		_ready_pose_t = maxf(_ready_pose_t - delta, 0.0)
		if _visual:
			var crouch: float = sin((1.0 - _ready_pose_t / 0.45) * PI) * 0.08
			_visual.position.y = -crouch
			_visual.scale = Vector3.ONE * visual_scale * Vector3(1.05, 0.92, 1.05)
		return

	_body_lean_z = lerpf(_body_lean_z, 0.0, 1.0 - exp(-8.0 * delta))
	if _visual:
		_visual.rotation.y = lerpf(_visual.rotation.y, 0.0, 1.0 - exp(-7.0 * delta))
	if _visor_pulse > 0.0:
		_visor_pulse = maxf(_visor_pulse - delta * 3.5, 0.0)
		if _eye_l and _eye_l.material_override is StandardMaterial3D:
			(_eye_l.material_override as StandardMaterial3D).emission_energy_multiplier = 2.8 + _visor_pulse * 4.0
		if _eye_r and _eye_r.material_override is StandardMaterial3D:
			(_eye_r.material_override as StandardMaterial3D).emission_energy_multiplier = 2.8 + _visor_pulse * 4.0

	# Speed-based emission (prompts 36, 48, 72)
	var speed_t: float = clampf((speed - 12.0) / 14.0, 0.0, 1.0)
	if _stripe and _stripe.material_override is StandardMaterial3D:
		var speed_emit: float = 1.8 + speed_t * 2.2
		(_stripe.material_override as StandardMaterial3D).emission_energy_multiplier = speed_emit + _visor_pulse * 1.5
	if _leg_l_light and _leg_l_light.material_override is StandardMaterial3D:
		(_leg_l_light.material_override as StandardMaterial3D).emission_energy_multiplier = 2.5 + speed_t * 2.0 + _visor_pulse
	if _leg_r_light and _leg_r_light.material_override is StandardMaterial3D:
		(_leg_r_light.material_override as StandardMaterial3D).emission_energy_multiplier = 2.5 + speed_t * 2.0 + _visor_pulse
	if _eye_l and _eye_l.material_override is StandardMaterial3D and _visor_pulse <= 0.0:
		(_eye_l.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0 + speed_t * 2.5
	if _eye_r and _eye_r.material_override is StandardMaterial3D and _visor_pulse <= 0.0:
		(_eye_r.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0 + speed_t * 2.5

	# Jump: snappy stretch → hang → prepare land (prompts 43, 84)
	if is_jumping and _visual:
		var jt: float = clampf(_jump_t / 0.45, 0.0, 1.0)
		var sy: float = lerpf(1.22, 0.94, jt)
		var sx: float = lerpf(0.86, 1.0, jt)
		_visual.scale = Vector3(sx, sy, sx) * visual_scale
		_visual.rotation.x = lerpf(-0.18, 0.1, jt)
		_visual.rotation.z = _body_lean_z * 0.5
		_visual.position.y = 0.0
		if _leg_l and _leg_r:
			_leg_l.rotation.x = -0.6
			_leg_r.rotation.x = 0.4
		if _arm_l and _arm_r:
			_arm_l.rotation.x = -0.75
			_arm_r.rotation.x = -0.55
		return

	# Roll: low fast slide (prompts 44, 85)
	if is_rolling and _visual:
		var rt: float = clampf(_roll_t / maxf(roll_duration, 0.01), 0.0, 1.0)
		_visual.scale = Vector3(1.28, 0.36, 1.22) * visual_scale
		_visual.position.y = -0.3
		_visual.rotation.x = 1.2
		_visual.rotation.z = _body_lean_z * 0.3
		if _leg_l and _leg_r:
			_leg_l.rotation.x = 1.25
			_leg_r.rotation.x = 1.25
		if _arm_l and _arm_r:
			_arm_l.rotation.x = 0.85
			_arm_r.rotation.x = 0.85
		if rt > 0.75:
			var k: float = (rt - 0.75) / 0.25
			_visual.scale = Vector3(1.28, lerpf(0.36, 0.72, k), 1.22) * visual_scale
			_visual.rotation.x = lerpf(1.2, 0.35, k)
			_visual.position.y = lerpf(-0.3, -0.08, k)
		return

	if is_changing_floor:
		if _visual:
			_visual.rotation.z = _body_lean_z
		return

	# Stylish run cycle scales with speed (prompts 42, 64)
	var run_rate: float = 12.5 + speed * 0.45
	var heavy: float = 1.0 if floor_level == 0 else 0.85 # heavier street / lighter train (51/52)
	var bob: float = sin(_anim_t * run_rate) * 0.045 * heavy
	if _visual:
		_visual.position.y = bob
		_visual.rotation.x = 0.0
		_visual.rotation.z = _body_lean_z
		_visual.scale = _visual.scale.lerp(Vector3.ONE * visual_scale, 1.0 - exp(-14.0 * delta))
	var swing: float = sin(_anim_t * run_rate) * 0.42 * heavy
	# Slight arm variation (prompt 56)
	var arm_phase: float = sin(_anim_t * run_rate + 0.35) * 0.52 * heavy
	if _leg_l and _leg_r:
		_leg_l.rotation.x = swing
		_leg_r.rotation.x = -swing
	if _leg_l_shin and _leg_r_shin:
		_leg_l_shin.rotation.x = swing * 0.55
		_leg_r_shin.rotation.x = -swing * 0.55
		# Foot placement keep near ground (prompt 55)
		_leg_l_shin.position.y = 0.1
		_leg_r_shin.position.y = 0.1
	if _leg_l_light and _leg_r_light:
		_leg_l_light.rotation.x = swing * 0.55
		_leg_r_light.rotation.x = -swing * 0.55
	if _arm_l and _arm_r:
		_arm_l.rotation.x = -arm_phase
		_arm_r.rotation.x = arm_phase * 0.9
	if _head_mesh:
		_head_mesh.rotation.z = _body_lean_z * 0.45
		_head_mesh.rotation.y = (_visual.rotation.y * 0.5) if _visual else 0.0


func _update_trail() -> void:
	# Disabled: small quads looked like pixel blocks tearing up behind the legs
	if _trail == null:
		return
	_trail.emitting = false
	_trail.visible = false


func _set_collision_rolling(rolling: bool) -> void:
	if _collision == null or not (_collision.shape is CapsuleShape3D):
		return
	var cap := (_collision.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	if rolling:
		# Low profile for high-bar clear, but tall enough to still hit coins (~0.5–1.1m)
		cap.height = maxf(_standing_col_height * 0.55, 0.72)
		cap.radius = _standing_col_radius * 1.12
		_collision.position = Vector3(0.0, 0.58, 0.0)
	else:
		cap.height = _standing_col_height
		cap.radius = _standing_col_radius
		_collision.position = Vector3(0.0, 0.95, 0.0)
	_collision.shape = cap


func _set_visual_run() -> void:
	if _use_model and _cyber:
		_play_locomotion()
		if _visual:
			_visual.scale = Vector3.ONE * visual_scale
			_visual.rotation = Vector3.ZERO
			_visual.position.y = 0.0
		return
	if _visual:
		_visual.scale = Vector3.ONE * visual_scale
		_visual.rotation = Vector3.ZERO
		_visual.position.y = 0.0
	if _head_mesh:
		_head_mesh.visible = true
	if _visor:
		_visor.visible = true


func _estimate_air_time() -> float:
	# Symmetric jump approx: up + down under gravity scale used in flight
	return clampf(2.0 * jump_force / maxf(gravity, 1.0), 0.45, 1.1)


func _set_visual_jump() -> void:
	if _use_model and _cyber:
		var air: float = _estimate_air_time()
		if _cyber.has_method("play_jump_action"):
			_cyber.call("play_jump_action", air)
		else:
			_cyber.call("play_timed", &"jump", air)
		if _visual:
			_visual.scale = Vector3.ONE * visual_scale
			_visual.rotation = Vector3.ZERO
			_visual.position.y = 0.0
		return
	if _visual:
		_visual.scale = Vector3(0.88, 1.2, 0.88) * visual_scale
		_visual.rotation = Vector3(-0.15, 0.0, 0.0)
		_visual.position.y = 0.0
	if _head_mesh:
		_head_mesh.visible = true
	if _visor:
		_visor.visible = true


func _set_visual_roll() -> void:
	if _use_model and _cyber:
		# Seek to crouch/slide portion of jump+roll clip
		if _cyber.has_method("play_roll_action"):
			_cyber.call("play_roll_action", roll_duration)
		else:
			_cyber.call("play_timed", &"roll", roll_duration)
		if _visual:
			_visual.scale = Vector3.ONE * visual_scale
			_visual.rotation = Vector3.ZERO
			_visual.position.y = 0.0
		return
	if _visual:
		_visual.scale = Vector3(1.25, 0.38, 1.2) * visual_scale
		_visual.position.y = -0.28
		_visual.rotation = Vector3(1.15, 0.0, 0.0)
	if _head_mesh:
		_head_mesh.visible = true
	if _visor:
		_visor.visible = true


func _cyber_state() -> StringName:
	if _cyber and _cyber.has_method("get_current_state"):
		return _cyber.call("get_current_state") as StringName
	return &""


func _play_locomotion() -> void:
	if not _use_model or _cyber == null or is_dead:
		return
	if is_jumping or is_rolling:
		return
	if _turn_t > 0.0 or _one_shot_t > 0.0:
		return
	if _ready_pose_t > 0.0:
		_cyber.call("play", &"idle")
		return
	# Stick to run / run_fast only (no walk flip-flops)
	if speed >= run_fast_speed_threshold:
		_cyber.call("play", &"run_fast")
	else:
		_cyber.call("play", &"run")
	_cyber.call("set_run_speed_scale", speed)


func _update_cyber_anim(delta: float) -> void:
	if _cyber == null or is_dead:
		return
	_body_lean_z = lerpf(_body_lean_z, 0.0, 1.0 - exp(-8.0 * delta))
	if _visual:
		# Keep model upright; lean is subtle on root only
		_visual.rotation.z = lerpf(_visual.rotation.z, _body_lean_z * 0.35, 1.0 - exp(-10.0 * delta))
		_visual.scale = _visual.scale.lerp(Vector3.ONE * visual_scale, 1.0 - exp(-12.0 * delta))
		_visual.position.y = lerpf(_visual.position.y, 0.0, 1.0 - exp(-10.0 * delta))

	if _ready_pose_t > 0.0:
		_ready_pose_t = maxf(_ready_pose_t - delta, 0.0)
		if _cyber_state() != &"idle":
			_cyber.call("play", &"idle")
		if _ready_pose_t <= 0.0:
			_play_locomotion()
		return

	if is_jumping:
		# Fast-fall: freeze mid-vault — do not re-trigger jump/roll (causes glitch motion)
		if _fast_falling:
			return
		if _cyber_state() != &"jump":
			var air: float = _estimate_air_time()
			if _cyber.has_method("play_jump_action"):
				_cyber.call("play_jump_action", air)
			else:
				_cyber.call("play_timed", &"jump", air)
		return
	if is_rolling:
		if _cyber_state() != &"roll":
			if _cyber.has_method("play_roll_action"):
				_cyber.call("play_roll_action", roll_duration)
			else:
				_cyber.call("play_timed", &"roll", roll_duration)
		return
	if is_changing_floor:
		if floor_transition_kind == "underground_drop":
			if _cyber_state() != &"roll" and _cyber.has_method("play_roll_action"):
				_cyber.call("play_roll_action", 0.5)
		else:
			if _cyber_state() != &"jump" and _cyber.has_method("play_jump_action"):
				_cyber.call("play_jump_action", 0.55)
		return
	# Stumble / skill one-shots only (no turn locks)
	if _one_shot_t > 0.0:
		return

	_play_locomotion()


func is_underground() -> bool:
	return floor_level == -1


func _apply_camera_pose(delta: float) -> void:
	if _camera == null:
		return
	# Premium SS chase: player large, clear view down the track
	var lane_bias: float = _lane_x * 0.08
	_cam_x = lerpf(_cam_x, lane_bias, 1.0 - exp(-6.5 * delta))
	_cam_tilt = lerpf(_cam_tilt, 0.0, 1.0 - exp(-6.0 * delta))
	var t: float = clampf((speed - 12.0) / 18.0, 0.0, 1.0)
	var fov: float = lerpf(camera_base_fov, camera_max_fov, t)
	if ramp_fov_kick > 0.05:
		fov += minf(ramp_fov_kick, 2.5)
		ramp_fov_kick = lerpf(ramp_fov_kick, 0.0, 1.0 - exp(-6.5 * delta))
	if absf(_portal_fov) > 0.05:
		fov += _portal_fov
		_portal_fov = lerpf(_portal_fov, 0.0, 1.0 - exp(-4.2 * delta))
	else:
		_portal_fov = 0.0
	_camera.fov = lerpf(_camera.fov, fov, 1.0 - exp(-5.0 * delta))

	var shake_x := 0.0
	var shake_y := 0.0
	if camera_shake > 0.01:
		# Tighter, less nauseating shake
		shake_x = randf_range(-camera_shake, camera_shake) * 0.12
		shake_y = randf_range(-camera_shake, camera_shake) * 0.08
		camera_shake = maxf(camera_shake - camera_shake_decay * delta, 0.0)

	# Camera3D is a CHILD of the player — positions are LOCAL, never world Y.
	var pitch: float = camera_pitch_deg
	var cam_target_y: float = camera_height
	var dist: float = camera_distance - _cam_push * 0.35
	if floor_level == 2:
		# Sky glass — same chase, slight lift so we don't clip the pad
		cam_target_y = camera_height + 0.22
		pitch = camera_pitch_deg + 1.0
	elif floor_level == 1:
		# Train/FULL roof — extra local Y so chase cam stays above the hull
		cam_target_y = camera_height + 0.5
		pitch = camera_pitch_deg
	elif floor_transition_kind == "underground_exit":
		# Rise beat: settle toward street height, no pitch tilt
		cam_target_y = camera_height
		pitch = camera_pitch_deg
	elif floor_level == -1 or floor_transition_kind == "underground_drop":
		# Local up only — street layer is hidden while underground
		cam_target_y = camera_height + 0.38
		pitch = camera_pitch_deg
		dist = camera_distance + 0.5
	if absf(_portal_cam_dip) > 0.01:
		_portal_cam_dip = lerpf(_portal_cam_dip, 0.0, 1.0 - exp(-5.2 * delta))
	else:
		_portal_cam_dip = 0.0
	_cam_y = lerpf(_cam_y, cam_target_y, 1.0 - exp(-5.8 * delta))
	if _cam_push > 0.01:
		_cam_push = lerpf(_cam_push, 0.0, 1.0 - exp(-4.0 * delta))
	_camera.position = Vector3(_cam_x + shake_x, _cam_y + shake_y + _portal_cam_dip, dist)
	_camera.rotation_degrees = Vector3(pitch + shake_y * 2.0, 0.0, clampf(_cam_tilt, -3.0, 3.0))
	_camera.near = 0.08
	_camera.far = 280.0


func _ensure_contact_shadow() -> void:
	if get_node_or_null("ContactShadow") != null:
		return
	var sh := MeshInstance3D.new()
	sh.name = "ContactShadow"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.38
	disc.bottom_radius = 0.38
	disc.height = 0.02
	disc.radial_segments = 20
	sh.mesh = disc
	sh.position = Vector3(0.0, 0.03, 0.05)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0, 0, 0, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = false
	sh.material_override = mat
	add_child(sh)

## Fas 60 (UG contrast step 1): soft dark radial blob under the feet, Underground only.
## Visual only: top_level so jump/roll/visual tilt never move it off the floor; no
## collision, no shadow casting. Hidden by default; Game3D fades it via update_ug_shadow_blob().
const UG_BLOB_SIZE := 1.25
const UG_BLOB_ALPHA := 0.62
var _ug_blob: MeshInstance3D = null
var _ug_blob_mat: StandardMaterial3D = null
var _ug_blob_a: float = 0.0


func _ensure_ug_shadow_blob() -> void:
	if _ug_blob != null:
		return
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 1.0))
	grad.set_color(1, Color(0, 0, 0, 0.0))
	grad.add_point(0.55, Color(0, 0, 0, 0.55))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 128
	tex.height = 128
	var quad := PlaneMesh.new()
	quad.size = Vector2(UG_BLOB_SIZE, UG_BLOB_SIZE * 1.15)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(1, 1, 1, 0.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_receive_shadows = true
	var b := MeshInstance3D.new()
	b.name = "UGShadowBlob"
	b.mesh = quad
	b.material_override = mat
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.top_level = true
	b.visible = false
	add_child(b)
	_ug_blob = b
	_ug_blob_mat = mat
	_ug_blob_a = 0.0


## Called every frame by Game3D._update_underground_env (same hook/k as the UG fog).
func update_ug_shadow_blob(in_ug: bool, k: float) -> void:
	if _ug_blob == null or _ug_blob_mat == null:
		return
	_ug_blob_a = lerpf(_ug_blob_a, 1.0 if in_ug else 0.0, clampf(k, 0.0, 1.0))
	if not in_ug and _ug_blob_a < 0.02:
		_ug_blob_a = 0.0
	if _ug_blob_a <= 0.0:
		_ug_blob.visible = false
	else:
		_ug_blob.visible = true
		_ug_blob_mat.albedo_color = Color(1, 1, 1, UG_BLOB_ALPHA * _ug_blob_a)
		# Floor surface, not body height (stays put during jumps; UG floor = floor_y_underground).
		_ug_blob.global_position = Vector3(global_position.x, floor_y_underground + 0.04, global_position.z + 0.05)
	_update_ug_rim(in_ug, k)


## 0.2.17 (UG contrast step 2): thin cyan fresnel rim on the robot, Underground only.
## Per-instance material_overlay (additive), never touches the robot's base materials.
## Overlay is assigned only while the rim is visible and cleared (null) otherwise, so
## Street/Truck/Sky/menu render exactly as before. Faded with the same k as the blob.
const UG_RIM_COLOR := Color(0.0, 0.941, 1.0)  # #00F0FF
const UG_RIM_ENERGY := 1.8
const UG_RIM_SHADER := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform vec4 rim_color : source_color = vec4(0.0, 0.941, 1.0, 1.0);
uniform float energy = 1.8;
uniform float intensity = 0.0;
uniform float rim_power = 3.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = rim_color.rgb * energy * f * intensity;
}
"""
var _ug_rim_mat: ShaderMaterial = null
var _ug_rim_meshes: Array[MeshInstance3D] = []
var _ug_rim_a: float = 0.0
var _ug_rim_on: bool = false


func _ug_rim_collect(n: Node) -> void:
	if n == _shield_bubble or n == _ug_blob:
		return
	if n is MeshInstance3D:
		_ug_rim_meshes.append(n as MeshInstance3D)
	for c in n.get_children():
		_ug_rim_collect(c)


func _update_ug_rim(in_ug: bool, k: float) -> void:
	_ug_rim_a = lerpf(_ug_rim_a, 1.0 if in_ug else 0.0, clampf(k, 0.0, 1.0))
	if not in_ug and _ug_rim_a < 0.02:
		_ug_rim_a = 0.0
	if _ug_rim_a <= 0.0:
		if _ug_rim_on:
			for mi in _ug_rim_meshes:
				if is_instance_valid(mi) and mi.material_overlay == _ug_rim_mat:
					mi.material_overlay = null
			_ug_rim_on = false
		return
	if _ug_rim_mat == null:
		var sh := Shader.new()
		sh.code = UG_RIM_SHADER
		_ug_rim_mat = ShaderMaterial.new()
		_ug_rim_mat.shader = sh
		_ug_rim_mat.set_shader_parameter("rim_color", UG_RIM_COLOR)
		_ug_rim_mat.set_shader_parameter("energy", UG_RIM_ENERGY)
	if not _ug_rim_on:
		_ug_rim_meshes.clear()
		var root: Node = _cyber if (_use_model and _cyber) else _visual
		if root:
			_ug_rim_collect(root)
		for mi in _ug_rim_meshes:
			if mi.material_overlay == null:
				mi.material_overlay = _ug_rim_mat
		_ug_rim_on = true
	_ug_rim_mat.set_shader_parameter("intensity", _ug_rim_a)


func _ensure_antenna() -> void:
	# Unique rear silhouette (prompt 7)
	if _visual == null or _visual.get_node_or_null("Antenna") != null:
		return
	var ant := MeshInstance3D.new()
	ant.name = "Antenna"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.015
	cyl.bottom_radius = 0.02
	cyl.height = 0.22
	cyl.radial_segments = 10
	ant.mesh = cyl
	ant.position = Vector3(0.1, 1.82, 0.0)
	var tip := MeshInstance3D.new()
	tip.name = "AntennaTip"
	var sph := SphereMesh.new()
	sph.radius = 0.035
	sph.height = 0.07
	sph.radial_segments = 12
	tip.mesh = sph
	tip.position = Vector3(0.1, 1.95, 0.0)
	# Backpack fin — readable from behind
	var fin := MeshInstance3D.new()
	fin.name = "BackFin"
	var fb := BoxMesh.new()
	fb.size = Vector3(0.12, 0.35, 0.18)
	fin.mesh = fb
	fin.position = Vector3(0.0, 1.15, 0.22)
	_visual.add_child(ant)
	_visual.add_child(tip)
	_visual.add_child(fin)
	_set_mesh_color(ant, Color(0.2, 0.22, 0.28), 0.1, 0.7, 0.3)
	_set_mesh_color(tip, _accent_color, 3.5, 0.15, 0.12)
	_set_mesh_color(fin, _accent_color, 1.8, 0.3, 0.2)


func _audio_play(kind: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	match kind:
		"jump":
			if am.has_method("play_jump"):
				am.play_jump()
		"roll":
			if am.has_method("play_roll"):
				am.play_roll()
		"lane":
			if am.has_method("play_lane"):
				am.play_lane()
		"death":
			if am.has_method("play_death"):
				am.play_death()
		"whoosh", "whoosh_down":
			if am.has_method("play_portal_whoosh"):
				am.play_portal_whoosh(true)
			elif am.has_method("play_dropzone"):
				am.play_dropzone()
		"whoosh_up":
			if am.has_method("play_portal_whoosh"):
				am.play_portal_whoosh(false)
