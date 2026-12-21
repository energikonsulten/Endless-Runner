extends Control
## Fas 58 - compact top HUD from Art's hud_new graphics + power-up slot row (countdown rings)
## + pooled pickup feedback ("+3 coins", "Magnet", ...).
##
## Everything is built ONCE in setup(). At runtime a pickup / frame only changes text, visibility,
## modulate or a Range value of nodes that already exist: no new nodes, materials, fonts or tweens.
## RE-SKIN: all textures live in TEX / PU_ICON below (change a path here, or replace the PNG).
##
## Layout (viewport 720 wide, keep_width): the panel starts 24 px ABOVE the safe-area top so the
## punch-hole sits on the panel's dead strip; the content row starts at the safe inset and is 48 px
## tall. Pickup toasts: left column under the panel. Power-up slots: right of centre under the panel.

const TEX := {
	"panel": preload("res://assets/ui/hud_new/hud_top_panel.png"),
	"bar_frame": preload("res://assets/ui/hud_new/battery_bar_frame.png"),
	"bar_nub": preload("res://assets/ui/hud_new/battery_bar_nub.png"),
	"fill_ok": preload("res://assets/ui/hud_new/battery_bar_fill.png"),
	"fill_mid": preload("res://assets/ui/hud_new/battery_bar_fill_mid.png"),
	"fill_low": preload("res://assets/ui/hud_new/battery_bar_fill_low.png"),
	"divider": preload("res://assets/ui/hud_new/hud_divider.png"),
	"coin": preload("res://assets/ui/hud_new/icon_coin.png"),
	"battery": preload("res://assets/ui/hud_new/icon_battery.png"),
	"level": preload("res://assets/ui/hud_new/icon_level.png"),
	"slot": preload("res://assets/ui/hud_new/powerup_slot_frame.png"),
	"ring": preload("res://assets/ui/hud_new/powerup_timer_ring.png"),
}
## PowerUp.Type id -> icon (0 magnet, 1 shield, 2 double coins, 3 extra life, 5 speed boost; 4 removed).
const PU_ICON := {
	0: preload("res://assets/ui/hud_new/powerup_magnet.png"),
	1: preload("res://assets/ui/hud_new/powerup_shield.png"),
	2: preload("res://assets/ui/hud_new/powerup_doublecoins.png"),
	3: preload("res://assets/ui/hud_new/powerup_extralife.png"),
	5: preload("res://assets/ui/hud_new/powerup_speedboost.png"),
}
const PU_NAME := {0: "MAGNET", 1: "SHIELD", 2: "2x COINS", 3: "EXTRA LIFE", 5: "SPEED BOOST"}
const PU_COL := {
	0: Color(0.5, 0.6, 1.0), 1: Color(0.55, 0.92, 1.0), 2: Color(1.0, 0.85, 0.28),
	3: Color(1.0, 0.45, 0.7), 5: Color(1.0, 0.66, 0.15),
}
const SLOT_ORDER: Array[int] = [0, 1, 2, 5, 3]
const ROW_COIN := 0
const ROW_BATT := 1
const ROW_EVENT_A := 2 ## single event row
const ROW_PITCH: float = 28.0
const ROW_COUNT := 3

const ROW_LIFE: float = 0.8 ## seconds a toast stays (fade over the last ROW_FADE)
const EVENT_LIFE: float = 1.0
const ROW_FADE: float = 0.45
const ROW_ALPHA: float = 0.85
const SLOT_SIZE: float = 56.0
const SLOT_STEP: float = 60.0
const MARGIN: float = 12.0
const PANEL_H: float = 72.0
const PANEL_ABOVE: float = 24.0 ## panel top = safe inset - 24 px (punch-hole strip)
const CONTENT_H: float = 48.0

var powerups: Node = null

var _w: float = 720.0
var _top: float = 0.0
var _panel: NinePatchRect = null
var _bat_icon: TextureRect = null
var _bat_frame: NinePatchRect = null
var _bat_fill: TextureProgressBar = null
var _bat_nub: TextureRect = null
var _bat_lbl: Label = null
var _bat_band: int = -1
var _bat_val: float = -1.0
var _lvl_bar: ColorRect = null
var _lvl_prog: float = -1.0

var _rows: Array[Control] = []
var _row_ico: Array[TextureRect] = []
var _row_lbl: Array[Label] = []
var _row_life := PackedFloat32Array()
var _row_amt := PackedFloat32Array()
var _row_dirty: Array[bool] = []

var _slots: Array[Control] = []
var _slot_ring: Array[TextureProgressBar] = []
var _slot_lbl: Array[Label] = []
var _slot_total := PackedFloat32Array()
var _slot_sec := PackedInt32Array()
var _slot_on: Array[bool] = []
var _mask: int = -1
var _t: float = 0.0
var _warm: int = 4
var _pu_ok: bool = false
var _sync_ref: Control = null


func setup(ui: CanvasLayer, refs: Dictionary, inset_top: float, view_w: float) -> void:
	_w = view_w
	_top = inset_top
	name = "HudKit"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# --- panel (behind the existing labels) ---
	_panel = NinePatchRect.new()
	_panel.name = "HudPanel"
	_panel.texture = TEX["panel"]
	_panel.patch_margin_left = 24
	_panel.patch_margin_top = 8
	_panel.patch_margin_right = 24
	_panel.patch_margin_bottom = 16
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_panel)
	ui.move_child(_panel, mini(2, ui.get_child_count() - 1))
	# --- icons / battery bar ---
	_bat_icon = _tex_rect("BatIcon", TEX["battery"], 32.0)
	_bat_frame = NinePatchRect.new()
	_bat_frame.name = "BatFrame"
	_bat_frame.texture = TEX["bar_frame"]
	_bat_frame.patch_margin_left = 12
	_bat_frame.patch_margin_top = 12
	_bat_frame.patch_margin_right = 12
	_bat_frame.patch_margin_bottom = 12
	_bat_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bat_frame)
	_bat_fill = TextureProgressBar.new()
	_bat_fill.name = "BatFill"
	_bat_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bat_fill.min_value = 0.0
	_bat_fill.max_value = 100.0
	_bat_fill.value = 100.0
	_bat_fill.fill_mode = TextureProgressBar.FILL_LEFT_TO_RIGHT
	_bat_fill.nine_patch_stretch = true
	_bat_fill.stretch_margin_left = 8
	_bat_fill.stretch_margin_top = 8
	_bat_fill.stretch_margin_right = 8
	_bat_fill.stretch_margin_bottom = 8
	_bat_fill.texture_progress = TEX["fill_ok"]
	add_child(_bat_fill)
	_bat_nub = _tex_rect("BatNub", TEX["bar_nub"], 0.0)
	_bat_nub.size = Vector2(12.0, 16.0)
	_tex_rect("CoinIcon", TEX["coin"], 28.0)
	_tex_rect("LevelIcon", TEX["level"], 28.0)
	var div := _tex_rect("Divider", TEX["divider"], 0.0)
	div.size = Vector2(4.0, 24.0)
	_lvl_bar = ColorRect.new()
	_lvl_bar.name = "LevelProgress"
	_lvl_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lvl_bar.color = Color(0.0, 0.94, 1.0, 0.9)
	_lvl_bar.size = Vector2(0.0, 3.0)
	add_child(_lvl_bar)
	# --- existing labels are reused and re-placed ---
	_bat_lbl = refs.get("battery") as Label
	_sync_ref = refs.get("sync") as Control
	# --- toast pool ---
	for i in ROW_COUNT:
		var row := Control.new()
		row.name = "Toast%d" % i
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.visible = false
		var ico := TextureRect.new()
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.size = Vector2(26.0, 26.0)
		ico.position = Vector2(0.0, 2.0)
		row.add_child(ico)
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.position = Vector2(32.0, 0.0)
		lbl.size = Vector2(340.0 if i == ROW_EVENT_A else 160.0, 28.0)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 20)
		lbl.add_theme_constant_override("outline_size", 4)
		lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.12, 0.95))
		row.add_child(lbl)
		row.size = Vector2(192.0, 28.0)
		add_child(row)
		_rows.append(row)
		_row_ico.append(ico)
		_row_lbl.append(lbl)
		_row_life.append(0.0)
		_row_amt.append(0.0)
		_row_dirty.append(false)
	_row_ico[ROW_COIN].texture = TEX["coin"]
	_row_ico[ROW_BATT].texture = TEX["battery"]
	_row_lbl[ROW_COIN].add_theme_color_override("font_color", Color(1.0, 0.85, 0.28))
	_row_lbl[ROW_BATT].add_theme_color_override("font_color", Color(0.45, 1.0, 0.6))
	# --- power-up slots ---
	for i in SLOT_ORDER.size():
		var t: int = SLOT_ORDER[i]
		var s := Control.new()
		s.name = "Slot%d" % t
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.visible = false
		s.size = Vector2(SLOT_SIZE, SLOT_SIZE + 18.0)
		var fr := TextureRect.new()
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fr.texture = TEX["slot"]
		fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fr.size = Vector2(SLOT_SIZE, SLOT_SIZE)
		s.add_child(fr)
		var ic := TextureRect.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.texture = PU_ICON[t]
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size = Vector2(38.0, 38.0)
		ic.position = Vector2(9.0, 9.0)
		s.add_child(ic)
		var ring := TextureProgressBar.new()
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.fill_mode = TextureProgressBar.FILL_CLOCKWISE
		ring.min_value = 0.0
		ring.max_value = 100.0
		ring.value = 100.0
		ring.texture_progress = TEX["ring"]
		ring.tint_progress = PU_COL[t]
		ring.scale = Vector2(SLOT_SIZE / 72.0, SLOT_SIZE / 72.0)
		s.add_child(ring)
		var tl := Label.new()
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tl.position = Vector2(-6.0, SLOT_SIZE - 2.0)
		tl.size = Vector2(SLOT_SIZE + 12.0, 20.0)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.add_theme_font_size_override("font_size", 16)
		tl.add_theme_constant_override("outline_size", 4)
		tl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.12, 0.95))
		tl.add_theme_color_override("font_color", PU_COL[t])
		s.add_child(tl)
		add_child(s)
		_slots.append(s)
		_slot_ring.append(ring)
		_slot_lbl.append(tl)
		_slot_total.append(0.0)
		_slot_sec.append(-1)
		_slot_on.append(false)
	layout(refs, inset_top)


func _tex_rect(nm: String, tex: Texture2D, side: float) -> TextureRect:
	var r := TextureRect.new()
	r.name = nm
	r.texture = tex
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if side > 0.0:
		r.size = Vector2(side, side)
	add_child(r)
	return r


func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
	if c == null:
		return
	c.anchor_left = 0.0
	c.anchor_right = 0.0
	c.anchor_top = 0.0
	c.anchor_bottom = 0.0
	c.offset_left = x
	c.offset_top = y
	c.offset_right = x + w
	c.offset_bottom = y + h
	c.grow_horizontal = Control.GROW_DIRECTION_END
	c.grow_vertical = Control.GROW_DIRECTION_END


## (Re)position everything. `top` = safe-area top inset in viewport px (0 on desktop).
func layout(refs: Dictionary, top: float) -> void:
	_top = top
	var cy: float = top + CONTENT_H * 0.5 - 2.0
	_panel.position = Vector2(0.0, top - PANEL_ABOVE)
	_panel.size = Vector2(_w, PANEL_H)
	# battery cluster (left)
	_bat_icon.position = Vector2(MARGIN, cy - 16.0)
	_bat_frame.position = Vector2(48.0, cy - 15.0)
	_bat_frame.size = Vector2(170.0, 30.0)
	_bat_fill.position = Vector2(52.0, cy - 11.0)
	_bat_fill.size = Vector2(162.0, 22.0)
	_bat_nub.position = Vector2(48.0 + 170.0 - 3.0, cy - 8.0)
	_place(refs.get("battery") as Control, 228.0, cy - 14.0, 56.0, 28.0)
	# score (centre)
	var score := refs.get("score") as Control
	_place(score, 282.0, cy - 19.0, 176.0, 38.0)
	if score != null:
		score.pivot_offset = Vector2(88.0, 19.0)
	# coins + level (right)
	get_node("CoinIcon").position = Vector2(468.0, cy - 14.0)
	_place(refs.get("coins") as Control, 500.0, cy - 14.0, 84.0, 28.0)
	get_node("Divider").position = Vector2(588.0, cy - 12.0)
	get_node("LevelIcon").position = Vector2(598.0, cy - 14.0)
	_place(refs.get("level") as Control, 628.0, cy - 14.0, 80.0, 28.0)
	_lvl_bar.position = Vector2(598.0, top + CONTENT_H - 8.0)
	# hide the old text-only elements that this HUD replaces
	for k in ["bank", "powerup"]:
		var o := refs.get(k) as Control
		if o != null:
			o.visible = false
	# messages (SYNC / BOOST / DROPZONE ...) sit just under the panel on the left
	_place(refs.get("sync") as Control, MARGIN, top + CONTENT_H + 4.0, 340.0, 28.0)
	# toast rows: fixed slots in the left column under the sync line
	var y0: float = top + CONTENT_H + 34.0
	for i in ROW_COUNT:
		_rows[i].position = Vector2(MARGIN, y0 + float(i) * ROW_PITCH)
	_mask = -1 # force slot relayout
	for lbl in [refs.get("battery"), refs.get("score"), refs.get("coins"), refs.get("level")]:
		var l := lbl as Label
		if l != null:
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	(refs.get("score") as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(refs.get("battery") as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	(refs.get("coins") as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	(refs.get("level") as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


# ---------------------------------------------------------------------------
# State pushed by Game3D every frame (cheap: only changes on thresholds)
# ---------------------------------------------------------------------------

func set_battery(value: float, vmax: float) -> void:
	var pct: float = clampf(value / maxf(vmax, 1.0) * 100.0, 0.0, 100.0)
	if absf(pct - _bat_val) >= 0.2:
		_bat_val = pct
		_bat_fill.value = pct
	var band: int = 0 if pct > 50.0 else (1 if pct > 25.0 else 2)
	if band != _bat_band:
		_bat_band = band
		match band:
			0:
				_bat_fill.texture_progress = TEX["fill_ok"]
			1:
				_bat_fill.texture_progress = TEX["fill_mid"]
			_:
				_bat_fill.texture_progress = TEX["fill_low"]
		if _bat_lbl != null:
			var col := Color(0.45, 1.0, 0.6)
			if band == 1:
				col = Color(1.0, 0.78, 0.28)
			elif band == 2:
				col = Color(1.0, 0.38, 0.32)
			_bat_lbl.add_theme_color_override("font_color", col)


func set_level_progress(p: float) -> void:
	var q: float = clampf(p, 0.0, 1.0)
	if absf(q - _lvl_prog) >= 0.01:
		_lvl_prog = q
		_lvl_bar.size.x = 100.0 * q


# ---------------------------------------------------------------------------
# Pickup feedback (pooled rows). Same-kind pickups while a row is alive are SUMMED.
# ---------------------------------------------------------------------------

func coin(n: int) -> void:
	_bump(ROW_COIN, float(n), ROW_LIFE)


func battery(pct: float) -> void:
	_bump(ROW_BATT, pct, ROW_LIFE)


func power(type: int) -> void:
	if not PU_ICON.has(type):
		return
	var i: int = ROW_EVENT_A
	_row_ico[i].texture = PU_ICON[type]
	_row_lbl[i].add_theme_color_override("font_color", PU_COL[type])
	_row_lbl[i].text = String(PU_NAME[type])
	_row_life[i] = EVENT_LIFE
	_row_dirty[i] = false
	_show_row(i)


## Non-blocking edge toast for 0.3.0-b mission completion (pooled ROW_EVENT_A, merges on queue).
func mission_toast(text: String = "Mission complete — claim in menu") -> void:
	if _rows.size() <= ROW_EVENT_A:
		return
	var i: int = ROW_EVENT_A
	_row_ico[i].texture = TEX["level"]
	_row_lbl[i].add_theme_color_override("font_color", Color(0.45, 0.96, 1.0))
	_row_lbl[i].text = text
	_row_life[i] = 2.2
	_row_dirty[i] = false
	_show_row(i)


func _bump(i: int, amt: float, life: float) -> void:
	if _row_life[i] > 0.0:
		_row_amt[i] += amt
	else:
		_row_amt[i] = amt
	_row_life[i] = life
	_row_dirty[i] = true
	_show_row(i)


func _show_row(i: int) -> void:
	_rows[i].visible = true
	_rows[i].modulate.a = ROW_ALPHA


func reset() -> void:
	for i in ROW_COUNT:
		_row_life[i] = 0.0
		_rows[i].visible = false
	_mask = -1
	for i in _slot_on.size():
		_slot_on[i] = false
		_slot_total[i] = 0.0


func _fmt_pct(v: float) -> String:
	if absf(v - roundf(v)) < 0.05:
		return "%d" % int(roundf(v))
	return "%.1f" % v


func _process(delta: float) -> void:
	_t += delta
	if _warm > 0:
		_warm_glyphs()
		return
	for i in ROW_COUNT:
		var life: float = _row_life[i]
		if life <= 0.0:
			continue
		if _row_dirty[i]:
			_row_dirty[i] = false
			if i == ROW_COIN:
				var n: int = int(roundf(_row_amt[i]))
				_row_lbl[i].text = "+%d coin" % n if n == 1 else "+%d coins" % n
			elif i == ROW_BATT:
				_row_lbl[i].text = "+%s%% battery" % _fmt_pct(_row_amt[i])
		life -= delta
		_row_life[i] = life
		if life <= 0.0:
			_rows[i].visible = false
		else:
			_rows[i].modulate.a = ROW_ALPHA * clampf(life / ROW_FADE, 0.0, 1.0)
	_refresh_slots()


## Rasterise the glyphs of the two toast font sizes once, under the loading overlay, so the first
## real pickup does not hitch (alpha is almost 0 while this runs).
func _warm_glyphs() -> void:
	_warm -= 1
	var txt := "ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz 0123456789 +%.x:!"
	if _warm >= 1:
		for i in ROW_COUNT:
			_row_lbl[i].text = txt
			_rows[i].visible = true
			_rows[i].modulate.a = 0.02
		for i in _slot_lbl.size():
			_slot_lbl[i].text = "0123456789x"
			_slots[i].visible = true
			_slots[i].modulate.a = 0.02
	else:
		for i in ROW_COUNT:
			_row_lbl[i].text = ""
			_rows[i].visible = false
			_row_life[i] = 0.0
		for i in _slot_lbl.size():
			_slots[i].visible = false
			_slots[i].modulate.a = 1.0
		_mask = -1


func _refresh_slots() -> void:
	if powerups == null:
		return
	var mask: int = 0
	for i in SLOT_ORDER.size():
		var t: int = SLOT_ORDER[i]
		var rem: float = 0.0
		if t == 3:
			rem = float(powerups.get_extra_lives())
		else:
			rem = float(powerups.get_remaining(t))
		var on: bool = rem > 0.0
		if on:
			mask |= 1 << i
			if t == 3:
				if int(rem) != _slot_sec[i]:
					_slot_sec[i] = int(rem)
					_slot_lbl[i].text = "x%d" % int(rem)
				_slot_ring[i].value = 100.0
			else:
				if not _slot_on[i] or rem > _slot_total[i]:
					_slot_total[i] = rem
				var v: float = rem / maxf(_slot_total[i], 0.1) * 100.0
				if absf(v - _slot_ring[i].value) >= 0.4:
					_slot_ring[i].value = v
				var sec: int = int(ceilf(rem))
				if sec != _slot_sec[i]:
					_slot_sec[i] = sec
					_slot_lbl[i].text = "%d" % sec
				# last 2 s: blink so the end of a buff is noticed
				_slots[i].modulate.a = (0.55 + 0.45 * absf(sin(_t * 9.0))) if (rem <= 2.0 and t != 3) else 1.0
		else:
			_slot_sec[i] = -1
		_slot_on[i] = on
	if mask != _mask:
		_mask = mask
		var n: int = 0
		for i in SLOT_ORDER.size():
			if (mask >> i) & 1:
				n += 1
		var x: float = _w - MARGIN - float(n) * SLOT_STEP + (SLOT_STEP - SLOT_SIZE)
		var y: float = _top + CONTENT_H + 6.0
		for i in SLOT_ORDER.size():
			var shown: bool = ((mask >> i) & 1) == 1
			_slots[i].visible = shown
			if shown:
				_slots[i].position = Vector2(x, y)
				x += SLOT_STEP


func active_slot_types() -> Array[int]:
	var out: Array[int] = []
	for i in SLOT_ORDER.size():
		if _slot_on[i]:
			out.append(SLOT_ORDER[i])
	return out


## Screen zones (viewport px) reserved by the HUD below the panel. Used by the --qa-hud-audit check.
func zones() -> Dictionary:
	var y0: float = _top + CONTENT_H
	return {
		"panel": Rect2(0.0, 0.0, _w, y0),
		"sync": Rect2(MARGIN, y0 + 4.0, 340.0, 28.0),
		"toasts": Rect2(MARGIN, y0 + 34.0, 192.0, float(ROW_COUNT) * ROW_PITCH),
		"slots": Rect2(_w - MARGIN - float(SLOT_ORDER.size()) * SLOT_STEP, y0 + 6.0, float(SLOT_ORDER.size()) * SLOT_STEP, SLOT_SIZE + 18.0),
	}


## Rectangles of the HUD elements that are visible right now (QA).
func visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for i in ROW_COUNT:
		if _rows[i].visible and _row_life[i] > 0.0:
			out.append(Rect2(_rows[i].position, _rows[i].size))
	for i in _slots.size():
		if _slots[i].visible:
			out.append(Rect2(_slots[i].position, _slots[i].size))
	return out