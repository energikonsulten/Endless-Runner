extends Node
## QA only (debug build, --qa-layout-audit): box-vs-box overlap test between every live spawned
## object (obstacles, gold/batteries, power-ups, pads/ramps/holes, sky glass) on every floor.
## A pair is counted once, when it first overlaps. No gameplay effect, never runs in a release export.

const EPS: float = 0.03
const FLOOR_BASE := {0: 0.0, 1: 2.45, 2: 4.2}

var _game: Node = null
var _obstacles: Node = null
var _coins: Node = null
var _powerups: Node = null
var _portals: Node = null
var _live_pairs: Dictionary = {}
var _counts: Dictionary = {}
var _detail_logged: int = 0
var _tick_n: int = 0
var _sum_t: float = 0.0
var _max_items: int = 0
var _by_level: Dictionary = {}
var _by_src: Dictionary = {}
const DETAIL_CAP: int = 80


func setup(game: Node, obstacles: Node, coins: Node, powerups: Node, portals: Node) -> void:
	_game = game
	_obstacles = obstacles
	_coins = coins
	_powerups = powerups
	_portals = portals
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _physics_process(delta: float) -> void:
	_tick_n += 1
	_sum_t += delta
	if _tick_n % 3 == 0:
		_scan()
	if _sum_t >= 10.0:
		_sum_t = 0.0
		_summary("t10")


func _exit_tree() -> void:
	_summary("final")


func summary_line() -> String:
	var keys: Array = _counts.keys()
	keys.sort()
	var parts: PackedStringArray = []
	var total: int = 0
	for k in keys:
		parts.append("%s=%d" % [k, int(_counts[k])])
		total += int(_counts[k])
	return "pairs=%d {%s} max_items=%d" % [total, ", ".join(parts), _max_items]


func _summary(tag: String) -> void:
	Log.p("[LayoutAudit] ", tag, " ", summary_line())
	if tag == "final":
		Log.p("[LayoutAudit] by_level ", _by_level)
		Log.p("[LayoutAudit] by_src ", _by_src)


func _level() -> int:
	var lm: Variant = _game.get("_level_manager") if _game != null else null
	if lm != null and "current_level" in lm:
		return int(lm.current_level)
	return 1


func _box(cat: String, sub: String, n: Node3D, hx: float, y0: float, y1: float, hz: float) -> Dictionary:
	var p: Vector3 = n.global_position
	return {"cat": cat, "sub": sub, "id": n.get_instance_id(), "lane": int(n.get("lane")) if n.get("lane") != null else -1,
		"src": str(n.get_meta("src", "")), "x0": p.x - hx, "x1": p.x + hx, "y0": y0, "y1": y1, "z0": p.z - hz, "z1": p.z + hz, "z": p.z, "node": n}


func _collect() -> Array:
	var items: Array = []
	if _obstacles != null:
		for c in _obstacles.get_children():
			if not is_instance_valid(c) or not (c is Node3D):
				continue
			if c.get("_active") == false:
				continue
			var z: float = (c as Node3D).global_position.z
			if z < -110.0 or z > 20.0:
				continue
			var gy: float = (c as Node3D).global_position.y
			if c.is_in_group("sky_platforms"):
				var half: float = 2.5
				if c.get("platform_length") != null:
					half = maxf(float(c.platform_length) * 0.5, 1.0)
				items.append(_box("sky", "glass", c, 0.95, gy - 0.25, gy + 0.05, half))
				continue
			if c.get("obstacle_type") == null:
				continue
			var ot: int = int(c.get("obstacle_type"))
			var hz: float = _game._obstacle_instance_half_z(c)
			var y0: float = gy
			var y1: float = gy + 0.72
			var sub: String = "LOW"
			if ot == 1:
				sub = "HIGH"
				y0 = gy + 0.88
				y1 = gy + 2.0
			elif ot == 2:
				sub = "FULL"
				y0 = gy
				y1 = gy + 1.8
			var mulv: float = float(c.get("length_multiplier")) if c.get("length_multiplier") != null else 1.0
			items.append(_box("obs", "%s m=%.1f h=%.2f" % [sub, mulv, hz], c, 0.8, y0, y1, hz))
	if _coins != null:
		for c in _coins.get_children():
			if not is_instance_valid(c) or not (c is Node3D):
				continue
			if c.has_method("is_active") and not bool(c.is_active()):
				continue
			var z2: float = (c as Node3D).global_position.z
			if z2 < -110.0 or z2 > 20.0:
				continue
			var gold: bool = c.has_method("is_gold_coin") and bool(c.is_gold_coin())
			var gy2: float = (c as Node3D).global_position.y
			items.append(_box("pick", "gold" if gold else "battery", c, 0.35, gy2 - 0.35, gy2 + 0.35, 0.35))
	if _powerups != null:
		for c in _powerups.get_children():
			if not is_instance_valid(c) or not (c is Node3D) or c.get("_active") == false:
				continue
			var z3: float = (c as Node3D).global_position.z
			if z3 < -110.0 or z3 > 20.0:
				continue
			var gy3: float = (c as Node3D).global_position.y
			items.append(_box("pu", "pu%d" % int(c.get("powerup_type")) if c.get("powerup_type") != null else "pu", c, 0.45, gy3 - 0.45, gy3 + 0.45, 0.45))
	if _portals != null:
		for c in _portals.get_children():
			if not is_instance_valid(c) or not (c is Node3D) or c.get("_active") == false:
				continue
			var z4: float = (c as Node3D).global_position.z
			if z4 < -110.0 or z4 > 20.0 or c.get("portal_kind") == null:
				continue
			var kind: int = int(c.get("portal_kind"))
			var gy4: float = (c as Node3D).global_position.y
			var hz4: float = 1.5
			if c.has_method("boost_hit_half_z"):
				hz4 = float(c.boost_hit_half_z())
			items.append(_box("pad", "kind%d" % kind, c, 0.95, gy4, gy4 + 1.0, hz4))
	return items


func _hit(a: Dictionary, b: Dictionary) -> bool:
	return a["x0"] < b["x1"] - EPS and a["x1"] > b["x0"] + EPS \
		and a["y0"] < b["y1"] - EPS and a["y1"] > b["y0"] + EPS \
		and a["z0"] < b["z1"] - EPS and a["z1"] > b["z0"] + EPS


func _scan() -> void:
	var items: Array = _collect()
	_max_items = maxi(_max_items, items.size())
	var now: Dictionary = {}
	for i in items.size():
		var a: Dictionary = items[i]
		for j in range(i + 1, items.size()):
			var b: Dictionary = items[j]
			if str(a["cat"]) == "sky" or str(b["cat"]) == "sky":
				# Glass only matters against obstacles standing IN it (not on top) and pads in it.
				if str(a["cat"]) == str(b["cat"]):
					continue
				var other: Dictionary = b if str(a["cat"]) == "sky" else a
				if str(other["cat"]) == "pick" or str(other["cat"]) == "obs" or str(other["cat"]) == "pu":
					continue
			if not _hit(a, b):
				continue
			var ca: String = str(a["cat"])
			var cb: String = str(b["cat"])
			if cb < ca:
				var t: Dictionary = a
				a = b
				b = t
				ca = str(a["cat"])
				cb = str(b["cat"])
			var key: String = "%d:%d" % [mini(int(a["id"]), int(b["id"])), maxi(int(a["id"]), int(b["id"]))]
			now[key] = true
			if _live_pairs.has(key):
				continue
			var cat: String = "%s_%s" % [ca, cb]
			if ca == "pick" and cb == "pick":
				cat = "pick_pick"
			_counts[cat] = int(_counts.get(cat, 0)) + 1
			var lv: int = _level()
			_by_level[lv] = int(_by_level.get(lv, 0)) + 1
			var sk: String = "%s:%s/%s" % [cat, a["src"], b["src"]]
			_by_src[sk] = int(_by_src.get(sk, 0)) + 1
			if _detail_logged < DETAIL_CAP:
				_detail_logged += 1
				Log.p("[LayoutOverlap] L%d %s: %s %s lane=%d z=%.1f y=%.2f src=%s | %s %s lane=%d z=%.1f y=%.2f src=%s" % [
					lv, cat, ca, a["sub"], a["lane"], a["z"], (float(a["y0"]) + float(a["y1"])) * 0.5, a["src"],
					cb, b["sub"], b["lane"], b["z"], (float(b["y0"]) + float(b["y1"])) * 0.5, b["src"]])
	_live_pairs = now
