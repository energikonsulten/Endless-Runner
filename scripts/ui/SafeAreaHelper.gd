extends RefCounted
## Portrait HUD/menu: add DisplayServer safe-area insets to existing Control offsets.
## Does not change immersive mode. No-op when the window already sits inside the safe rect (desktop).


static func insets(from: Node) -> Vector4:
	var win_size := DisplayServer.window_get_size()
	var win_pos := DisplayServer.window_get_position()
	var safe := DisplayServer.get_display_safe_area()
	var extra := Vector4.ZERO
	if win_size.x > 0 and win_size.y > 0:
		var win_rect := Rect2i(win_pos, win_size)
		var area := safe.intersection(win_rect)
		if area.size.x > 0 and area.size.y > 0:
			var left := float(maxi(0, area.position.x - win_rect.position.x))
			var top := float(maxi(0, area.position.y - win_rect.position.y))
			var right := float(maxi(0, win_rect.end.x - area.end.x))
			var bottom := float(maxi(0, win_rect.end.y - area.end.y))
			var sx := 1.0
			var sy := 1.0
			if from != null and from.is_inside_tree():
				var vp := from.get_viewport()
				if vp:
					var vis := vp.get_visible_rect().size
					if vis.x > 0.0 and vis.y > 0.0:
						sx = vis.x / float(win_size.x)
						sy = vis.y / float(win_size.y)
			extra = Vector4(left * sx, top * sy, right * sx, bottom * sy)
	var who := "?"
	if from != null:
		who = str(from.get_path()) if from.is_inside_tree() else str(from.name)
	print("[SafeArea] ", who, " safe=", safe, " win=", win_size, " insets L=", extra.x, " T=", extra.y, " R=", extra.z, " B=", extra.w)
	return extra


static func pad_control(ctrl: Control, extra: Vector4) -> void:
	if ctrl == null:
		return
	if extra.x == 0.0 and extra.y == 0.0 and extra.z == 0.0 and extra.w == 0.0:
		return
	var left_edge := ctrl.anchor_left < 0.5
	var right_edge := ctrl.anchor_right > 0.5
	var top_edge := ctrl.anchor_top < 0.5
	var bottom_edge := ctrl.anchor_bottom > 0.5
	if top_edge and not bottom_edge:
		ctrl.offset_top += extra.y
		ctrl.offset_bottom += extra.y
	elif bottom_edge and not top_edge:
		ctrl.offset_top -= extra.w
		ctrl.offset_bottom -= extra.w
	else:
		if top_edge:
			ctrl.offset_top += extra.y
		if bottom_edge:
			ctrl.offset_bottom -= extra.w
	if left_edge and not right_edge:
		ctrl.offset_left += extra.x
		ctrl.offset_right += extra.x
	elif right_edge and not left_edge:
		ctrl.offset_left -= extra.z
		ctrl.offset_right -= extra.z
	else:
		if left_edge:
			ctrl.offset_left += extra.x
		if right_edge:
			ctrl.offset_right -= extra.z


static func pad_controls(ctrls: Array, extra: Vector4) -> void:
	for c in ctrls:
		pad_control(c as Control, extra)
