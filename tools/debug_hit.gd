extends SceneTree
var game: Node
var player: Node
var low: Area3D
var frames: int = 0
func _process(_d: float) -> bool:
	frames += 1
	if frames == 1:
		game = (load("res://scenes/main/Game3D.tscn") as PackedScene).instantiate()
		root.add_child(game)
		return false
	if frames == 12:
		player = game.get_node("Player3D")
		print("P invuln=", player.get("is_invulnerable"), " dead=", player.get("is_dead"), " lives=", player.get("extra_lives"), " shield=", player.get("has_shield"))
		print("P pos=", player.global_position, " lane=", player.get("lane"), " floor=", player.get("floor_level"), " jump=", player.get("is_jumping"))
		print("P layer/mask=", player.collision_layer, "/", player.collision_mask)
		low = (load("res://scenes/obstacles/ObstacleLow3D.tscn") as PackedScene).instantiate() as Area3D
		game.get_node("Obstacles").add_child(low)
		low.set("lane_positions", Array([ -2.0, 0.0, 2.0 ], TYPE_FLOAT, "", null))
		low.call("setup", 1, 0.0, 0.0, 0)
		low.global_position = Vector3(0, 0, 0)
		low.set("lane", 1)
		player.global_position.x = 0.0
		player.set("lane", 1)
		print("LOW mon=", low.monitoring, " type=", low.get("obstacle_type"), " active=", low.get("_active"))
		print("overlap=", low.get_overlapping_bodies())
		return false
	if frames == 40:
		print("overlap2=", low.get_overlapping_bodies())
		low.call("_try_hit", player)
		print("try_hit dead=", player.get("is_dead"), " invuln=", player.get("is_invulnerable"), " has_hit=", low.get("_has_hit"))
		player.set("is_invulnerable", false)
		player.set("has_shield", false)
		player.set("extra_lives", 0)
		player.set("is_jumping", false)
		player.set("is_rolling", false)
		var r = player.call("kill")
		print("force kill=", r, " dead=", player.get("is_dead"))
		quit()
	return false
