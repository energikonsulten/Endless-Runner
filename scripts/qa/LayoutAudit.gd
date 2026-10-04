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
var _obs_seen: Dictionary = {}
var _obs_total: Dictionary = {}
var _obs_rewarded: Dictionary = {}
var _beat_scans: int = 0
var _beat_fail: Dictionary = {}
var _beat_fail_n: int = 0
var _pick_seen: Dictionary = {}
var _pick_counts: Dictionary = {}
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
	if _tick_n % 15 == 0:
		_scan_rewards_and_beat()
		_scan_robot()
	if _sum_t >= 10.0:
		_sum_t = 0.0
		_summary("t10")


func _exit_tree() -> void:
	_summary("final")
	Log.p("[RobotVis] final ", _robot_line())


## Robot visibility probe: projected chest position, on-screen test and a camera->chest segment
## test against every obstacle box (an obstacle between camera and robot would hide it).
var _rv_n: int = 0
var _rv_off: int = 0
var _rv_hidden: int = 0
var _rv_occl: int = 0
var _rv_min: Vector2 = Vector2(1e9, 1e9)
var _rv_max: Vector2 = Vector2(-1e9, -1e9)
var _rv_logged: int = 0


func _robot_line() -> String:
	return "samples=%d offscreen=%d invisible=%d occluded=%d sx=[%.0f..%.0f] sy=[%.0f..%.0f] viewport=%s" % [
		_rv_n, _rv_off, _rv_hidden, _rv_occl, _rv_min.x, _rv_max.x, _rv_min.y, _rv_max.y, str(get_viewport().get_visible_rect().size)]


func _seg_hits_box(a: Vector3, b: Vector3, bx: Dictionary) -> bool:
	var lo := Vector3(float(bx["x0"]) + 0.05, float(bx["y0"]) + 0.05, float(bx["z0"]) + 0.05)
	var hi := Vector3(float(bx["x1"]) - 0.05, float(bx["y1"]) - 0.05, float(bx["z1"]) - 0.05)
	var t0: float = 0.0
	var t1: float = 1.0
	var d: Vector3 = b - a
	for ax in 3:
		if absf(d[ax]) < 1e-6:
			if a[ax] < lo[ax] or a[ax] > hi[ax]:
				return false
		else:
			var u0: float = (lo[ax] - a[ax]) / d[ax]
			var u1: float = (hi[ax] - a[ax]) / d[ax]
			t0 = maxf(t0, minf(u0, u1))
			t1 = minf(t1, maxf(u0, u1))
			if t0 > t1:
				return false
	return true


func _scan_robot() -> void:
	var pl: Variant = _game.get("_player")
	var cam: Camera3D = get_viewport().get_camera_3d()
	if pl == null or not is_instance_valid(pl) or cam == null:
		return
	var pn: Node3D = pl as Node3D
	_rv_n += 1
	var chest: Vector3 = pn.global_position + Vector3(0.0, 0.9, 0.0)
	var vr: Vector2 = get_viewport().get_visible_rect().size
	var sp: Vector2 = cam.unproject_position(chest)
	if cam.is_position_behind(chest) or sp.x < 0.0 or sp.y < 0.0 or sp.x > vr.x or sp.y > vr.y:
		_rv_off += 1
	_rv_min = Vector2(minf(_rv_min.x, sp.x), minf(_rv_min.y, sp.y))
	_rv_max = Vector2(maxf(_rv_max.x, sp.x), maxf(_rv_max.y, sp.y))
	if not pn.is_visible_in_tree():
		_rv_hidden += 1
	var cp: Vector3 = cam.global_position
	var occl: bool = false
	for it in _collect():
		if str(it["cat"]) != "obs":
			continue
		# God-mode QA drives through hulls; a box the robot or camera stands inside is not an occluder
		if chest.z >= float(it["z0"]) and chest.z <= float(it["z1"]) and chest.x >= float(it["x0"]) and chest.x <= float(it["x1"]):
			continue
		if cp.z >= float(it["z0"]) and cp.z <= float(it["z1"]) and cp.x >= float(it["x0"]) and cp.x <= float(it["x1"]):
			continue
		if _seg_hits_box(cp, chest, it):
			occl = true
			if _rv_logged < 12:
				_rv_logged += 1
				Log.p("[RobotVis] occluded by ", it["sub"], " lane=", it["lane"], " z=", "%.1f" % float(it["z"]), " player=", pn.global_position, " cam=", cp)
			break
	if occl:
		_rv_occl += 1
	if _rv_n % 4 == 1:
		Log.p("[RobotVis] t=", "%.1f" % (float(_rv_n) * 0.25), " lv=", _level(), " floor=", _game.call("_player_floor") if _game.has_method("_player_floor") else -9, " screen=(%.0f,%.0f) occl=%s" % [sp.x, sp.y, str(occl)])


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
	var rp: PackedStringArray = []
	for k in _obs_total.keys():
		var tot: int = int(_obs_total[k])
		rp.append("%s %d/%d=%.0f%%" % [k, int(_obs_rewarded.get(k, 0)), tot, 100.0 * float(_obs_rewarded.get(k, 0)) / maxf(float(tot), 1.0)])
	Log.p("[LayoutAudit] ", tag, " reward_groups ", ", ".join(rp), " | beat_scans=", _beat_scans, " beat_fail=", _beat_fail_n,
		" | pickups_seen ", _pick_counts)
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
			# Pickups the magnet is pulling move through hulls and pads on purpose: not a layout fault.
			var mt = c.get("magnet_target")
			if mt != null and is_instance_valid(mt) and (mt as Node3D).global_position.distance_to((c as Node3D).global_position) < 16.0:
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


## Reward share (does a pickup group sit in the lane of the obstacle?) and beatability (can the
## street obstacles in view be cleared by lane change / jump / roll?). Street obstacles only.
func _speed() -> float:
	return maxf(float(_game.get("world_speed")) if _game != null and _game.get("world_speed") != null else 12.0, 8.0)


func _scan_rewards_and_beat() -> void:
	if _obstacles == null or _coins == null:
		return
	var pl: Node = _game.get("_player") if _game != null else null
	var street: bool = true
	if pl != null and pl.get("floor_level") != null and int(pl.get("floor_level")) != 0:
		street = false
	var obs: Array = []
	for c in _obstacles.get_children():
		if not is_instance_valid(c) or not (c is Node3D) or c.is_in_group("sky_platforms"):
			continue
		if c.get("_active") == false or c.get("obstacle_type") == null or c.get("lane") == null:
			continue
		var gy: float = (c as Node3D).global_position.y
		var fl: int = int(c.get("floor_level")) if c.get("floor_level") != null else 0
		obs.append({"n": c, "z": (c as Node3D).global_position.z, "lane": int(c.lane), "t": int(c.obstacle_type),
			"h": _game._obstacle_instance_half_z(c), "fl": fl, "y": gy, "id": c.get_instance_id()})
	# pickups (gold / battery) with lane, z, y
	var picks: Array = []
	for c in _coins.get_children():
		if not is_instance_valid(c) or not (c is Node3D) or (c.has_method("is_active") and not bool(c.is_active())):
			continue
		var cz: float = (c as Node3D).global_position.z
		if cz < -110.0 or cz > 20.0:
			continue
		var gold: bool = c.has_method("is_gold_coin") and bool(c.is_gold_coin())
		picks.append({"lane": int(c.get("lane")) if c.get("lane") != null else -1, "z": cz, "y": (c as Node3D).global_position.y})
		var pid: int = c.get_instance_id()
		var pk: String = "gold" if gold else "battery"
		if not _pick_seen.has(pid) or _pick_seen[pid] != int(c.get_meta("born", 0)):
			pass
	# --- reward share: evaluated once per obstacle when it is 40..75 m ahead
	for o in obs:
		if _obs_seen.has(o["id"]) or o["z"] > -40.0 or o["z"] < -75.0:
			continue
		_obs_seen[o["id"]] = true
		var key: String = "%s%s" % [["LOW", "HIGH", "FULL"][clampi(int(o["t"]), 0, 2)], "" if int(o["fl"]) == 0 else ("_UG" if int(o["fl"]) == -1 else "_F%d" % int(o["fl"]))]
		_obs_total[key] = int(_obs_total.get(key, 0)) + 1
		var span: float = _speed() * 0.62
		var got: bool = false
		for p in picks:
			if int(p["lane"]) == int(o["lane"]) and absf(float(p["z"]) - float(o["z"])) <= span + float(o["h"]):
				got = true
				break
		if got:
			_obs_rewarded[key] = int(_obs_rewarded.get(key, 0)) + 1
	if not street:
		return
	# --- beatability on the street
	var street_obs: Array = []
	for o in obs:
		if int(o["fl"]) == 0 and float(o["z"]) > -100.0 and float(o["z"]) < 12.0:
			street_obs.append(o)
	if street_obs.size() < 2:
		return
	_beat_scans += 1
	var spd: float = _speed()
	var step: float = 0.5
	var z_start: float = -3.0 - spd * 0.5
	var n: int = int((100.0 - 3.0) / step)
	# cell kinds per lane: 0 free, 1 LOW, 2 HIGH, 3 FULL
	var cells: Array = [[], [], []]
	var owner_id: Array = [[], [], []]
	for l in 3:
		cells[l].resize(n)
		owner_id[l].resize(n)
		for i in n:
			cells[l][i] = 0
			owner_id[l][i] = 0
	# a boost pad shortly before a FULL (same lane) means its roof is a valid path
	var pads: Array = []
	if _portals != null:
		for c in _portals.get_children():
			if is_instance_valid(c) and c is Node3D and c.get("portal_kind") != null and int(c.get("portal_kind")) == 0 and c.get("lane") != null:
				pads.append({"lane": int(c.lane), "z": (c as Node3D).global_position.z})
	for o in street_obs:
		var kind: int = int(o["t"]) + 1
		if kind == 3:
			for p in pads:
				if int(p["lane"]) == int(o["lane"]) and float(p["z"]) > float(o["z"]) and float(p["z"]) - float(o["z"]) < float(o["h"]) + 6.0:
					kind = 0 # roof route
					break
		if kind == 0:
			continue
		var lane: int = clampi(int(o["lane"]), 0, 2)
		var a: int = int(floor((-3.0 - (float(o["z"]) + float(o["h"]) + 0.3)) / step))
		var b: int = int(ceil((-3.0 - (float(o["z"]) - float(o["h"]) - 0.3)) / step))
		for i in range(maxi(a, 0), mini(b, n - 1) + 1):
			if kind > int(cells[lane][i]):
				cells[lane][i] = kind
				owner_id[lane][i] = int(o["id"])
	var turn_steps: int = maxi(int(ceil(spd * 0.22 / step)), 1)
	var rec: int = maxi(int(ceil(spd * 0.45 / step)), 1)
	# state: lane * (rec+1) + cd
	var ns: int = 3 * (rec + 1)
	var p0: int = maxi(int(ceil((spd * 0.5) / step)), 0)
	var cur: Array = []
	cur.resize(ns)
	for s in ns:
		cur[s] = false
	for l in 3:
		cur[l * (rec + 1)] = true
	# lane changes land later; keep a pending list per cell
	var arrive: Dictionary = {}
	var dead_at: int = -1
	for i in range(p0, n - 1):
		var nxt: Array = []
		nxt.resize(ns)
		for s in ns:
			nxt[s] = false
		if arrive.has(i):
			for s in arrive[i]:
				cur[s] = true
		for s in ns:
			if not cur[s]:
				continue
			var l: int = s / (rec + 1)
			var cd: int = s % (rec + 1)
			var k_now: int = int(cells[l][i])
			var k_next: int = int(cells[l][i + 1])
			if k_next == 3:
				pass
			elif k_next == 0:
				var ncd: int = cd
				if k_now in [1, 2]:
					ncd = rec
				else:
					ncd = maxi(cd - 1, 0)
				nxt[l * (rec + 1) + ncd] = true
			else:
				if k_now == k_next or k_now in [1, 2] or cd == 0:
					nxt[l * (rec + 1) + 0] = true
			# lane change (not while inside an action)
			if k_now == 0:
				for d in [-1, 1]:
					var l2: int = l + d
					if l2 < 0 or l2 > 2:
						continue
					var j: int = i + turn_steps
					if j >= n - 1:
						continue
					var ok: bool = true
					for q in range(i + 1, j + 1):
						if int(cells[l2][q]) == 3 or (q <= i + turn_steps / 2 and int(cells[l][q]) == 3):
							ok = false
							break
					if ok:
						if not arrive.has(j):
							arrive[j] = []
						arrive[j].append(l2 * (rec + 1) + cd)
		cur = nxt
		var any: bool = false
		for s in ns:
			if cur[s]:
				any = true
				break
		if not any and not arrive.has(i + 1):
			var pending_later: bool = false
			for kk in arrive.keys():
				if int(kk) > i:
					pending_later = true
					break
			if not pending_later:
				dead_at = i + 1
				break
	if dead_at >= 0:
		var ids: Array = []
		for l in 3:
			var v: int = int(owner_id[l][mini(dead_at, n - 1)])
			if v != 0:
				ids.append(v)
		ids.sort()
		var key2: String = str(ids)
		if not _beat_fail.has(key2):
			_beat_fail[key2] = true
			_beat_fail_n += 1
			var zz: float = -3.0 - float(dead_at) * step
			var desc: PackedStringArray = []
			for o in street_obs:
				if absf(float(o["z"]) - zz) < 14.0:
					desc.append("%s L%d z=%.1f h=%.1f" % [["LOW", "HIGH", "FULL"][clampi(int(o["t"]), 0, 2)], int(o["lane"]), float(o["z"]), float(o["h"])])
			Log.p("[BeatFail] L%d dead at z=%.1f speed=%.1f :: %s" % [_level(), zz, spd, " | ".join(desc)])
