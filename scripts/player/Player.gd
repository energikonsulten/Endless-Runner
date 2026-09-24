extends CharacterBody2D
## Player — 3 filer, swipe (byt fil / hoppa / rulla).
## Auto-run hanteras senare av världen/spawner; här fokuserar vi på fil + hopp + rull.

# ---------------------------------------------------------------------------
# Signaler (används av GameManager / UI senare)
# ---------------------------------------------------------------------------
signal died
signal coin_collected(amount: int)
## Emittas när sköld absorberar en träff (PowerUpController tar bort effekten).
signal shield_hit
## Emittas när extra liv förbrukas vid dödshot.
signal extra_life_used(remaining: int)

# ---------------------------------------------------------------------------
# Exporterade / justerbara värden
# ---------------------------------------------------------------------------
## Aktuell fil: 0 = vänster, 1 = mitten, 2 = höger
@export var lane: int = 1

## Världens X-positioner för de tre filerna (justeras i Game-scenen vid behov)
## Matchar 480 px bred väg: tre jämna filer (centrum −160 / 0 / +160)
@export var lane_positions: Array[float] = [-160.0, 0.0, 160.0]

## Run-hastighet i px/s (styrs av Game/GameManager).
## Används av scrolling-väg och senare hinder — INTE som CharacterBody-velocity.
@export var speed: float = 0.0

## Hopp-impuls (negativ Y = uppåt i Godot 2D)
@export var jump_force: float = -700.0

## Hur länge rullen varar (sekunder)
@export var roll_duration: float = 0.55

## Tid för mjukt filbyte (sekunder)
@export var lane_change_duration: float = 0.18

## Minsta swipe-längd i pixlar innan gesten räknas
@export var swipe_threshold: float = 48.0

## Gravity (kan senare läsas från ProjectSettings)
@export var gravity: float = 1800.0

## "swipe" | "buttons" — knappar ej UI ännu; tangentbord fungerar alltid som fallback
@export var control_scheme: String = "swipe"

## Placeholder-texturer per skin (byt till riktiga sprites senare)
@export var skin_texture_default: Texture2D
@export var skin_texture_a: Texture2D
@export var skin_texture_b: Texture2D

# ---------------------------------------------------------------------------
# Tillstånd
# ---------------------------------------------------------------------------
var is_jumping: bool = false
var is_rolling: bool = false
var current_skin_id: String = "default"

## True när spelaren är död — blockerar input och rörelse
var is_dead: bool = false

## True under level-break (paus 5/10/15) — blockerar swipe/tangenter
var controls_locked: bool = false

## True medan sköld-power-up är aktiv (sätts av PowerUpController)
var has_shield: bool = false

## Extra liv (power-up). Max 1 — se MAX_EXTRA_LIVES.
var extra_lives: int = 0
const MAX_EXTRA_LIVES: int = 1

## Kort odödlighet efter sköld/extra liv (undviker kedjedöd)
var is_invulnerable: bool = false

# ---------------------------------------------------------------------------
# Privata helpers
# ---------------------------------------------------------------------------
var _swipe_start: Vector2 = Vector2.ZERO
var _is_swiping: bool = false
## Tween:ar denna float (inte position direkt) så move_and_slide inte krockar.
var _lane_x: float = 0.0
var _lane_tween: Tween
var _roll_timer: SceneTreeTimer
var _standing_collision_size: Vector2 = Vector2(40, 56)
var _rolling_collision_size: Vector2 = Vector2(40, 28)
var _standing_collision_offset: Vector2 = Vector2(0, 0)
var _rolling_collision_offset: Vector2 = Vector2(0, 14)
var _base_sprite_modulate: Color = Color.WHITE
var _shield_pulse_tween: Tween
var _invuln_timer: float = 0.0
var _invuln_blink_tween: Tween

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _collision: CollisionShape2D = $CollisionShape2D
@onready var _pickup_area: Area2D = $PickupArea
@onready var _camera: Camera2D = $Camera2D
@onready var _shield_aura: Sprite2D = get_node_or_null("ShieldAura") as Sprite2D
@onready var _body_fallback: Polygon2D = get_node_or_null("BodyFallback") as Polygon2D
@onready var _shadow: Sprite2D = get_node_or_null("Shadow") as Sprite2D

## Y-position på banan (spelaren springer på plats; världen scrollar).
@export var ground_y: float = 52.0
## Synlig skala på sprite (portrait 720×1280)
@export var sprite_display_scale: float = 2.0


func _ready() -> void:
	add_to_group("player")
	z_index = 20
	y_sort_enabled = false

	# Starta i mittenfilen
	lane = clampi(lane, 0, lane_positions.size() - 1)
	_lane_x = lane_positions[lane]
	global_position.x = _lane_x
	global_position.y = ground_y

	# Spara normal collision om shape är RectangleShape2D
	if _collision and _collision.shape is RectangleShape2D:
		var rect := _collision.shape as RectangleShape2D
		_standing_collision_size = rect.size
		_standing_collision_offset = _collision.position

	# Aktivera kamera + pickup-area
	if _camera:
		_camera.enabled = true
		_camera.make_current()
		# Spelaren nertill, mer bana uppåt (framför)
		_camera.position = Vector2(0.0, -360.0)
		_camera.position_smoothing_enabled = false
	if _pickup_area:
		_pickup_area.monitoring = true

	if _sprite:
		_base_sprite_modulate = Color.WHITE
		_sprite.modulate = Color.WHITE
		_sprite.scale = Vector2(sprite_display_scale, sprite_display_scale)
		_sprite.z_index = 3
		_sprite.visible = true
		# Dölj fallback när textur finns
		if _body_fallback:
			_body_fallback.visible = not _sprite_has_visible_texture()
	if _shield_aura:
		_shield_aura.visible = false
	if _body_fallback:
		_body_fallback.z_index = 1

	_play_anim("run")
	# Skin appliceras av Game via apply_skin() efter SaveManager load
	print("[Player] ready pos=", global_position, " cam_current=", _camera.is_current() if _camera else false)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	_update_invulnerability(delta)

	# --- Gravity & landning ---
	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		if is_jumping:
			is_jumping = false
			if not is_rolling:
				_play_anim("run")
		# Nollställ nedåthastighet så is_on_floor() förblir stabil
		if velocity.y > 0.0:
			velocity.y = 0.0

	# Spelaren står kvar i X/Y-bas; världen scrollar (ScrollingBackground).
	# Filbyte styrs via _lane_x — inte velocity.x.
	velocity.x = 0.0

	move_and_slide()

	# Applicera mjuk fil-X + lås Y till banan (hopp använder velocity.y ovanför)
	global_position.x = _lane_x
	# Om vi landat / inte hoppar: håll ground_y så kameran inte tappar spelaren
	if not is_jumping and is_on_floor():
		ground_y = global_position.y
	elif not is_jumping and global_position.y > ground_y + 2.0:
		# Nödfall: föll genom golv → snäpp tillbaka
		global_position.y = ground_y
		velocity.y = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or controls_locked:
		return

	# --- Touch / mus: swipe ---
	# control_scheme "buttons" sparas redan; on-screen-knappar kommer senare.
	# Tills dess fungerar swipe + tangentbord alltid.
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		var fake := InputEventScreenTouch.new()
		fake.pressed = mb.pressed
		fake.position = mb.position
		_handle_touch(fake)
	elif event is InputEventScreenDrag:
		pass
	elif event is InputEventMouseMotion and _is_swiping and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		pass

	# --- Tangentbord (utveckling / fallback, alltid på) ---
	if event.is_pressed() and not event.is_echo():
		if event is InputEventKey:
			var key := event as InputEventKey
			match key.physical_keycode:
				KEY_A, KEY_LEFT:
					change_lane(-1)
				KEY_D, KEY_RIGHT:
					change_lane(1)
				KEY_W, KEY_UP, KEY_SPACE:
					jump()
				KEY_S, KEY_DOWN:
					roll()


# ===========================================================================
# Swipe
# ===========================================================================

func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_swipe_start = event.position
		_is_swiping = true
	elif _is_swiping:
		_is_swiping = false
		_resolve_swipe(event.position - _swipe_start)


func _resolve_swipe(delta: Vector2) -> void:
	if delta.length() < swipe_threshold:
		return

	# Dominant axel avgör gesten
	if absf(delta.x) > absf(delta.y):
		# Horisontell: byt fil
		change_lane(1 if delta.x > 0.0 else -1)
	else:
		# Vertikal: hoppa / rulla
		if delta.y < 0.0:
			jump()
		else:
			roll()


# ===========================================================================
# Rörelse-API
# ===========================================================================

## Byt fil. direction: -1 = vänster, +1 = höger.
func change_lane(direction: int) -> void:
	if is_dead or is_rolling:
		return

	var target_lane: int = clampi(lane + direction, 0, lane_positions.size() - 1)
	if target_lane == lane:
		return

	lane = target_lane
	_tween_to_lane(lane)
	_audio_play("lane")


func _tween_to_lane(target_lane: int) -> void:
	var target_x: float = lane_positions[target_lane]

	if _lane_tween != null and is_instance_valid(_lane_tween) and _lane_tween.is_running():
		_lane_tween.kill()

	# Tween:a helper-värdet; _physics_process skriver det till position.x
	_lane_tween = create_tween()
	_lane_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_lane_tween.tween_property(self, "_lane_x", target_x, lane_change_duration)


## Hoppa om spelaren står på marken och inte rullar.
func jump() -> void:
	if is_dead or is_jumping or is_rolling:
		return
	if not is_on_floor():
		return

	velocity.y = jump_force
	is_jumping = true
	_play_anim("jump")
	_audio_play("jump")


## Rulla/slide — sänker collision tillfälligt (för ObstacleHigh senare).
func roll() -> void:
	if is_dead or is_jumping or is_rolling:
		return
	if not is_on_floor():
		return

	is_rolling = true
	_apply_roll_collision(true)
	_play_anim("roll")
	_audio_play("roll")

	# Avbryt ev. tidigare rull-timer
	_roll_timer = get_tree().create_timer(roll_duration)
	await _roll_timer.timeout

	# Om vi dog under rullen — lämna state orörd
	if is_dead:
		return

	is_rolling = false
	_apply_roll_collision(false)
	if is_on_floor() and not is_jumping:
		_play_anim("run")


func _apply_roll_collision(rolling: bool) -> void:
	if not (_collision.shape is RectangleShape2D):
		return

	# Duplicera shape så vi inte muterar delad resource
	var rect := (_collision.shape as RectangleShape2D).duplicate() as RectangleShape2D
	if rolling:
		rect.size = _rolling_collision_size
		_collision.position = _rolling_collision_offset
		if _sprite:
			_sprite.scale = Vector2(sprite_display_scale * 1.15, sprite_display_scale * 0.55)
			_sprite.position.y = 14.0
		if _shadow:
			_shadow.scale = Vector2(2.6, 1.2)
	else:
		rect.size = _standing_collision_size
		_collision.position = _standing_collision_offset
		if _sprite:
			_sprite.scale = Vector2(sprite_display_scale, sprite_display_scale)
			_sprite.position.y = 0.0
		if _shadow:
			_shadow.scale = Vector2(2.2, 1.6)
	_collision.shape = rect


# ===========================================================================
# Publik API för GameManager / hinder / mynt
# ===========================================================================

## Anropas vid hinderträff.
## Prioritet: invuln → sköld → extra liv → död.
func kill() -> void:
	if is_dead:
		return
	if is_invulnerable:
		return

	# --- Sköld: tål 1 träff ---
	if has_shield:
		_consume_shield_hit()
		return

	# --- Extra liv: fortsätt run, kort invulnerability ---
	if extra_lives > 0:
		_consume_extra_life()
		return

	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event("player_kill_final", {
			"lane": lane,
			"had_shield": has_shield,
			"extra_lives": extra_lives,
		})
	is_dead = true
	controls_locked = false
	has_shield = false
	_set_shield_visual(false)
	is_invulnerable = false
	extra_lives = 0
	is_jumping = false
	is_rolling = false
	velocity = Vector2.ZERO
	_play_anim("idle")
	_try_vibrate(80)
	_audio_play("death")
	died.emit()


## Ge +1 extra liv om under max. Returnerar true om livet lades till.
func add_extra_life() -> bool:
	if is_dead:
		return false
	if extra_lives >= MAX_EXTRA_LIVES:
		print("[Player] Extra liv redan max (", MAX_EXTRA_LIVES, ")")
		return false
	extra_lives += 1
	print("[Player] Extra liv: ", extra_lives, "/", MAX_EXTRA_LIVES)
	return true


func get_extra_lives() -> int:
	return extra_lives


func clear_extra_lives() -> void:
	extra_lives = 0


## Återuppliva efter död (t.ex. rewarded-annons "extra liv").
## Ger kort invulnerability så spelaren inte dör direkt igen.
func revive_from_ad(invuln_seconds: float = 2.0) -> void:
	is_dead = false
	controls_locked = false
	has_shield = false
	_set_shield_visual(false)
	is_jumping = false
	is_rolling = false
	velocity = Vector2.ZERO
	_play_anim("run")
	start_invulnerability(invuln_seconds)
	print("[Player] revive_from_ad — invuln ", invuln_seconds, "s")


func _consume_extra_life() -> void:
	extra_lives = maxi(extra_lives - 1, 0)
	start_invulnerability(1.6)
	_try_vibrate(50)
	extra_life_used.emit(extra_lives)
	print("[Player] Extra liv förbrukat — kvar: ", extra_lives)


func _try_vibrate(ms: int = 40) -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm and sm.has_method("try_vibrate"):
		sm.try_vibrate(ms)


func _audio_play(kind: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	match kind:
		"jump":
			if am.has_method("play_jump"):
				am.play_jump()
		"roll":
			if am.has_method("play_roll"):
				am.play_roll()
		"lane":
			if am.has_method("play_lane"):
				am.play_lane()
		"death":
			if am.has_method("play_death"):
				am.play_death()
		_:
			if am.has_method("play_sfx_by_name"):
				am.play_sfx_by_name(kind)


## Kort odödlighet + blink (efter sköld/extra liv).
func start_invulnerability(duration: float = 1.5) -> void:
	is_invulnerable = true
	_invuln_timer = duration
	if _sprite:
		if _invuln_blink_tween != null and is_instance_valid(_invuln_blink_tween):
			_invuln_blink_tween.kill()
		_invuln_blink_tween = create_tween()
		_invuln_blink_tween.set_loops()
		_invuln_blink_tween.tween_property(_sprite, "modulate:a", 0.35, 0.08)
		_invuln_blink_tween.tween_property(_sprite, "modulate:a", 1.0, 0.08)


func _update_invulnerability(delta: float) -> void:
	if not is_invulnerable:
		return
	_invuln_timer -= delta
	if _invuln_timer <= 0.0:
		is_invulnerable = false
		_invuln_timer = 0.0
		if _invuln_blink_tween != null and is_instance_valid(_invuln_blink_tween):
			_invuln_blink_tween.kill()
		if _sprite:
			# Behåll sköld-färg om sköld fortfarande aktiv
			if has_shield:
				_sprite.modulate = Color(0.65, 0.9, 1.4, 1.0)
			else:
				_sprite.modulate = _base_sprite_modulate


## Aktivera/avaktivera sköld-visning (PowerUpController).
func set_shield_active(active: bool) -> void:
	has_shield = active
	_set_shield_visual(active)
	if not active and _shield_pulse_tween != null and is_instance_valid(_shield_pulse_tween):
		_shield_pulse_tween.kill()


func _consume_shield_hit() -> void:
	has_shield = false
	_set_shield_visual(false)
	# Kort flash + invuln så nästa hinder inte tar extra liv omedelbart
	if _sprite:
		var tw := create_tween()
		tw.tween_property(_sprite, "modulate", Color(2.0, 2.0, 2.0, 1.0), 0.05)
		tw.tween_property(_sprite, "modulate", _base_sprite_modulate, 0.15)
	start_invulnerability(0.9)
	_try_vibrate(30)
	shield_hit.emit()
	print("[Player] Sköld absorberade träff")


func _set_shield_visual(active: bool) -> void:
	if _shield_aura:
		_shield_aura.visible = active
		if active:
			_shield_aura.modulate = Color(0.5, 0.9, 1.5, 0.9)
			if _shield_pulse_tween != null and is_instance_valid(_shield_pulse_tween):
				_shield_pulse_tween.kill()
			_shield_pulse_tween = create_tween()
			_shield_pulse_tween.set_loops()
			_shield_pulse_tween.tween_property(_shield_aura, "scale", Vector2(1.15, 1.15), 0.45)
			_shield_pulse_tween.tween_property(_shield_aura, "scale", Vector2(1.0, 1.0), 0.45)
	if _sprite:
		if active:
			_sprite.modulate = Color(0.65, 0.9, 1.4, 1.0)
		else:
			_sprite.modulate = _base_sprite_modulate


## Lås/lås upp kontroller (level-break, cutscenes).
func set_controls_locked(locked: bool) -> void:
	controls_locked = locked
	if locked:
		_is_swiping = false


## Från SaveManager control_type.
func set_control_scheme(scheme: String) -> void:
	if scheme != "swipe" and scheme != "buttons":
		scheme = "swipe"
	control_scheme = scheme
	print("[Player] control_scheme=", control_scheme)


## Byt skin (placeholder: färg + textur). Anropas från Game / SkinSelect.
func apply_skin(skin_id: String) -> void:
	current_skin_id = skin_id if not skin_id.is_empty() else "default"
	# Behåll ljus modulate — mörka tintar gjorde spelaren osynlig på asfalten.
	var mod: Color = SkinCatalog.get_modulate(current_skin_id)
	mod = Color(
		clampf(mod.r * 1.15, 0.0, 1.5),
		clampf(mod.g * 1.15, 0.0, 1.5),
		clampf(mod.b * 1.15, 0.0, 1.5),
		1.0
	)
	_base_sprite_modulate = mod

	var tex: Texture2D = _texture_for_skin(current_skin_id)
	if tex == null:
		tex = _load_texture_fallback(current_skin_id)
	if tex and _sprite and _sprite.sprite_frames:
		_replace_sprite_frames_texture(tex)
		if _body_fallback:
			_body_fallback.visible = false
	elif _body_fallback:
		_body_fallback.visible = true
		_body_fallback.color = Color(0.2, 0.9, 1.0, 1.0)

	if _sprite:
		_sprite.scale = Vector2(sprite_display_scale, sprite_display_scale)
		_sprite.visible = true

	if has_shield:
		_set_shield_visual(true)
	elif is_invulnerable:
		pass
	elif _sprite:
		_sprite.modulate = _base_sprite_modulate

	print("[Player] skin: ", current_skin_id, " tex=", tex != null)


func _sprite_has_visible_texture() -> bool:
	if _sprite == null or _sprite.sprite_frames == null:
		return false
	var frames: SpriteFrames = _sprite.sprite_frames
	if not frames.has_animation(&"run"):
		return false
	if frames.get_frame_count(&"run") <= 0:
		return false
	var tex: Texture2D = frames.get_frame_texture(&"run", 0)
	return tex != null


func _load_texture_fallback(skin_id: String) -> Texture2D:
	var path := "res://assets/player/skin_default.png"
	match skin_id:
		"skin_a":
			path = "res://assets/player/skin_a.png"
		"skin_b":
			path = "res://assets/player/skin_b.png"
		"default":
			path = "res://assets/player/skin_default.png"
		_:
			path = "res://assets/player/placeholder.png"
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res as Texture2D
	# Sista utväg: generera cyan kropp i runtime
	var img := Image.create(48, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(8, 56):
		for x in range(12, 36):
			img.set_pixel(x, y, Color(0.15, 0.85, 1.0, 1.0))
	return ImageTexture.create_from_image(img)


func get_current_skin_id() -> String:
	return current_skin_id


func _texture_for_skin(skin_id: String) -> Texture2D:
	match skin_id:
		"skin_a":
			return skin_texture_a if skin_texture_a else skin_texture_default
		"skin_b":
			return skin_texture_b if skin_texture_b else skin_texture_default
		_:
			return skin_texture_default


## Uppdaterar alla animationers frame-textur (enkel placeholder-pipeline).
func _replace_sprite_frames_texture(tex: Texture2D) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var frames: SpriteFrames = _sprite.sprite_frames
	var anim_names: PackedStringArray = frames.get_animation_names()
	for anim in anim_names:
		var count: int = frames.get_frame_count(anim)
		for i in count:
			frames.set_frame(anim, i, tex)
	# Starta om aktuell anim så texturen syns
	var cur: StringName = _sprite.animation
	if frames.has_animation(cur):
		_sprite.play(cur)


## Anropas av mynt / pickups. amount default 1.
func collect_coin(amount: int = 1) -> void:
	if is_dead:
		return
	coin_collected.emit(amount)


## Sätt lane X-positioner (t.ex. från Game-scenen vid start).
func set_lane_positions(positions: Array[float]) -> void:
	if positions.size() < 3:
		push_warning("Player.set_lane_positions: förväntar minst 3 filer")
		return
	lane_positions = positions
	lane = clampi(lane, 0, lane_positions.size() - 1)
	_lane_x = lane_positions[lane]
	global_position.x = _lane_x


func _play_anim(anim_name: StringName) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if not _sprite.sprite_frames.has_animation(anim_name):
		return
	if _sprite.animation != anim_name or not _sprite.is_playing():
		_sprite.play(anim_name)
