extends RefCounted
class_name AssetWarmup

const CyberRunner := preload("res://scripts/player/CyberRunnerModel.gd")
## Instantiate each Meshy clip, obstacle, pickup and one particle once during
## the loading screen so texture decode and shader compile happen before the run.
## The host keeps the returned root for a few frames, then frees it.

static var done: bool = false

const _OBSTACLE_SCENES: PackedStringArray = [
	"res://scenes/obstacles/ObstacleLow3D.tscn",
	"res://scenes/obstacles/ObstacleHigh3D.tscn",
	"res://scenes/obstacles/ObstacleFull3D.tscn",
	"res://scenes/obstacles/FloorRamp3D.tscn",
	"res://scenes/obstacles/FloorHole3D.tscn",
]
const _PICKUP_SCENES: PackedStringArray = [
	"res://scenes/powerups/Coin3D.tscn",
	"res://scenes/powerups/SpeedBoost3D.tscn",
	"res://scenes/powerups/Magnet3D.tscn",
	"res://scenes/powerups/DoubleCoins3D.tscn",
]


static func spawn(host: Node) -> Node3D:
	if done or host == null:
		return null
	done = true
	var root := Node3D.new()
	root.name = "AssetWarmup"
	# Below the play space. LoadingScreen's opaque backdrop covers the viewport.
	root.position = Vector3(0.0, -400.0, 0.0)
	host.add_child(root)
	var cam := Camera3D.new()
	cam.name = "WarmupCamera"
	cam.current = true
	cam.fov = 50.0
	cam.position = Vector3(0.0, 1.6, 7.0)
	root.add_child(cam)
	var x := -6.0
	for state in CyberRunner.CLIP_SOURCES.keys():
		var inst := CyberRunner.warm_clip_instance(state as StringName)
		if inst is Node3D:
			(inst as Node3D).position = Vector3(x, 0.0, 0.0)
			root.add_child(inst)
			x += 1.4
		elif inst != null:
			root.add_child(inst)
	for path in _OBSTACLE_SCENES:
		_place_scene(root, path, x)
		x += 1.6
	_place_scene(root, _PICKUP_SCENES[0], x)
	x += 1.6
	var gold := _place_scene(root, _PICKUP_SCENES[0], x)
	x += 1.6
	if gold != null and gold.has_method("configure_as_gold_coin"):
		gold.call("configure_as_gold_coin", 1)
	_place_scene(root, _PICKUP_SCENES[1], x)
	x += 1.6
	_place_scene(root, _PICKUP_SCENES[2], x)
	x += 1.6
	_place_scene(root, _PICKUP_SCENES[3], x)
	root.add_child(_particle())
	return root


static func _place_scene(root: Node3D, path: String, x: float) -> Node:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	if inst is Node3D:
		(inst as Node3D).position = Vector3(x, 0.2, 0.0)
	root.add_child(inst)
	return inst


static func _particle() -> GPUParticles3D:
	var burst := GPUParticles3D.new()
	burst.name = "WarmupParticles"
	burst.position = Vector3(0.0, 1.2, 1.0)
	burst.one_shot = false
	burst.amount = 4
	burst.lifetime = 0.3
	burst.explosiveness = 0.6
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.0
	pm.gravity = Vector3(0, -2, 0)
	pm.color = Color(1.0, 0.82, 0.22, 0.6)
	burst.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.3, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.18)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = mat
	burst.draw_pass_1 = quad
	burst.emitting = true
	return burst
