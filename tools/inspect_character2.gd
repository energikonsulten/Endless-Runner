extends SceneTree

const PATH := "res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Running_withSkin.glb"

func _init() -> void:
	var packed: PackedScene = load(PATH) as PackedScene
	var root: Node3D = packed.instantiate() as Node3D
	print("root scale=", root.scale, " xf=", root.transform)
	for c in root.get_children():
		if c is Node3D:
			var n := c as Node3D
			print(" child ", n.name, " scale=", n.scale, " pos=", n.position, " rot=", n.rotation_degrees)
			for c2 in n.get_children():
				if c2 is Node3D:
					var n2 := c2 as Node3D
					print("  child2 ", n2.name, " scale=", n2.scale, " pos=", n2.position, " rot=", n2.rotation_degrees)
					if n2 is Skeleton3D:
						var sk := n2 as Skeleton3D
						print("   bones:")
						for i in sk.get_bone_count():
							print("    ", i, " ", sk.get_bone_name(i))
					for c3 in n2.get_children():
						if c3 is MeshInstance3D:
							var mi := c3 as MeshInstance3D
							print("   mesh ", mi.name, " scale=", mi.scale, " pos=", mi.position, " aabb=", mi.get_aabb())
							print("   global_aabb=", mi.global_transform * mi.get_aabb())
	var ap := root.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap:
		for n in ap.get_animation_list():
			var a := ap.get_animation(n)
			print("anim ", n, " len=", a.length)
			# sample first track path
			if a.get_track_count() > 0:
				print("  track0 path=", a.track_get_path(0), " type=", a.track_get_type(0))
	root.free()
	quit(0)
