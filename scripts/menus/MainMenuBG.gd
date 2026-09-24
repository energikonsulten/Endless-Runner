extends Control
class_name MainMenuBG
## Living Main Menu background: Casual art + slow drift/zoom + soft particles.
## Mobile-friendly (one texture draw + lightweight particle dots).

const BG_PATHS: PackedStringArray = [
	"res://assets/ui/main_menu_bg.jpg",
	"res://assets/ui/Main_menu_BG.jpg",
	"res://assets/ui/main_menu_bg.png",
]

@export var bg_texture: Texture2D
## Slow Ken Burns zoom (1.0 = none)
@export var zoom_min: float = 1.04
@export var zoom_max: float = 1.12
@export var zoom_period_sec: float = 14.0
## Slow drift in pixels at full size
@export var drift_px: float = 22.0
@export var drift_period_sec: float = 12.0
## Soft particles
@export var dust_count: int = 40
@export var rain_count: int = 30
## Soft side darken — keep low so art shows through
@export var side_vignette: float = 0.16
@export var bottom_vignette: float = 0.12

var _tex: Texture2D
var _t: float = 0.0
var _dust: Array[Dictionary] = []
var _rain: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_texture()
	_rebuild_particles()
	set_process(true)
	resized.connect(_on_resized)
	queue_redraw()
	print("[MainMenuBG] texture=", _tex != null, " size=", size)


func _on_resized() -> void:
	_rebuild_particles()
	queue_redraw()


func _load_texture() -> void:
	if bg_texture != null:
		_tex = bg_texture
		return
	for p in BG_PATHS:
		if ResourceLoader.exists(p):
			var res := load(p)
			if res is Texture2D:
				_tex = res as Texture2D
				return
	push_warning("[MainMenuBG] no background texture found under assets/ui/")


func _rebuild_particles() -> void:
	_dust.clear()
	_rain.clear()
	var w: float = maxf(size.x, 2.0)
	var h: float = maxf(size.y, 2.0)
	for i in dust_count:
		_dust.append({
			"p": Vector2(randf() * w, randf() * h),
			"r": randf_range(1.2, 3.2),
			"sp": Vector2(randf_range(-12.0, 12.0), randf_range(-18.0, -6.0)),
			"a": randf_range(0.15, 0.55),
			"c": 0 if randf() > 0.45 else 1, # cyan / magenta
			"ph": randf() * TAU,
		})
	for i in rain_count:
		_rain.append({
			"p": Vector2(randf() * w, randf() * h),
			"sp": randf_range(90.0, 200.0),
			"len": randf_range(8.0, 18.0),
			"a": randf_range(0.08, 0.28),
		})


func _process(delta: float) -> void:
	_t += delta
	var w: float = maxf(size.x, 2.0)
	var h: float = maxf(size.y, 2.0)
	for d in _dust:
		var p: Vector2 = d["p"]
		var sp: Vector2 = d["sp"]
		p += sp * delta
		p.x += sin(_t * 1.3 + float(d["ph"])) * 6.0 * delta
		if p.y < -10.0:
			p.y = h + 10.0
			p.x = randf() * w
		if p.x < -10.0:
			p.x = w + 10.0
		if p.x > w + 10.0:
			p.x = -10.0
		d["p"] = p
	for r in _rain:
		var rp: Vector2 = r["p"]
		rp.y += float(r["sp"]) * delta
		rp.x += sin(_t * 2.0 + rp.x * 0.02) * 10.0 * delta
		if rp.y > h + 20.0:
			rp.y = -20.0
			rp.x = randf() * w
		r["p"] = rp
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 2.0 or h < 2.0:
		return

	# Fallback solid night if texture missing
	if _tex == null:
		draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.03, 0.1), true)
	else:
		_draw_living_bg(w, h)

	_draw_particles()
	_draw_ui_readability_overlay(w, h)
	# Top neon accent — cyan/magenta pulse (existing bars, living city)
	var cyan_a: float = 0.68 + 0.24 * (0.5 + 0.5 * sin(_t * 2.4))
	var mag_a: float = 0.28 + 0.22 * (0.5 + 0.5 * sin(_t * 2.4 + 1.4))
	draw_rect(Rect2(0, 0, w, 5.0), Color(0.25, 0.95, 1.0, cyan_a), true)
	draw_rect(Rect2(0, 5.0, w, 2.0), Color(1.0, 0.2, 0.7, mag_a), true)


func _draw_living_bg(w: float, h: float) -> void:
	var tw: float = float(_tex.get_width())
	var th: float = float(_tex.get_height())
	if tw < 1.0 or th < 1.0:
		return

	# Cover-scale then Ken Burns zoom
	var base_scale: float = maxf(w / tw, h / th)
	var zoom_t: float = 0.5 + 0.5 * sin(_t * TAU / maxf(zoom_period_sec, 1.0))
	var zoom: float = lerpf(zoom_min, zoom_max, zoom_t)
	var s: float = base_scale * zoom
	var dw: float = tw * s
	var dh: float = th * s

	# Slow drift — keep character bias slightly left/center (typical hero placement)
	var drift_t: float = _t * TAU / maxf(drift_period_sec, 1.0)
	var ox: float = (w - dw) * 0.42 + sin(drift_t) * drift_px
	var oy: float = (h - dh) * 0.35 + cos(drift_t * 0.85) * (drift_px * 0.55)

	var dest := Rect2(ox, oy, dw, dh)
	draw_texture_rect(_tex, dest, false)

	# Cyan night grade — slight contrast so neon city reads through glass
	draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.12, 0.26, 0.08), true)
	# Mild top/bottom darken only (UI anchors), hero stays clear
	_draw_v_fade(Rect2(0, 0, w, h * 0.16), Color(0, 0, 0, 0.18), Color(0, 0, 0, 0.0))
	_draw_v_fade(Rect2(0, h * 0.78, w, h * 0.22), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.22))


func _draw_particles() -> void:
	for d in _dust:
		var col := Color(0.40, 0.98, 1.0, float(d["a"])) if int(d["c"]) == 0 else Color(1.0, 0.32, 0.90, float(d["a"]))
		# Pulse alpha
		col.a *= 0.65 + 0.35 * sin(_t * 3.0 + float(d["ph"]))
		draw_circle(d["p"] as Vector2, float(d["r"]), col)
	for r in _rain:
		var p: Vector2 = r["p"]
		var a: float = float(r["a"])
		draw_line(p, p + Vector2(1.2, float(r["len"])), Color(0.6, 0.9, 1.0, a), 1.1, true)


func _draw_ui_readability_overlay(w: float, h: float) -> void:
	# Light side vignettes — center stays open for character art
	var sw: float = w * 0.10
	draw_rect(Rect2(0, 0, sw, h), Color(0, 0, 0, side_vignette * 0.45), true)
	draw_rect(Rect2(w - sw, 0, sw, h), Color(0, 0, 0, side_vignette * 0.50), true)
	# Minimal plate — glass panel handles most readability
	var plate := Rect2(w * 0.16, h * 0.12, w * 0.68, h * 0.76)
	draw_rect(plate, Color(0.02, 0.03, 0.08, 0.06), true)
	# Soft bottom edge for notched phones
	draw_rect(Rect2(0, h * 0.90, w, h * 0.10), Color(0, 0, 0, bottom_vignette * 0.4), true)


func _draw_v_fade(rect: Rect2, top: Color, bottom: Color) -> void:
	var steps: int = 8
	var sh: float = rect.size.y / float(steps)
	for i in steps:
		var t: float = float(i) / float(maxi(steps - 1, 1))
		var c: Color = top.lerp(bottom, t)
		draw_rect(Rect2(rect.position.x, rect.position.y + i * sh, rect.size.x, sh + 1.0), c, true)
