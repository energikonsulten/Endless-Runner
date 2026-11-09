extends SceneTree
func _init() -> void:
	var p = load("res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Running_withSkin.glb") as PackedScene
	var root = p.instantiate() as Node3D
	var arm = root.get_node("Armature") as Node3D
	# keep 0.01
	var sk = arm.get_node("Skeleton3D") as Skeleton3D
	var mi = sk.get_node("char1") as MeshInstance3D
	get_root().add_child(root)
	root.scale = Vector3(0.769, 0.769, 0.769)
	# force update
	var aabb = mi.get_aabb()
	var gt = mi.global_transform
	# manual world aabb from corners
	var mn = Vector3(INF, INF, INF)
	var mx = Vector3(-INF, -INF, -INF)
	for x in [0.0, 1.0]:
		for y in [0.0, 1.0]:
			for z in [0.0, 1.0]:
				var lp = aabb.position + Vector3(aabb.size.x*x, aabb.size.y*y, aabb.size.z*z)
				var wp = gt * lp
				mn = mn.min(wp)
				mx = mx.max(wp)
	print("world feet y=", mn.y, " head y=", mx.y, " height=", mx.y-mn.y)
	print("arm scale=", arm.scale, " root scale=", root.scale)
	# bone foot
	var li = sk.find_bone("LeftFoot")
	var ri = sk.find_bone("RightFoot")
	print("LeftFoot rest=", sk.get_bone_rest(li).origin, " global=", sk.get_bone_global_pose(li).origin)
	print("with arm*root: foot world y approx=", sk.get_bone_global_pose(li).origin.y * arm.scale.y * root.scale.y)
	quit(0)
