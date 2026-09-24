@tool
extends EditorScenePostImport
## Point every Meshy clip at the one shared albedo. The eleven extracts are
## byte-identical; Discard embedded images so reimport does not write them back.

const SHARED_ALBEDO := "res://assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Running_withSkin_texture_0.png"


func _post_import(scene: Node) -> Object:
	var tex := load(SHARED_ALBEDO) as Texture2D
	if tex == null:
		push_warning("[meshy_shared_albedo] missing %s" % SHARED_ALBEDO)
		return scene
	_apply(scene, tex)
	return scene


func _apply(node: Node, tex: Texture2D) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mesh := mi.mesh
		if mesh != null:
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i)
				if mat is BaseMaterial3D:
					(mat as BaseMaterial3D).albedo_texture = tex
		if mi.material_override is BaseMaterial3D:
			(mi.material_override as BaseMaterial3D).albedo_texture = tex
	for child in node.get_children():
		_apply(child, tex)
