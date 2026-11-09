extends SceneTree
## Headless: inspect Meshy cyber runner GLBs (anims, nodes, scale).

const DIR := "res://assets/player/Meshy_AI_cyber_runner_rigged_biped/"

func _init() -> void:
	var files: Array[String] = [
		"Meshy_AI_cyber_runner_rigged_biped_Animation_Idle_12_withSkin.glb",
		"Meshy_AI_cyber_runner_rigged_biped_Animation_Jump_Over_Obstacle_withSkin.glb",
		"Meshy_AI_cyber_runner_rigged_biped_Animation_Knock_Down_1_withSkin.glb",
		"Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Jump_and_Roll_withSkin.glb",
		"Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Turn_Left_withSkin.glb",
		"Meshy_AI_cyber_runner_rigged_biped_Animation_Run_Turn_Right_withSkin.glb",
		"Meshy_AI_cyber_runner_rigged_biped_Animation_RunFast_withSkin.glb",
		"Meshy_AI_cyber_runner_rigged_biped_Animation_Running_withSkin.glb",
		"Meshy_AI_cyber_runner_rigged_biped_Animation_Skill_01_withSkin.glb",
		"Meshy_AI_cyber_runner_rigged_biped_Animation_Stumble_Walk_withSkin.glb",
		"Meshy_AI_cyber_runner_rigged_biped_Animation_Walking_withSkin.glb",
	]
	for f in files:
		_inspect(DIR + f)
	quit(0)


func _inspect(path: String) -> void:
	print("\n========== ", path.get_file(), " ==========")
	if not ResourceLoader.exists(path):
		print("MISSING")
		return
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		print("LOAD FAIL")
		return
	var root: Node = packed.instantiate()
	print("root=", root.name, " class=", root.get_class())
	_walk(root, 0)
	var ap := _find_anim(root)
	if ap:
		print("AnimationPlayer lib=", ap.get_animation_list())
		for n in ap.get_animation_list():
			var a: Animation = ap.get_animation(n)
			if a:
				print("  anim '", n, "' len=", a.length, "s tracks=", a.get_track_count(), " loop=", a.loop_mode)
	var sk := _find_skel(root)
	if sk:
		print("Skeleton bones=", sk.get_bone_count())
		if sk.get_bone_count() > 0:
			print("  bone0=", sk.get_bone_name(0))
			print("  bone mid=", sk.get_bone_name(mini(10, sk.get_bone_count() - 1)))
	var aabb := _collect_aabb(root)
	print("AABB size=", aabb.size, " pos=", aabb.position, " end=", aabb.end)
	root.queue_free()


func _walk(n: Node, depth: int) -> void:
	var pad := "  ".repeat(depth)
	var extra := ""
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		extra = " mesh=" + str(mi.mesh != null)
		if mi.mesh:
			extra += " aabb=" + str(mi.get_aabb().size)
	elif n is AnimationPlayer:
		extra = " anims=" + str((n as AnimationPlayer).get_animation_list())
	elif n is Skeleton3D:
		extra = " bones=" + str((n as Skeleton3D).get_bone_count())
	print(pad, n.name, " [", n.get_class(), "]", extra)
	if depth < 4:
		for c in n.get_children():
			_walk(c, depth + 1)


func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var f := _find_anim(c)
		if f:
			return f
	return null


func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f := _find_skel(c)
		if f:
			return f
	return null


func _collect_aabb(n: Node) -> AABB:
	var first := true
	var out := AABB()
	_acc_aabb(n, Transform3D.IDENTITY, first, out)
	# redo properly
	return _acc_aabb2(n, Transform3D.IDENTITY)


func _acc_aabb2(n: Node, xf: Transform3D) -> AABB:
	var has := false
	var out := AABB()
	if n is Node3D:
		xf = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var local: AABB = (n as MeshInstance3D).get_aabb()
		var corners: Array[Vector3] = [
			xf * local.position,
			xf * (local.position + Vector3(local.size.x, 0, 0)),
			xf * (local.position + Vector3(0, local.size.y, 0)),
			xf * (local.position + Vector3(0, 0, local.size.z)),
			xf * (local.position + local.size),
		]
		for p in corners:
			if not has:
				out = AABB(p, Vector3.ZERO)
				has = true
			else:
				out = out.expand(p)
	for c in n.get_children():
		var child_aabb := _acc_aabb2(c, xf)
		if child_aabb.size != Vector3.ZERO or child_aabb.position != Vector3.ZERO:
			if not has:
				out = child_aabb
				has = true
			else:
				out = out.merge(child_aabb)
	return out


func _acc_aabb(_n: Node, _xf: Transform3D, _first: bool, _out: AABB) -> void:
	pass
