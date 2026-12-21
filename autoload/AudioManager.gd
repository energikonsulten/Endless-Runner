extends Node
## Autoload: cyberpunk music + SFX for Endless Runner.
## Buses: Music / SFX / UI. Respects SaveManager.sound_enabled.
## Per-category volume offsets (Options) + coin combo pitch ladder.

signal music_started
signal sfx_played(sfx_name: String)

# --- Asset paths ---
const PATH_MUSIC_DEFAULT := "res://assets/audio/music_loop.wav"
const PATH_MUSIC_MENU := "res://assets/audio/music_menu.wav"
const PATH_MUSIC_LVL1 := "res://assets/audio/music/lvl_01.ogg"
const PATH_MUSIC_LVL5 := "res://assets/audio/music/lvl_05.ogg"
const PATH_MUSIC_LVL10 := "res://assets/audio/music/lvl_10.ogg"
const PATH_MUSIC_UG := "res://assets/audio/music_underground.wav"
const PATH_JUMP := "res://assets/audio/jump.wav"
const PATH_ROLL := "res://assets/audio/roll.wav"
const PATH_LANE := "res://assets/audio/lane.wav"
const PATH_COIN := "res://assets/audio/coin.wav"
const PATH_COIN_HIGH := "res://assets/audio/coin_high.wav"
## Battery pickup (art drop). Falls back to coin.wav if missing.
const PATH_BATTERY := "res://assets/audio/sfx_battery_pickup.ogg"
const PATH_BATTERY_HIGH := "res://assets/audio/battery_high.wav"
const PATH_BATTERY_LOW_WARN := "res://assets/audio/sfx_battery_low_warn.ogg"
const PATH_POWERUP := "res://assets/audio/powerup.wav"
## Speedboost activate/whoosh + expire (art drop). Falls back to powerup.wav if missing.
const PATH_SPEEDBOOST := "res://assets/audio/sfx_speedboost_whoosh.ogg"
const PATH_SPEEDBOOST_END := "res://assets/audio/sfx_speedboost_end.ogg"
const PATH_DEATH := "res://assets/audio/death.wav"
const PATH_ACHIEVEMENT := "res://assets/audio/achievement.wav"
const PATH_NEAR_MISS := "res://assets/audio/near_miss.wav"
const PATH_RAMP := "res://assets/audio/ramp.wav"
const PATH_DROP_UG := "res://assets/audio/drop_underground.wav"
const PATH_EXIT_UG := "res://assets/audio/exit_underground.wav"
const PATH_DROPZONE := "res://assets/audio/dropzone.wav"
const PATH_AMBIENT_UG := "res://assets/audio/ambient_underground.wav"
const PATH_LEVEL_UP := "res://assets/audio/level_up.wav"
const PATH_UI_CLICK := "res://assets/audio/ui_click.wav"
const PATH_WARN := "res://assets/audio/warn_pulse.wav"

const BUS_MASTER := "Master"
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const BUS_UI := "UI"

const SFX_POOL_SIZE := 10

## Base levels (Music sits under SFX)
@export var music_volume_db: float = -8.0
@export var sfx_volume_db: float = -5.5
@export var ui_volume_db: float = -9.0
@export var ambient_volume_db: float = -22.0

## Per-category linear multipliers 0–1 (from Options / SaveManager)
var vol_music: float = 0.85
var vol_jump: float = 0.85
var vol_roll: float = 0.85
var vol_lane: float = 0.75
var vol_coin: float = 0.9
var vol_powerup: float = 0.9
var vol_death: float = 1.0
var vol_ui: float = 0.7
var vol_ambient: float = 0.45

var _music: AudioStreamPlayer
## Second Music-bus player used only for level-stem crossfades (L5 / L10).
var _music_b: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _ui_pool: Array[AudioStreamPlayer] = []

var _streams: Dictionary = {}
var _enabled: bool = true

## Runtime music intensity (0–1) driven by Game3D
var _music_intensity: float = 0.0
var _music_pitch_target: float = 1.0
var _music_vol_offset: float = 0.0
var _underground: bool = false
var _fade_tween: Tween
var _warn_cd: float = 0.0
var _current_music_key: String = "music_lvl1"
var _coin_combo: int = 0
## Soft duck under death SFX — stream keeps playing (continue resumes same spot)
var _music_ducked: bool = false
@export var death_music_duck_db: float = 12.0
## Saved position when music is intentionally stopped (resume if needed)
var _music_resume_pos: float = -1.0
## Overlap only — not a song length. L10+ keeps looping the last stem.
const MUSIC_CROSSFADE_SEC := 1.6
## Short soft fade for menu↔run transitions (preserves seamless LoadingScreen → MainMenu).
const MENU_RUN_CROSSFADE_SEC := 0.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	_build_players()
	_load_streams()
	_sync_enabled_from_save()
	_sync_volumes_from_save()
	_apply_bus_volumes()
	# Two-frame delay so AudioServer is fully live after tree enter
	call_deferred("_boot_music")

	var sm := get_node_or_null("/root/SaveManager")
	if sm and sm.has_signal("settings_changed"):
		if not sm.settings_changed.is_connected(_on_settings_changed):
			sm.settings_changed.connect(_on_settings_changed)

	var am := get_node_or_null("/root/AchievementManager")
	if am and am.has_signal("achievement_unlocked"):
		if not am.achievement_unlocked.is_connected(_on_achievement_unlocked):
			am.achievement_unlocked.connect(_on_achievement_unlocked)

	Log.p("[AudioManager] ready driver=", AudioServer.get_driver_name(),
		" enabled=", _enabled, " music_streams=",
		int(_streams.get("music_menu") != null) + int(_streams.get("music_lvl1") != null))


var _music_watch_t: float = 0.0


func _process(delta: float) -> void:
	if _warn_cd > 0.0:
		_warn_cd = maxf(_warn_cd - delta, 0.0)
	if _music == null or not _enabled:
		return
	var fading: bool = _fade_tween != null and _fade_tween.is_valid()
	var pitch_goal: float = _music_pitch_target
	_music.pitch_scale = lerpf(_music.pitch_scale, pitch_goal, 1.0 - exp(-3.0 * delta))
	if _music_b and _music_b.playing:
		_music_b.pitch_scale = _music.pitch_scale
	# Hold a stable volume (no aggressive lerp that can race fades / death duck)
	if not fading and not _music_ducked:
		var vol_goal: float = _music_base_db() + _music_vol_offset
		if absf(_music.volume_db - vol_goal) > 0.35:
			_music.volume_db = lerpf(_music.volume_db, vol_goal, 1.0 - exp(-4.0 * delta))
	# Only recover unexpected stop — never force seek to 0 over a live run bed
	_music_watch_t += delta
	if _music_watch_t >= 0.75:
		_music_watch_t = 0.0
		if not fading and _music.stream != null and not _music.playing and not _music_ducked:
			var resume_at: float = maxf(_music_resume_pos, 0.0)
			_music.play(resume_at)
			_music_resume_pos = -1.0
			Log.p("[AudioManager] resume music key=", _current_music_key, " at=", "%.2f" % resume_at)
	# Underground ambient disabled — keep bed silent if ever started
	if _ambient and _ambient.playing:
		_ambient.stop()


func _boot_music() -> void:
	_sync_enabled_from_save()
	_sync_volumes_from_save()
	# Unmute master if settings allow sound
	var master_idx: int = AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0 and _enabled:
		AudioServer.set_bus_mute(master_idx, false)
		AudioServer.set_bus_volume_db(master_idx, 0.0)
	# Menu track on boot (Cyan District Menu)
	await get_tree().process_frame
	play_menu_music()
	# Retry once if driver wasn't ready
	if _music and not _music.playing and _enabled:
		await get_tree().create_timer(0.15).timeout
		play_menu_music()
	Log.p("[AudioManager] boot driver=", AudioServer.get_driver_name(),
		" key=", _current_music_key,
		" stream=", _music.stream != null if _music else false,
		" playing=", _music.playing if _music else false,
		" vol=", "%.1f" % (_music.volume_db if _music else 0.0),
		" loop=", _stream_loop_info(_music.stream if _music else null))


func _stream_loop_info(stream: AudioStream) -> String:
	if stream is AudioStreamWAV:
		return str((stream as AudioStreamWAV).loop_mode)
	if stream is AudioStreamOggVorbis:
		return str((stream as AudioStreamOggVorbis).loop)
	if stream is AudioStreamMP3:
		return str((stream as AudioStreamMP3).loop)
	return "n/a"


func _on_settings_changed() -> void:
	_sync_enabled_from_save()
	_sync_volumes_from_save()
	_apply_bus_volumes()
	if _enabled:
		if _music and not _music.playing:
			play_music()
	else:
		stop_music()
		if _ambient and _ambient.playing:
			_ambient.stop()


func _on_achievement_unlocked(_id: String, _title: String) -> void:
	play_achievement()


# ===========================================================================
# Buses
# ===========================================================================

func _ensure_audio_buses() -> void:
	_ensure_bus(BUS_MUSIC)
	_ensure_bus(BUS_SFX)
	_ensure_bus(BUS_UI)


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	var idx: int = AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, BUS_MASTER)


func _apply_bus_volumes() -> void:
	_set_bus_db(BUS_MUSIC, 0.0)
	_set_bus_db(BUS_SFX, 0.0)
	_set_bus_db(BUS_UI, 0.0)


func _set_bus_db(bus_name: String, db: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, db)


func set_music_volume(linear: float) -> void:
	vol_music = clampf(linear, 0.0, 1.0)
	if _music and not _music_ducked and not _is_crossfading():
		_music.volume_db = _music_base_db() + _music_vol_offset


func set_sfx_volume(linear: float) -> void:
	## Global SFX scale — multiplies into category offsets via sfx_volume_db
	sfx_volume_db = linear_to_db(clampf(linear, 0.0001, 1.0))


func set_music_volume_db(db: float) -> void:
	music_volume_db = db
	if _music and not _music_ducked and not _is_crossfading():
		_music.volume_db = _music_base_db() + _music_vol_offset


func set_sfx_volume_db(db: float) -> void:
	sfx_volume_db = db


func get_music_volume_db() -> float:
	return music_volume_db


func get_sfx_volume_db() -> float:
	return sfx_volume_db


## Category keys: music, jump, roll, lane, coin, powerup, death, ui, ambient
func set_category_volume(category: String, linear: float) -> void:
	var v: float = clampf(linear, 0.0, 1.0)
	match category:
		"music":
			vol_music = v
			if _music and not _music_ducked and not _is_crossfading():
				_music.volume_db = _music_base_db() + _music_vol_offset
		"jump":
			vol_jump = v
		"roll":
			vol_roll = v
		"lane":
			vol_lane = v
		"coin":
			vol_coin = v
		"powerup":
			vol_powerup = v
		"death":
			vol_death = v
		"ui":
			vol_ui = v
		"ambient":
			vol_ambient = v
		_:
			pass


func get_category_volume(category: String) -> float:
	match category:
		"music":
			return vol_music
		"jump":
			return vol_jump
		"roll":
			return vol_roll
		"lane":
			return vol_lane
		"coin":
			return vol_coin
		"powerup":
			return vol_powerup
		"death":
			return vol_death
		"ui":
			return vol_ui
		"ambient":
			return vol_ambient
		_:
			return 1.0


func _cat_db(linear: float, base_db: float = 0.0) -> float:
	if linear <= 0.001:
		return -80.0
	# base_db is a small trim; linear is the Options slider
	return base_db + linear_to_db(clampf(linear, 0.0001, 1.0))


func _music_base_db() -> float:
	## vol 1.0 → 0 dB, vol 0.7 → ~-3 dB — clearly audible under SFX
	if vol_music <= 0.001:
		return -80.0
	return linear_to_db(clampf(vol_music, 0.0001, 1.0))


func _sync_volumes_from_save() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm == null:
		return
	if sm.has_method("get_audio_volume"):
		for key in ["music", "jump", "roll", "lane", "coin", "powerup", "death", "ui", "ambient"]:
			set_category_volume(key, float(sm.get_audio_volume(key)))


# ===========================================================================
# Enable / mute
# ===========================================================================

func _sync_enabled_from_save() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm and sm.has_method("is_sound_enabled"):
		_enabled = bool(sm.is_sound_enabled())
	elif sm and "sound_enabled" in sm:
		_enabled = bool(sm.sound_enabled)
	else:
		_enabled = true
	if not _enabled:
		_stop_all_music_players()
		if _ambient and _ambient.playing:
			_ambient.stop()


func is_enabled() -> bool:
	return _enabled


func set_enabled(on: bool) -> void:
	_enabled = on
	if on:
		play_music()
	else:
		stop_music()
		if _ambient and _ambient.playing:
			_ambient.stop()


# ===========================================================================
# Music
# ===========================================================================

func play_music() -> void:
	play_music_key(_current_music_key if not _current_music_key.is_empty() else "music_lvl1")


func _is_crossfading() -> bool:
	return _fade_tween != null and _fade_tween.is_valid() and _music_b != null and _music_b.playing


func _kill_fade_tween() -> void:
	if _fade_tween != null:
		if _fade_tween.is_valid():
			_fade_tween.kill()
		_fade_tween = null


func play_music_key(key: String, force_restart: bool = false) -> void:
	_sync_enabled_from_save()
	if not _enabled or _music == null:
		_current_music_key = key
		return
	var stream: AudioStream = _resolve_music_stream(key)
	if stream == null:
		Log.w("[AudioManager] no stream for key=", key)
		return
	# Incoming crossfade already has this stem — snap it onto _music
	if not force_restart and _music_b and _music_b.playing and _music_b.stream == stream:
		_finish_crossfade()
	else:
		_kill_fade_tween()
		_stop_crossfade_partner()
	# Same track already playing — do NOT restart (death continue / menu double-start)
	if not force_restart and key == _current_music_key and _music.stream == stream:
		_ensure_bus(BUS_MUSIC)
		_music.bus = BUS_MUSIC
		if _music.playing:
			if not _music_ducked:
				_music.volume_db = _music_base_db() + _music_vol_offset
			return
		# Same stem was stopped — resume from saved pos if any
		var at: float = maxf(_music_resume_pos, 0.0)
		_music_resume_pos = -1.0
		_music.volume_db = _music_base_db() + _music_vol_offset
		_music.play(at)
		music_started.emit()
		return
	_kill_fade_tween()
	_music_ducked = false
	_configure_loop(stream)
	_current_music_key = key
	if _music.playing and _music.stream != stream:
		_music_resume_pos = -1.0 # switching stems — start new track at 0
		_music.stop()
	_ensure_bus(BUS_MUSIC)
	_music.stream = stream
	_music.pitch_scale = 1.0
	_music.volume_db = _music_base_db() + _music_vol_offset
	_music.bus = BUS_MUSIC
	if not _music.is_inside_tree():
		Log.w("[AudioManager] music player not in tree")
		return
	if not _music.playing or force_restart:
		_music_resume_pos = -1.0
		_music.play(0.0)
		music_started.emit()
	_music_watch_t = 0.0
	Log.p("[AudioManager] play ", key,
		" vol_db=", "%.1f" % _music.volume_db,
		" playing=", _music.playing,
		" pos=", "%.2f" % _music.get_playback_position(),
		" driver=", AudioServer.get_driver_name(),
		" bus=", _music.bus)


## Track map (surface level only — underground keeps the same stem as street).
## Casual and Hardcore share these stems. Bands are level number, not clock time:
##   L1–4  → music_lvl1
##   L5–9  → music_lvl5  (crossfade on level-up to 5)
##   L10+  → music_lvl10 (crossfade on level-up to 10, then loop forever)
func set_game_music(level: int, _underground: bool = false) -> void:
	# `_underground` ignored: no separate UG track
	var key: String = _stem_key_for_level(level)
	if key == _current_music_key:
		if _is_crossfading():
			return
		if _music and _music.playing:
			return
	var incoming: AudioStream = _resolve_music_stream(key)
	# Reverting mid-crossfade to the outgoing stem on _music — cancel crossfade cleanly.
	if _music_b and _music_b.playing and incoming != null and _music and _music.stream == incoming:
		_kill_fade_tween()
		_stop_crossfade_partner()
		_current_music_key = key
		_music.bus = BUS_MUSIC
		if not _music.playing and _enabled:
			_music.play(0.0)
		if not _music_ducked:
			_music.volume_db = _music_base_db() + _music_vol_offset
		return
	# Missing stem → keep whatever is already looping for that band (no restart).
	if not _is_crossfading() and incoming != null and _music and _music.stream == incoming and _music.playing:
		_current_music_key = key
		return
	if _should_crossfade_stems(key):
		Log.p("[AudioManager] stem change level=", level, " ", _current_music_key, "→", key, " crossfade")
		_crossfade_to_key(key, MUSIC_CROSSFADE_SEC)
		return
	if key != _current_music_key:
		Log.p("[AudioManager] stem change level=", level, " ", _current_music_key, "→", key)
	play_music_key(key)


func _stem_key_for_level(level: int) -> String:
	if level >= 10:
		return "music_lvl10"
	if level >= 5:
		return "music_lvl5"
	return "music_lvl1"


func _is_run_stem(key: String) -> bool:
	return key == "music_lvl1" or key == "music_lvl5" or key == "music_lvl10"


func _resolve_music_stream(key: String) -> AudioStream:
	var stream: AudioStream = _streams.get(key)
	if stream == null:
		stream = _streams.get("music_lvl1")
	if stream == null:
		stream = _streams.get("music")
	return stream


func _should_crossfade_stems(new_key: String) -> bool:
	if _music == null or not _music.playing:
		return false
	if not _is_run_stem(_current_music_key) or not _is_run_stem(new_key):
		return false
	if new_key == _current_music_key:
		return false
	if _music_b == null:
		return false
	var incoming: AudioStream = _resolve_music_stream(new_key)
	return incoming != null and incoming != _music.stream


func _crossfade_to_key(key: String, duration: float = MUSIC_CROSSFADE_SEC) -> void:
	_sync_enabled_from_save()
	if not _enabled or _music == null or _music_b == null:
		_current_music_key = key
		if _enabled:
			play_music_key(key)
		return
	var stream: AudioStream = _resolve_music_stream(key)
	if stream == null:
		play_music_key(key)
		return
	# If a previous crossfade is still in flight, finish it cleanly before starting the next.
	if _music_b.playing:
		_finish_crossfade()
		if key == _current_music_key and _music.stream == stream and _music.playing:
			if not _music_ducked:
				_music.volume_db = _music_base_db() + _music_vol_offset
			return
	else:
		_kill_fade_tween()
		_stop_crossfade_partner()
	if not _music.playing:
		play_music_key(key, true)
		return
	_music_ducked = false
	_configure_loop(stream)
	_current_music_key = key
	_music_resume_pos = -1.0
	_ensure_bus(BUS_MUSIC)
	_music.bus = BUS_MUSIC
	_music_b.stop()
	_music_b.stream = stream
	_music_b.pitch_scale = _music.pitch_scale
	_music_b.bus = BUS_MUSIC
	_music_b.volume_db = -80.0
	if not _music_b.is_inside_tree():
		play_music_key(key)
		return
	_music_b.play(0.0)
	var goal: float = _music_base_db() + _music_vol_offset
	var dur: float = maxf(duration, 0.05)
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(_music, "volume_db", -80.0, dur)
	_fade_tween.parallel().tween_property(_music_b, "volume_db", goal, dur)
	_fade_tween.chain().tween_callback(_finish_crossfade)


func _finish_crossfade() -> void:
	_kill_fade_tween()
	if _music_b == null:
		return
	if _music and _music.playing:
		_music.stop()
	if _music:
		_music.volume_db = -80.0
	var tmp: AudioStreamPlayer = _music
	_music = _music_b
	_music_b = tmp
	_ensure_bus(BUS_MUSIC)
	if _music_b:
		_music_b.bus = BUS_MUSIC
	if _music:
		_music.bus = BUS_MUSIC
		if _music.stream != null and not _music.playing and _enabled:
			_music.play(0.0)
		if not _music_ducked:
			_music.volume_db = _music_base_db() + _music_vol_offset
	_music_watch_t = 0.0


func _stop_crossfade_partner() -> void:
	if _music_b == null:
		return
	if _music_b.playing:
		_music_b.stop()
	_music_b.volume_db = -80.0


func _stop_all_music_players() -> void:
	if _music_b and _music_b.playing:
		_finish_crossfade()
	_kill_fade_tween()
	_music_ducked = false
	if _music and _music.playing:
		_music_resume_pos = _music.get_playback_position()
		_music.stop()
	_stop_crossfade_partner()


func play_menu_music() -> void:
	## Cyan District Menu — continues seamlessly from LoadingScreen into MainMenu;
	## uses a short soft fade when returning from an active run.
	_underground = false
	_sync_enabled_from_save()
	if not _enabled or _music == null:
		_current_music_key = "music_menu"
		return
	var menu_stream: AudioStream = _resolve_music_stream("music_menu")
	if _current_music_key == "music_menu":
		if _is_crossfading():
			return
		if _music.playing and _music.stream == menu_stream:
			if not _music_ducked:
				_music.volume_db = _music_base_db() + _music_vol_offset
			return
	if _music.playing and menu_stream != null and _music.stream != menu_stream:
		_crossfade_to_key("music_menu", MENU_RUN_CROSSFADE_SEC)
		return
	play_music_key("music_menu", false)


func play_run_music() -> void:
	## Grid Runner lvl1 — only for a *new* run (not death continue).
	## Uses a short soft fade when transitioning from menu or another live stem.
	_underground = false
	_music_intensity = 0.0
	_music_vol_offset = 0.0
	_music_ducked = false
	_music_resume_pos = -1.0
	_sync_enabled_from_save()
	if not _enabled or _music == null:
		_current_music_key = "music_lvl1"
		return
	var lvl1_stream: AudioStream = _resolve_music_stream("music_lvl1")
	if _music.playing and lvl1_stream != null:
		_crossfade_to_key("music_lvl1", MENU_RUN_CROSSFADE_SEC)
		return
	play_music_key("music_lvl1", true)


## After death / video extra life: keep the same stem + playback position.
func resume_run_music() -> void:
	_sync_enabled_from_save()
	if not _enabled or _music == null:
		return
	unduck_music(0.4)
	# Same key still loaded — ensure playing without seeking to 0
	if _music.stream != null and not _music.playing:
		var at: float = maxf(_music_resume_pos, 0.0)
		_music_resume_pos = -1.0
		_music.play(at)
	Log.p("[AudioManager] resume_run_music key=", _current_music_key,
		" pos=", "%.2f" % _music.get_playback_position())


func stop_music() -> void:
	_stop_all_music_players()


func fade_music_out(duration: float = 0.45) -> void:
	if _music_b and _music_b.playing:
		_finish_crossfade()
	if _music == null or not _music.playing:
		return
	_kill_fade_tween()
	_music_ducked = false
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(_music, "volume_db", -40.0, maxf(duration, 0.05))
	_fade_tween.tween_callback(func () -> void:
		if _music:
			_music_resume_pos = _music.get_playback_position()
			_music.stop()
			_music.volume_db = _music_base_db()
		_fade_tween = null
	)


func fade_music_in(duration: float = 0.5) -> void:
	_sync_enabled_from_save()
	if not _enabled or _music == null:
		return
	# Do not interrupt an active menu↔run or level-stem crossfade already fading in.
	if _is_crossfading():
		return
	_kill_fade_tween()
	_music_ducked = false
	# Resume without forcing a restart from 0
	play_music()
	_music.volume_db = _music_base_db() + _music_vol_offset


## Keep music playing under death SFX (no stop → no restart on continue).
func duck_music_for_death(duration: float = 0.35) -> void:
	# Snap any in-flight crossfade so death duck has one live stem
	if _music_b and _music_b.playing:
		_finish_crossfade()
	if _music == null or not _music.playing:
		return
	_kill_fade_tween()
	_music_ducked = true
	var goal: float = _music_base_db() + _music_vol_offset - maxf(death_music_duck_db, 6.0)
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(_music, "volume_db", goal, maxf(duration, 0.05))
	_fade_tween.tween_callback(func () -> void:
		_fade_tween = null
	)


func unduck_music(duration: float = 0.4) -> void:
	if _music == null:
		return
	if _music_b and _music_b.playing:
		_finish_crossfade()
	_kill_fade_tween()
	_music_ducked = false
	if not _enabled:
		return
	if _music.stream != null and not _music.playing:
		var at: float = maxf(_music_resume_pos, 0.0)
		_music_resume_pos = -1.0
		_music.play(at)
	var goal: float = _music_base_db() + _music_vol_offset
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(_music, "volume_db", goal, maxf(duration, 0.05))
	_fade_tween.tween_callback(func () -> void:
		_fade_tween = null
	)


func set_music_intensity(intensity: float) -> void:
	_music_intensity = clampf(intensity, 0.0, 1.0)
	_music_pitch_target = lerpf(1.0, 1.04, _music_intensity)
	_music_vol_offset = lerpf(0.0, 1.5, _music_intensity)


func set_underground(active: bool) -> void:
	## Underground uses the same music as surface for current level (no UG bed / ambient).
	_underground = active
	if _ambient and _ambient.playing:
		_ambient.stop()
	# Do not switch music_key or start ambient_ug


func is_underground_audio() -> bool:
	return _underground


func _start_underground_ambient() -> void:
	if _ambient == null:
		return
	var stream: AudioStream = _streams.get("ambient_ug")
	if stream == null:
		return
	if _ambient.stream != stream:
		_ambient.stream = stream
		_configure_loop(stream)
	if not _ambient.playing:
		_ambient.volume_db = -40.0
		_ambient.play()


# ===========================================================================
# Core SFX API
# ===========================================================================

func play_jump() -> void:
	_play_sfx("jump", _cat_db(vol_jump, -1.0), 0.97, 1.05)


func play_roll() -> void:
	_play_sfx("roll", _cat_db(vol_roll, -0.5), 0.96, 1.04)


func play_lane() -> void:
	_play_sfx("lane", _cat_db(vol_lane, -1.2), 0.98, 1.07)


func play_coin() -> void:
	## Classic rising pitch on streak — reset externally via set_coin_combo
	var pitch: float = 1.0 + float(_coin_combo) * 0.07
	pitch = clampf(pitch, 1.0, 1.85)
	_play_sfx_pitch("coin", _cat_db(vol_coin, -1.5), pitch)


func play_battery() -> void:
	var pitch: float = 1.0 + float(_coin_combo) * 0.06
	pitch = clampf(pitch, 1.0, 1.7)
	var key: String = "battery" if _streams.get("battery") != null else "coin"
	_play_sfx_pitch(key, _cat_db(vol_coin, -1.3), pitch)


func play_coin_combo(combo: int) -> void:
	_coin_combo = maxi(combo, 0)
	var pitch: float = 1.0 + float(_coin_combo) * 0.07
	pitch = clampf(pitch, 1.0, 1.85)
	# Alternate high sample every few picks for variety at high streak
	var key: String = "coin_high" if (_coin_combo >= 6 and _coin_combo % 2 == 0) else "coin"
	_play_sfx_pitch(key, _cat_db(vol_coin, -1.2), pitch)


func play_battery_combo(combo: int) -> void:
	_coin_combo = maxi(combo, 0)
	var pitch: float = 1.0 + float(_coin_combo) * 0.06
	pitch = clampf(pitch, 1.0, 1.7)
	var key: String = "battery"
	if _coin_combo >= 6 and _coin_combo % 2 == 0 and _streams.get("battery_high") != null:
		key = "battery_high"
	elif _streams.get("battery") == null:
		key = "coin"
	_play_sfx_pitch(key, _cat_db(vol_coin, -1.1), pitch)


func set_coin_combo(combo: int) -> void:
	_coin_combo = maxi(combo, 0)


func play_coin_high() -> void:
	_play_sfx("coin_high", _cat_db(vol_coin, -0.5), 1.12, 1.22)


func play_powerup() -> void:
	_play_sfx("powerup", _cat_db(vol_powerup, 0.5), 0.98, 1.03)


func play_speedboost() -> void:
	if _streams.get("speedboost") != null:
		_play_sfx("speedboost", _cat_db(vol_powerup, 0.4), 0.98, 1.04)
	else:
		play_powerup()


func play_speedboost_end() -> void:
	if _streams.get("speedboost_end") != null:
		_play_sfx("speedboost_end", _cat_db(vol_powerup, 0.2), 0.98, 1.03)
	else:
		play_powerup()


func play_death() -> void:
	_play_sfx("death", _cat_db(vol_death, 1.5), 0.96, 1.0)
	# Duck only — keep stem + position so video continue stays in time
	duck_music_for_death(0.35)


func play_achievement() -> void:
	_play_sfx("achievement", _cat_db(vol_powerup, 0.0))


func play_near_miss() -> void:
	_play_sfx("near_miss", _cat_db(vol_jump, 0.0), 0.98, 1.05)


func play_ramp() -> void:
	_play_sfx("ramp", _cat_db(vol_jump, 0.5), 0.96, 1.05)


func play_drop_underground() -> void:
	# One-shot only — music stem stays on the current level band.
	_play_sfx("drop_ug", _cat_db(vol_jump, -1.4), 0.97, 1.03)
	set_underground(true)


func play_exit_underground() -> void:
	_play_sfx("exit_ug", _cat_db(vol_jump, -1.2), 0.98, 1.04)
	set_underground(false)


func play_dropzone() -> void:
	_play_sfx("dropzone", _cat_db(vol_ui, -1.0), 0.97, 1.05)


func play_portal_whoosh(going_down: bool = true) -> void:
	# Short layer under drop_ug / exit_ug — reuse dropzone sting, pitched.
	if going_down:
		_play_sfx("dropzone", _cat_db(vol_jump, -3.0), 0.78, 0.88)
	else:
		_play_sfx("dropzone", _cat_db(vol_jump, -3.2), 1.12, 1.22)


func play_level_up() -> void:
	_play_sfx("level_up", _cat_db(vol_powerup, -0.5), 0.99, 1.03)


func play_ui_click() -> void:
	_play_ui("ui_click", _cat_db(vol_ui, -1.0))


func play_warn_pulse() -> void:
	# Hard-disabled: was the ~every-few-seconds glitch noise with obstacle warn
	return


func play_battery_low_warn() -> void:
	if _warn_cd > 0.0:
		return
	if _streams.get("battery_low") == null:
		return
	_warn_cd = 6.0
	_play_sfx("battery_low", _cat_db(vol_powerup, -0.5), 0.98, 1.03)


func play_sfx_by_name(sfx_name: String) -> void:
	match sfx_name:
		"jump":
			play_jump()
		"roll":
			play_roll()
		"lane":
			play_lane()
		"coin":
			play_coin()
		"coin_high":
			play_coin_high()
		"battery":
			play_battery()
		"battery_high":
			play_battery_combo(_coin_combo)
		"powerup":
			play_powerup()
		"speedboost":
			play_speedboost()
		"speedboost_end":
			play_speedboost_end()
		"death":
			play_death()
		"achievement":
			play_achievement()
		"near_miss":
			play_near_miss()
		"ramp":
			play_ramp()
		"drop_ug", "drop_underground":
			play_drop_underground()
		"exit_ug", "exit_underground":
			play_exit_underground()
		"dropzone":
			play_dropzone()
		"whoosh", "portal_whoosh":
			play_portal_whoosh(true)
		"level_up":
			play_level_up()
		"ui_click", "ui":
			play_ui_click()
		"warn", "warn_pulse":
			play_warn_pulse()
		"battery_low", "battery_low_warn":
			play_battery_low_warn()
		_:
			_play_sfx(sfx_name)


func _play_sfx(key: String, volume_db: float = 0.0, pitch_min: float = 1.0, pitch_max: float = 1.0) -> void:
	_sync_enabled_from_save()
	if not _enabled:
		return
	var stream: AudioStream = _streams.get(key)
	if stream == null:
		return
	var player := _get_free_player(_sfx_pool)
	if player == null:
		return
	player.stream = stream
	player.volume_db = volume_db + randf_range(-0.7, 0.35)
	if pitch_max > pitch_min + 0.001:
		player.pitch_scale = randf_range(pitch_min, pitch_max)
	else:
		player.pitch_scale = pitch_min * randf_range(0.99, 1.01)
	player.play()
	sfx_played.emit(key)


func _play_sfx_pitch(key: String, volume_db: float, pitch: float) -> void:
	_sync_enabled_from_save()
	if not _enabled:
		return
	var stream: AudioStream = _streams.get(key)
	if stream == null:
		return
	var player := _get_free_player(_sfx_pool)
	if player == null:
		return
	player.stream = stream
	player.volume_db = volume_db + randf_range(-0.55, 0.3)
	# Tiny jitter on top of the coin combo ladder (does not flatten steps)
	player.pitch_scale = pitch * randf_range(0.988, 1.012)
	player.play()
	sfx_played.emit(key)


func _play_ui(key: String, volume_db: float = 0.0) -> void:
	_sync_enabled_from_save()
	if not _enabled:
		return
	var stream: AudioStream = _streams.get(key)
	if stream == null:
		return
	var player := _get_free_player(_ui_pool)
	if player == null:
		return
	player.stream = stream
	player.volume_db = volume_db + randf_range(-0.5, 0.25)
	player.pitch_scale = randf_range(0.97, 1.05)
	player.play()
	sfx_played.emit(key)


func _get_free_player(pool: Array[AudioStreamPlayer]) -> AudioStreamPlayer:
	for p in pool:
		if p and not p.playing:
			return p
	if pool.size() > 0:
		return pool[0]
	return null


# ===========================================================================
# Players + streams
# ===========================================================================

func _build_players() -> void:
	_music = AudioStreamPlayer.new()
	_music.name = "MusicPlayer"
	_music.bus = BUS_MUSIC
	_music.volume_db = -4.0
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)

	_music_b = AudioStreamPlayer.new()
	_music_b.name = "MusicPlayerB"
	_music_b.bus = BUS_MUSIC
	_music_b.volume_db = -80.0
	_music_b.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music_b)

	_ambient = AudioStreamPlayer.new()
	_ambient.name = "AmbientPlayer"
	_ambient.bus = BUS_MASTER
	_ambient.volume_db = -80.0
	_ambient.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ambient)

	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx_%d" % i
		p.bus = BUS_SFX
		p.volume_db = sfx_volume_db
		add_child(p)
		_sfx_pool.append(p)

	for i in 3:
		var u := AudioStreamPlayer.new()
		u.name = "Ui_%d" % i
		u.bus = BUS_UI
		u.volume_db = ui_volume_db
		add_child(u)
		_ui_pool.append(u)


func _load_streams() -> void:
	_streams["music"] = _load_stream(PATH_MUSIC_DEFAULT, true)
	_streams["music_menu"] = _load_stream(PATH_MUSIC_MENU, true)
	# OGG stems for mobile size. Wav copies stay on disk, off the playback path.
	_streams["music_lvl1"] = _load_music_stem([
		PATH_MUSIC_LVL1,
	])
	_streams["music_lvl5"] = _load_music_stem([
		PATH_MUSIC_LVL5,
	])
	_streams["music_lvl10"] = _load_music_stem([
		PATH_MUSIC_LVL10,
	])
	_streams["music_ug"] = _load_stream(PATH_MUSIC_UG, true)
	# Fallbacks if a band file is missing — keep the looping default for that band
	for k in ["music_menu", "music_lvl1", "music_lvl5", "music_lvl10", "music_ug"]:
		if _streams.get(k) == null:
			_streams[k] = _streams.get("music")
	_streams["jump"] = _load_stream(PATH_JUMP)
	_streams["roll"] = _load_stream(PATH_ROLL)
	_streams["lane"] = _load_stream(PATH_LANE)
	var coin_fallback: AudioStream = _load_stream(PATH_COIN)
	_streams["coin"] = coin_fallback
	var coin_hi: AudioStream = _load_stream(PATH_COIN_HIGH)
	_streams["coin_high"] = coin_hi if coin_hi != null else coin_fallback
	var bat: AudioStream = _load_stream_optional(PATH_BATTERY)
	_streams["battery"] = bat if bat != null else coin_fallback
	var hi: AudioStream = _load_stream_optional(PATH_BATTERY_HIGH)
	_streams["battery_high"] = hi if hi != null else _streams.get("battery")
	var low_warn: AudioStream = _load_stream_optional(PATH_BATTERY_LOW_WARN)
	_streams["battery_low"] = low_warn
	if bat != null:
		Log.p("[AudioManager] battery pickup SFX wired (separate from coin.wav)")
	else:
		Log.p("[AudioManager] sfx_battery_pickup.ogg not imported yet — coin.wav placeholder")
	if low_warn != null:
		Log.p("[AudioManager] battery low-warn SFX wired")
	else:
		Log.p("[AudioManager] sfx_battery_low_warn.ogg not imported yet")
	_streams["powerup"] = _load_stream(PATH_POWERUP)
	var pu_fb: AudioStream = _streams.get("powerup") as AudioStream
	var sb: AudioStream = _load_stream_optional(PATH_SPEEDBOOST)
	_streams["speedboost"] = sb if sb != null else pu_fb
	if sb != null:
		Log.p("[AudioManager] speedboost whoosh SFX wired")
	else:
		Log.p("[AudioManager] sfx_speedboost_whoosh.ogg not imported yet — powerup.wav placeholder")
	var sb_end: AudioStream = _load_stream_optional(PATH_SPEEDBOOST_END)
	_streams["speedboost_end"] = sb_end if sb_end != null else pu_fb
	if sb_end != null:
		Log.p("[AudioManager] speedboost end SFX wired")
	else:
		Log.p("[AudioManager] sfx_speedboost_end.ogg not imported yet — powerup.wav placeholder")
	_streams["death"] = _load_stream(PATH_DEATH)
	_streams["achievement"] = _load_stream(PATH_ACHIEVEMENT)
	_streams["near_miss"] = _load_stream(PATH_NEAR_MISS)
	_streams["ramp"] = _load_stream(PATH_RAMP)
	_streams["drop_ug"] = _load_stream(PATH_DROP_UG)
	_streams["exit_ug"] = _load_stream(PATH_EXIT_UG)
	_streams["dropzone"] = _load_stream(PATH_DROPZONE)
	_streams["ambient_ug"] = _load_stream(PATH_AMBIENT_UG, true)
	_streams["level_up"] = _load_stream(PATH_LEVEL_UP)
	_streams["ui_click"] = _load_stream(PATH_UI_CLICK)
	_streams["warn"] = _load_stream(PATH_WARN)
	_log_loaded_summary()


func _log_loaded_summary() -> void:
	var ok: PackedStringArray = []
	var miss: PackedStringArray = []
	for k in _streams.keys():
		if _streams[k] != null:
			ok.append(str(k))
		else:
			miss.append(str(k))
	Log.p("[AudioManager] SFX loaded: ", ", ".join(ok))
	if miss.size() > 0:
		Log.p("[AudioManager] SFX missing: ", ", ".join(miss))


func _load_music_stem(candidates: Array[String]) -> AudioStream:
	for path in candidates:
		if path.is_empty() or not ResourceLoader.exists(path):
			continue
		var s: AudioStream = _load_stream(path, true)
		if s != null:
			return s
	return null


func _load_stream_optional(path: String, loop: bool = false) -> AudioStream:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return _load_stream(path, loop)


func _load_stream(path: String, loop: bool = false) -> AudioStream:
	if path.is_empty():
		return null
	if not ResourceLoader.exists(path):
		Log.w("[AudioManager] missing: %s" % path)
		return null
	var res: Resource = load(path)
	if res is AudioStream:
		if loop:
			_configure_loop(res as AudioStream)
		if res is AudioStreamWAV:
			var w0 := res as AudioStreamWAV
			Log.p("[AudioManager] loaded ", path.get_file(),
				" bytes=", w0.data.size(), " rate=", w0.mix_rate, " fmt=", w0.format)
		else:
			Log.p("[AudioManager] loaded ", path.get_file())
		return res as AudioStream
	Log.w("[AudioManager] not AudioStream: %s" % path)
	return null


func _configure_loop(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		# IMPORTANT: do NOT derive loop_end from data.size() — with IMA-ADPCM
		# (compress mode 2) data is compressed bytes, so loop_end became tiny
		# and long tracks (e.g. music_lvl10 ~6 min) restarted after seconds.
		# Prefer decoded length → sample frames; else full stream (-1).
		var sec: float = w.get_length()
		if sec > 0.05 and w.mix_rate > 0:
			w.loop_end = maxi(int(sec * float(w.mix_rate)) - 1, 1)
		else:
			w.loop_end = -1
		Log.p("[AudioManager] loop ", "len_s=%.1f" % sec,
			" rate=", w.mix_rate, " loop_end=", w.loop_end, " fmt=", w.format)
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
