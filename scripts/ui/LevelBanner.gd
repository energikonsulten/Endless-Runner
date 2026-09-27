extends CanvasLayer
class_name LevelBanner
## Premium cyberpunk run banners (level, power-up, near-miss, combo).

@onready var _label: Label = $Center/Label

@export var display_seconds: float = 1.05
@export var fade_seconds: float = 0.18

var _tween: Tween
var _styled: bool = false


func _ready() -> void:
	visible = false
	if _label:
		_label.modulate.a = 0.0
		_style_label()


func _style_label() -> void:
	if _label == null or _styled:
		return
	_styled = true
	_label.add_theme_font_size_override("font_size", 48)
	_label.add_theme_color_override("font_color", Color(0.55, 0.98, 1.0, 1.0))
	_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.0, 0.15, 0.95))
	_label.add_theme_color_override("font_outline_color", Color(0.15, 0.05, 0.35, 0.95))
	_label.add_theme_constant_override("outline_size", 8)
	_label.add_theme_constant_override("shadow_offset_x", 2)
	_label.add_theme_constant_override("shadow_offset_y", 3)


## One boot frame per string so the size-48 outline atlas exists before the run.
func prewarm_draw(text: String) -> void:
	if _label == null:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
	_style_label()
	_label.text = text
	_label.scale = Vector2.ONE
	_label.modulate.a = 1.0
	visible = true


func prewarm_hide() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
	visible = false
	if _label:
		_label.text = ""
		_label.modulate.a = 0.0


## Visa "Level X" (eller valfri text).
func show_level(level: int) -> void:
	show_message("LVL%d" % level)


func show_message(text: String) -> void:
	if _label == null:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()

	_style_label()
	# Tone color by keyword
	var col := Color(0.55, 0.98, 1.0, 1.0)
	var u := text.to_upper()
	if u.contains("NEAR") or u.contains("MISS"):
		col = Color(1.0, 0.85, 0.25)
	elif u.contains("CREDIT") or u.contains("SYNC") or u.contains("OVERCLOCK"):
		col = Color(1.0, 0.9, 0.2)
	elif u.contains("DROP") or u.contains("UNDER"):
		col = Color(1.0, 0.25, 0.7)
	elif u.contains("SHIELD") or u.contains("AEGIS") or u.contains("MAG"):
		col = Color(0.35, 1.0, 0.65)
	elif u.contains("DEATH") or u.contains("FAIL"):
		col = Color(1.0, 0.3, 0.35)
	_label.add_theme_color_override("font_color", col)

	_label.text = text
	visible = true
	_label.modulate.a = 0.0
	_label.scale = Vector2(0.78, 0.78)

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_label, "modulate:a", 1.0, fade_seconds)
	_tween.tween_property(_label, "scale", Vector2(1.05, 1.05), fade_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.set_parallel(false)
	_tween.tween_property(_label, "scale", Vector2.ONE, 0.08)
	_tween.tween_interval(display_seconds)
	_tween.tween_property(_label, "modulate:a", 0.0, fade_seconds)
	_tween.tween_callback(func () -> void:
		visible = false
	)
