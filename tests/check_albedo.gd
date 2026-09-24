extends SceneTree
## Confirms every Meshy clip material samples the one shared albedo.

const SHARED := "res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Running_withSkin_texture_0.png"
const DIR := "res://assets/player/Meshy_AI_cyber_runner_rigged_biped/"


func _initialize() -> void:
	var shared := load(SHARED) as Texture2D
	if shared == null:
		print("ALBEDO_FAIL missing shared")
		quit(1)
		return
	var files: PackedStringArray = PackedStringArray()
	var da := DirAccess.open(DIR)
	if da == null:
		print("ALBEDO_FAIL no dir")
		quit(1)
		return
	da.list_dir_begin()
	var name := da.get_next()
	while name != "":
		if name.ends_with(".glb"):
			files.append(DIR + name)
		name = da.get_next()
	da.list_dir_end()
	files.sort()
	if files.size() != 11:
		print("ALBEDO_FAIL clip count ", files.size())
		quit(1)
		return
	var bad := 0
	for path in files:
		var packed := load(path) as PackedScene
		if packed == null:
			print("ALBEDO_FAIL load ", path)
			bad += 1
			continue
		var inst := packed.instantiate()
		var tally := {"hits": 0, "misses": 0}
		_walk(inst, shared, tally)
		inst.free()
		if int(tally.hits) < 1 or int(tally.misses) > 0:
			print("ALBEDO_FAIL ", path.get_file(), " hits=", tally.hits, " misses=", tally.misses)
			bad += 1
		else:
			print("ALBEDO_OK ", path.get_file(), " surfaces=", tally.hits)
	if bad > 0:
		quit(1)
		return
	print("ALBEDO_ALL_OK ", files.size())
	quit(0)


func _walk(n: Node, shared: Texture2D, tally: Dictionary) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var mesh := mi.mesh
		if mesh != null:
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i)
				if mat is BaseMaterial3D:
					var tex := (mat as BaseMaterial3D).albedo_texture
					if tex == shared or (tex != null and tex.resource_path == SHARED):
						tally.hits = int(tally.hits) + 1
					else:
						tally.misses = int(tally.misses) + 1
						print("  miss surface ", i, " path=", tex.resource_path if tex != null else "<null>")
	for c in n.get_children():
		_walk(c, shared, tally)
