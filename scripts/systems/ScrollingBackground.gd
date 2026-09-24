extends Node2D
class_name ScrollingBackground
## Loopande scrolling-väg + parallax-sidor/himmel.
## Ger illusionen att spelaren springer framåt (negativ Y) genom att
## scrolla världen nedåt (+Y) under kameran.
##
## Byt grafik senare via @export Texture2D — ingen kodändring krävs.

# ---------------------------------------------------------------------------
# Hastighet
# ---------------------------------------------------------------------------
## Bas-hastighet i px/s när ingen extern hastighet sätts
@export var base_speed: float = 380.0

## Multiplicerar all scroll (används för slow-mo / boost senare)
@export var speed_multiplier: float = 1.0

## Om true: läs speed från speed_source (t.ex. Player.speed)
@export var use_speed_source: bool = true

## Node med egenskapen `speed` (typiskt Player). Lämna tom → base_speed.
@export var speed_source_path: NodePath

## Pausar scroll (död / meny)
@export var paused: bool = false

# ---------------------------------------------------------------------------
# Segment / layout
# ---------------------------------------------------------------------------
## Höjd på ett väg-segment (måste matcha texturens tile-höjd för sömlös loop)
@export var segment_height: float = 512.0

## Antal segment i loopen (täck skärm + marginal)
@export var segment_count: int = 6

## Väg-bredd i pixlar
@export var road_width: float = 480.0

## X-centrum för vägen (0 = mitten)
@export var road_center_x: float = 0.0

# ---------------------------------------------------------------------------
# Texturer (placeholder byts ut i Inspectorn)
# ---------------------------------------------------------------------------
@export var road_texture: Texture2D
@export var side_texture: Texture2D
@export var far_texture: Texture2D

## Parallax-faktorer (1.0 = samma som vägen, lägre = längre bort)
@export var far_parallax: float = 0.18
@export var side_parallax: float = 0.48

# ---------------------------------------------------------------------------
# Runtime
# ---------------------------------------------------------------------------
## Aktuell scrollhastighet (read-only via get_scroll_speed)
var _external_speed: float = -1.0
var _scroll_road: float = 0.0
var _scroll_side: float = 0.0
var _scroll_far: float = 0.0

var _road_sprites: Array[Sprite2D] = []
var _left_sprites: Array[Sprite2D] = []
var _right_sprites: Array[Sprite2D] = []
var _far_sprites: Array[Sprite2D] = []

var _speed_source: Node = null

@onready var _far_root: Node2D = $FarLayer
@onready var _side_root: Node2D = $SideLayer
@onready var _road_root: Node2D = $RoadLayer


func _ready() -> void:
	z_index = -20
	if use_speed_source and speed_source_path != NodePath(""):
		_speed_source = get_node_or_null(speed_source_path)

	# Ladda texturer via ResourceLoader om export-fält är tomma (import-edge cases)
	if road_texture == null and ResourceLoader.exists("res://assets/environment/road_tile.png"):
		road_texture = load("res://assets/environment/road_tile.png") as Texture2D
	if side_texture == null and ResourceLoader.exists("res://assets/environment/side_tile.png"):
		side_texture = load("res://assets/environment/side_tile.png") as Texture2D
	if far_texture == null and ResourceLoader.exists("res://assets/environment/far_tile.png"):
		far_texture = load("res://assets/environment/far_tile.png") as Texture2D

	_build_layers()
	_layout_segments()
	print("[ScrollingBackground] ready road_tex=", road_texture != null,
		" segments=", _road_sprites.size(), " speed=", get_scroll_speed())


func _process(delta: float) -> void:
	if paused:
		return

	var speed: float = get_scroll_speed()
	if speed == 0.0:
		return

	# Positiv hastighet → segment rör sig +Y (bakåt förbi spelaren)
	_scroll_road += speed * delta
	_scroll_side += speed * side_parallax * delta
	_scroll_far += speed * far_parallax * delta

	_apply_loop(_road_sprites, _scroll_road, 1.0)
	_apply_loop(_left_sprites, _scroll_side, side_parallax)
	_apply_loop(_right_sprites, _scroll_side, side_parallax)
	_apply_loop(_far_sprites, _scroll_far, far_parallax)


# ===========================================================================
# Publik API
# ===========================================================================

## Override hastighet manuellt (t.ex. från Game / GameManager). -1 = stäng av override.
func set_scroll_speed(speed: float) -> void:
	_external_speed = speed


## Aktuell hastighet i px/s efter multiplikator.
func get_scroll_speed() -> float:
	var raw: float
	if _external_speed >= 0.0:
		raw = _external_speed
	elif use_speed_source and _speed_source != null:
		var from_source: Variant = _speed_source.get("speed")
		raw = float(from_source) if from_source != null else base_speed
	else:
		raw = base_speed

	# Om källan rapporterar 0 (t.ex. innan Game sätter speed), använd base_speed
	# så testscenen alltid scrollar. GameManager styr speed > 0 senare.
	if raw <= 0.0:
		raw = base_speed

	return raw * speed_multiplier


func set_paused(value: bool) -> void:
	paused = value


## Total tillryggalagd "vägsträcka" i pixlar (användbart för score senare).
func get_distance_scrolled() -> float:
	return _scroll_road


# ===========================================================================
# Uppbyggnad
# ===========================================================================

func _build_layers() -> void:
	_clear_children(_far_root)
	_clear_children(_side_root)
	_clear_children(_road_root)
	_far_sprites.clear()
	_left_sprites.clear()
	_right_sprites.clear()
	_road_sprites.clear()

	# Fallback-färger om textur saknas (byte-säkert i editor utan assets)
	var road_tex: Texture2D = road_texture if road_texture else _make_color_texture(
		Color(0.22, 0.24, 0.30), int(road_width), int(segment_height)
	)
	var side_tex: Texture2D = side_texture if side_texture else _make_color_texture(
		Color(0.20, 0.45, 0.25), 160, int(segment_height)
	)
	var far_tex: Texture2D = far_texture if far_texture else _make_color_texture(
		Color(0.12, 0.14, 0.22), 720, int(segment_height)
	)

	for i in segment_count:
		# Far (himmel / avlägsen mark)
		var far := _make_sprite(far_tex, _far_root)
		far.centered = true
		_far_sprites.append(far)

		# Sidor
		var left := _make_sprite(side_tex, _side_root)
		left.centered = true
		left.flip_h = true
		_left_sprites.append(left)

		var right := _make_sprite(side_tex, _side_root)
		right.centered = true
		_right_sprites.append(right)

		# Väg med lane-markörer i texturen
		var road := _make_sprite(road_tex, _road_root)
		road.centered = true
		_road_sprites.append(road)


func _layout_segments() -> void:
	# Placera segment i en vertikal stapel uppåt (framåt = -Y)
	var half_stack: float = (segment_count * segment_height) * 0.5
	var start_y: float = -half_stack + segment_height * 0.5

	var side_w: float = 200.0
	if side_texture:
		side_w = float(side_texture.get_width())
	var road_half: float = road_width * 0.5
	var left_x: float = road_center_x - road_half - side_w * 0.5
	var right_x: float = road_center_x + road_half + side_w * 0.5

	for i in segment_count:
		var y: float = start_y + i * segment_height

		if i < _far_sprites.size():
			_far_sprites[i].position = Vector2(road_center_x, y)
			# Stretch far layer slightly for full-bleed sky
			if far_texture:
				var fw: float = float(far_texture.get_width())
				if fw > 0.0:
					_far_sprites[i].scale.x = maxf(720.0 / fw, 1.0)

		if i < _left_sprites.size():
			_left_sprites[i].position = Vector2(left_x, y)
		if i < _right_sprites.size():
			_right_sprites[i].position = Vector2(right_x, y)

		if i < _road_sprites.size():
			_road_sprites[i].position = Vector2(road_center_x, y)
			# Skala vägen till road_width om texturen har annan bredd
			if road_texture:
				var tex_w: float = float(road_texture.get_width())
				if tex_w > 0.0 and absf(tex_w - road_width) > 0.5:
					_road_sprites[i].scale.x = road_width / tex_w


func _apply_loop(sprites: Array[Sprite2D], scroll_amount: float, _parallax: float) -> void:
	if sprites.is_empty():
		return

	var total_height: float = segment_count * segment_height
	# Normalisera scroll inom en stack-höjd
	var offset: float = fposmod(scroll_amount, segment_height)

	# Bas-Y för första segmentet (samma layout som _layout_segments)
	var half_stack: float = total_height * 0.5
	var base_y: float = -half_stack + segment_height * 0.5

	for i in sprites.size():
		var y: float = base_y + i * segment_height + offset
		# Om segment glidit för långt ned → wrap uppåt
		# (offset sköter redan sömlös period; extra wrap för säkerhet)
		while y > base_y + total_height - segment_height * 0.5:
			y -= total_height
		sprites[i].position.y = y


func _make_sprite(tex: Texture2D, parent: Node2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.visible = true
	s.modulate = Color.WHITE
	parent.add_child(s)
	return s


func _clear_children(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


func _make_color_texture(color: Color, width: int, height: int) -> Texture2D:
	var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
	img.fill(color)
	return ImageTexture.create_from_image(img)
