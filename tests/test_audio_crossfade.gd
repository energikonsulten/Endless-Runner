extends SceneTree
## Headless deterministic unit tests for Cyber Runner 0.3.0-c2 AudioManager:
##   1. Bus routing (_music & _music_b on BUS_MUSIC, SFX on BUS_SFX, UI on BUS_UI)
##   2. Level mapping (L1-4 -> lvl_01, L5-9 -> lvl_05, L10+ -> lvl_10, street + UG)
##   3. Loop flags on lvl_01.ogg, lvl_05.ogg, lvl_10.ogg
##   4. Crossfades (L1->L5, L5->L10, menu<->run, seamless menu no-op, fade_music_in safety)
##   5. Rapid level switch / revert / restart / stop_music interrupting active crossfades
##   6. duck_music_for_death (steady-state + mid-crossfade) and resume_run_music
##   7. Sound On/Off (mute/unmute) via SaveManager
##
## Run:
##   godot --headless --path . --script tests/test_audio_crossfade.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	await process_frame
	var sm := root.get_node_or_null("/root/SaveManager")
	var am := root.get_node_or_null("/root/AudioManager")
	if sm == null or am == null:
		printerr("[FAIL] Missing autoloads: sm=", sm, " am=", am)
		quit(1)
		return

	# Ensure sound is enabled and music volume is audible for deterministic dB checks
	sm.set_sound_enabled(true)
	sm.set_audio_volume("music", 0.85)
	# Let _boot_music settle
	await _wait_sec(0.25)

	print("=== Cyber Runner 0.3.0-c2 AudioManager Headless Unit Tests ===")
	_test_1_bus_routing(am)
	print("[PASS] 1. Bus routing (Music/SFX/UI)")
	_test_2_level_mapping(am)
	print("[PASS] 2. Level stem mapping (L1-4 / L5-9 / L10+, street + UG)")
	_test_3_ogg_loop_flags(am)
	print("[PASS] 3. OGG loop flags (lvl_01 / lvl_05 / lvl_10)")
	await _test_4_crossfades_and_menu_run(am)
	print("[PASS] 4. Crossfades (L1->L5, L5->L10, menu<->run, seamless menu)")
	await _test_5_rapid_interrupts(am)
	print("[PASS] 5. Rapid interrupts (L1->L5->L10, revert, restart, stop)")
	await _test_6_duck_and_resume(am)
	print("[PASS] 6. Death duck (steady + mid-crossfade) & resume_run_music")
	await _test_7_sound_toggle(sm, am)
	print("[PASS] 7. Sound On/Off mute/unmute")
	am.stop_music()

	print("=== SUMMARY: passed=%d failed=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _wait_sec(sec: float) -> void:
	await create_timer(sec).timeout
	await process_frame


func _playing_music_count(am: Node) -> int:
	var c: int = 0
	if am._music and am._music.playing:
		c += 1
	if am._music_b and am._music_b.playing:
		c += 1
	return c


func _target_music_db(am: Node) -> float:
	return float(am._music_base_db()) + float(am._music_vol_offset)


func _test_1_bus_routing(am: Node) -> void:
	var idx_master: int = AudioServer.get_bus_index(am.BUS_MASTER)
	var idx_music: int = AudioServer.get_bus_index(am.BUS_MUSIC)
	var idx_sfx: int = AudioServer.get_bus_index(am.BUS_SFX)
	var idx_ui: int = AudioServer.get_bus_index(am.BUS_UI)
	_assert(idx_master >= 0, "1.1 Master bus exists")
	_assert(idx_music >= 0, "1.2 Music bus exists")
	_assert(idx_sfx >= 0, "1.3 SFX bus exists")
	_assert(idx_ui >= 0, "1.4 UI bus exists")
	_assert(AudioServer.get_bus_send(idx_music) == am.BUS_MASTER, "1.5 Music bus sends to Master")
	_assert(AudioServer.get_bus_send(idx_sfx) == am.BUS_MASTER, "1.6 SFX bus sends to Master")
	_assert(AudioServer.get_bus_send(idx_ui) == am.BUS_MASTER, "1.7 UI bus sends to Master")
	_assert(am._music != null and am._music.bus == am.BUS_MUSIC, "1.8 _music routed to BUS_MUSIC (got %s)" % [str(am._music.bus if am._music else "null")])
	_assert(am._music_b != null and am._music_b.bus == am.BUS_MUSIC, "1.9 _music_b routed to BUS_MUSIC (got %s)" % [str(am._music_b.bus if am._music_b else "null")])
	var all_sfx_ok: bool = am._sfx_pool.size() > 0
	for p in am._sfx_pool:
		if p.bus != am.BUS_SFX:
			all_sfx_ok = false
	_assert(all_sfx_ok, "1.10 All SFX pool players routed to BUS_SFX")
	var all_ui_ok: bool = am._ui_pool.size() > 0
	for u in am._ui_pool:
		if u.bus != am.BUS_UI:
			all_ui_ok = false
	_assert(all_ui_ok, "1.11 All UI pool players routed to BUS_UI")


func _test_2_level_mapping(am: Node) -> void:
	for lvl in [1, 2, 3, 4]:
		_assert(am._stem_key_for_level(lvl) == "music_lvl1", "2.1 L%d maps to music_lvl1" % lvl)
	for lvl in [5, 6, 7, 8, 9]:
		_assert(am._stem_key_for_level(lvl) == "music_lvl5", "2.2 L%d maps to music_lvl5" % lvl)
	for lvl in [10, 11, 15, 25]:
		_assert(am._stem_key_for_level(lvl) == "music_lvl10", "2.3 L%d maps to music_lvl10" % lvl)

	var s1: AudioStream = am._streams.get("music_lvl1")
	var s5: AudioStream = am._streams.get("music_lvl5")
	var s10: AudioStream = am._streams.get("music_lvl10")
	_assert(s1 != null, "2.4 music_lvl1 stream loaded")
	_assert(s5 != null, "2.5 music_lvl5 stream loaded")
	_assert(s10 != null, "2.6 music_lvl10 stream loaded")
	_assert(s1 != s5 and s5 != s10 and s1 != s10, "2.7 L1, L5, L10 stems are 3 distinct streams")
	_assert(s1.resource_path.ends_with("lvl_01.ogg"), "2.8 music_lvl1 is lvl_01.ogg (%s)" % s1.resource_path)
	_assert(s5.resource_path.ends_with("lvl_05.ogg"), "2.9 music_lvl5 is lvl_05.ogg (%s)" % s5.resource_path)
	_assert(s10.resource_path.ends_with("lvl_10.ogg"), "2.10 music_lvl10 is lvl_10.ogg (%s)" % s10.resource_path)

	# Verify street and underground map identically via set_game_music
	am.stop_music()
	am.set_game_music(3, false)
	_assert(am._current_music_key == "music_lvl1", "2.11 set_game_music(3, false) -> music_lvl1")
	am.set_game_music(3, true)
	_assert(am._current_music_key == "music_lvl1", "2.12 set_game_music(3, true) -> music_lvl1 (UG same)")
	am.stop_music()
	am.set_game_music(7, true)
	_assert(am._current_music_key == "music_lvl5", "2.13 set_game_music(7, true) -> music_lvl5 (UG same)")
	am.stop_music()
	am.set_game_music(12, true)
	_assert(am._current_music_key == "music_lvl10", "2.14 set_game_music(12, true) -> music_lvl10 (UG same)")


func _test_3_ogg_loop_flags(am: Node) -> void:
	for key in ["music_lvl1", "music_lvl5", "music_lvl10"]:
		var st: AudioStream = am._streams.get(key)
		_assert(st is AudioStreamOggVorbis, "3.1 %s is AudioStreamOggVorbis" % key)
		if st is AudioStreamOggVorbis:
			_assert((st as AudioStreamOggVorbis).loop == true, "3.2 %s has loop=true" % key)
			_assert(am._stream_loop_info(st) == "true", "3.3 %s _stream_loop_info reports true" % key)


func _test_4_crossfades_and_menu_run(am: Node) -> void:
	# Start clean on menu music
	am.stop_music()
	am.play_menu_music()
	await process_frame
	_assert(am._current_music_key == "music_menu", "4.1 menu music started")
	_assert(_playing_music_count(am) == 1, "4.2 exactly 1 player active on menu")
	_assert(am._music.bus == am.BUS_MUSIC, "4.3 menu _music on BUS_MUSIC")

	# Seamless LoadingScreen -> MainMenu no-op when music_menu is already playing
	var menu_stream_before: AudioStream = am._music.stream
	am.play_menu_music()
	_assert(not am._is_crossfading(), "4.4 repeat play_menu_music is seamless no-op (no crossfade)")
	_assert(_playing_music_count(am) == 1, "4.5 repeat play_menu_music keeps 1 player")
	_assert(am._music.stream == menu_stream_before, "4.6 repeat play_menu_music keeps same stream")

	# Menu -> Run soft fade + immediate fade_music_in(0.35) (Game3D call pattern)
	am.play_run_music()
	_assert(am._is_crossfading(), "4.7 menu->run initiates soft crossfade")
	_assert(am._current_music_key == "music_lvl1", "4.8 menu->run sets key=music_lvl1")
	am.fade_music_in(0.35)
	_assert(am._is_crossfading(), "4.9 fade_music_in(0.35) preserves active menu->run crossfade")
	await _wait_sec(am.MENU_RUN_CROSSFADE_SEC + 0.25)
	_assert(not am._is_crossfading(), "4.10 menu->run crossfade finished")
	_assert(_playing_music_count(am) == 1, "4.11 menu->run leaves exactly 1 active player")
	_assert(am._music.stream == am._streams["music_lvl1"], "4.12 menu->run active stream is lvl_01")
	_assert(not am._music_b.playing, "4.13 menu->run outgoing player stopped")
	_assert(am._music.bus == am.BUS_MUSIC and am._music_b.bus == am.BUS_MUSIC, "4.14 both players still on BUS_MUSIC after menu->run")
	_assert(absf(am._music.volume_db - _target_music_db(am)) < 0.5, "4.15 menu->run volume settled at target")

	# L1 -> L5 crossfade
	am.set_game_music(5, false)
	_assert(am._is_crossfading(), "4.16 L1->L5 initiates crossfade")
	_assert(am._current_music_key == "music_lvl5", "4.17 L1->L5 key=music_lvl5")
	await _wait_sec(am.MUSIC_CROSSFADE_SEC + 0.25)
	_assert(not am._is_crossfading(), "4.18 L1->L5 crossfade finished")
	_assert(_playing_music_count(am) == 1, "4.19 L1->L5 leaves exactly 1 active player")
	_assert(am._music.stream == am._streams["music_lvl5"], "4.20 L1->L5 active stream is lvl_05")
	_assert(not am._music_b.playing, "4.21 L1->L5 outgoing player stopped")
	_assert(am._music.bus == am.BUS_MUSIC and am._music_b.bus == am.BUS_MUSIC, "4.22 both players on BUS_MUSIC after L1->L5")

	# L5 -> L10 crossfade (also test underground=true stays on same stem)
	am.set_game_music(10, true)
	_assert(am._is_crossfading(), "4.23 L5->L10 initiates crossfade")
	_assert(am._current_music_key == "music_lvl10", "4.24 L5->L10 key=music_lvl10")
	await _wait_sec(am.MUSIC_CROSSFADE_SEC + 0.25)
	_assert(not am._is_crossfading(), "4.25 L5->L10 crossfade finished")
	_assert(_playing_music_count(am) == 1, "4.26 L5->L10 leaves exactly 1 active player")
	_assert(am._music.stream == am._streams["music_lvl10"], "4.27 L5->L10 active stream is lvl_10")
	_assert(not am._music_b.playing, "4.28 L5->L10 outgoing player stopped")
	_assert(am._music.bus == am.BUS_MUSIC and am._music_b.bus == am.BUS_MUSIC, "4.29 both players on BUS_MUSIC after L5->L10")

	# Run -> Menu soft fade
	am.play_menu_music()
	_assert(am._is_crossfading(), "4.30 run->menu initiates soft crossfade")
	_assert(am._current_music_key == "music_menu", "4.31 run->menu key=music_menu")
	await _wait_sec(am.MENU_RUN_CROSSFADE_SEC + 0.25)
	_assert(not am._is_crossfading(), "4.32 run->menu crossfade finished")
	_assert(_playing_music_count(am) == 1, "4.33 run->menu leaves exactly 1 active player")
	_assert(am._music.stream == am._streams["music_menu"], "4.34 run->menu active stream is music_menu")
	_assert(not am._music_b.playing, "4.35 run->menu outgoing player stopped")


func _test_5_rapid_interrupts(am: Node) -> void:
	# 5A: Rapid L1 -> L5 -> L10 mid-crossfade
	am.stop_music()
	am.play_music_key("music_lvl1", true)
	am.set_game_music(5, false)
	await _wait_sec(0.15)
	_assert(am._is_crossfading(), "5.1 L1->L5 active before interrupt")
	am.set_game_music(10, false)
	_assert(am._is_crossfading(), "5.2 rapid L5->L10 starts clean crossfade")
	_assert(am._current_music_key == "music_lvl10", "5.3 rapid interrupt key=music_lvl10")
	await _wait_sec(am.MUSIC_CROSSFADE_SEC + 0.25)
	_assert(not am._is_crossfading(), "5.4 rapid L1->L5->L10 settled")
	_assert(_playing_music_count(am) == 1, "5.5 rapid L1->L5->L10 leaves 1 active player")
	_assert(am._music.stream == am._streams["music_lvl10"], "5.6 rapid L1->L5->L10 landed on lvl_10")
	_assert(absf(am._music.volume_db - _target_music_db(am)) < 0.5, "5.7 rapid L1->L5->L10 volume not stuck")

	# 5B: Revert mid-crossfade (L1 -> L5 -> back to L1)
	am.stop_music()
	am.play_music_key("music_lvl1", true)
	am.set_game_music(5, false)
	await _wait_sec(0.15)
	am.set_game_music(1, false)
	_assert(not am._is_crossfading(), "5.8 mid-fade revert kills crossfade")
	_assert(_playing_music_count(am) == 1, "5.9 mid-fade revert leaves 1 active player")
	_assert(am._music.stream == am._streams["music_lvl1"], "5.10 mid-fade revert stays on lvl_01")
	_assert(absf(am._music.volume_db - _target_music_db(am)) < 0.5, "5.11 mid-fade revert restores volume")

	# 5C: Rapid restart (play_run_music) interrupting L1->L5 crossfade
	am.set_game_music(5, false)
	await _wait_sec(0.15)
	am.play_run_music()
	await _wait_sec(am.MENU_RUN_CROSSFADE_SEC + 0.25)
	_assert(not am._is_crossfading(), "5.12 rapid restart settled")
	_assert(_playing_music_count(am) == 1, "5.13 rapid restart leaves 1 active player")
	_assert(am._music.stream == am._streams["music_lvl1"], "5.14 rapid restart landed on lvl_01")
	_assert(absf(am._music.volume_db - _target_music_db(am)) < 0.5, "5.15 rapid restart volume restored")

	# 5D: stop_music() interrupting active crossfade leaves 0 playing stems
	am.set_game_music(5, false)
	await _wait_sec(0.15)
	am.stop_music()
	_assert(not am._is_crossfading(), "5.16 stop_music kills active crossfade")
	_assert(_playing_music_count(am) == 0, "5.17 stop_music stops both players (0 active)")
	_assert(am._fade_tween == null, "5.18 stop_music clears _fade_tween")


func _test_6_duck_and_resume(am: Node) -> void:
	# 6A: Steady-state death duck & resume_run_music
	am.stop_music()
	am.play_music_key("music_lvl5", true)
	await _wait_sec(0.15)
	var target_db: float = _target_music_db(am)
	am.duck_music_for_death(0.15)
	_assert(am._music_ducked == true, "6.1 duck_music_for_death sets _music_ducked=true")
	await _wait_sec(0.25)
	_assert(_playing_music_count(am) == 1, "6.2 music keeps playing while ducked")
	_assert(am._music.volume_db <= target_db - 6.0, "6.3 volume ducked (got %.2f vs target %.2f)" % [am._music.volume_db, target_db])
	am.resume_run_music()
	_assert(am._music_ducked == false, "6.4 resume_run_music clears _music_ducked")
	await _wait_sec(0.55)
	_assert(_playing_music_count(am) == 1, "6.5 resume_run_music keeps 1 active player")
	_assert(am._music.stream == am._streams["music_lvl5"], "6.6 resume_run_music stays on lvl_05")
	_assert(absf(am._music.volume_db - target_db) < 0.5, "6.7 resume_run_music restores volume (got %.2f vs target %.2f)" % [am._music.volume_db, target_db])

	# 6B: Death duck interrupting an active L1->L5 crossfade
	am.stop_music()
	am.play_music_key("music_lvl1", true)
	am.set_game_music(5, false)
	await _wait_sec(0.15)
	_assert(am._is_crossfading(), "6.8 crossfade active before death duck")
	am.duck_music_for_death(0.15)
	_assert(not am._music_b.playing, "6.9 death duck mid-crossfade stops outgoing partner immediately")
	_assert(am._music_ducked == true, "6.10 death duck mid-crossfade sets _music_ducked=true")
	await _wait_sec(0.25)
	_assert(_playing_music_count(am) == 1, "6.11 death duck mid-crossfade leaves exactly 1 live stem")
	_assert(am._music.stream == am._streams["music_lvl5"], "6.12 death duck mid-crossfade snapped to target lvl_05")
	_assert(am._music.volume_db <= target_db - 6.0, "6.13 death duck mid-crossfade lowered volume")
	am.resume_run_music()
	await _wait_sec(0.55)
	_assert(not am._music_ducked, "6.14 resume after mid-fade duck clears duck flag")
	_assert(_playing_music_count(am) == 1, "6.15 resume after mid-fade duck keeps 1 stem")
	_assert(absf(am._music.volume_db - target_db) < 0.5, "6.16 resume after mid-fade duck restores volume")


func _test_7_sound_toggle(sm: Node, am: Node) -> void:
	var idx_master: int = AudioServer.get_bus_index(am.BUS_MASTER)
	sm.set_sound_enabled(false)
	await process_frame
	_assert(not am.is_enabled(), "7.1 Sound Off disables AudioManager")
	_assert(AudioServer.is_bus_mute(idx_master), "7.2 Sound Off mutes Master bus")
	_assert(_playing_music_count(am) == 0, "7.3 Sound Off stops all music players")

	# Attempt playback while muted — must remain silent
	am.set_game_music(5, false)
	am.play_run_music()
	await process_frame
	_assert(_playing_music_count(am) == 0, "7.4 playback calls while muted keep 0 active players")

	# Toggle Sound On — resumes cleanly on BUS_MUSIC without breaking SFX/UI buses
	sm.set_sound_enabled(true)
	await process_frame
	_assert(am.is_enabled(), "7.5 Sound On re-enables AudioManager")
	_assert(not AudioServer.is_bus_mute(idx_master), "7.6 Sound On unmutes Master bus")
	_assert(_playing_music_count(am) == 1, "7.7 Sound On resumes music (1 active player)")
	_assert(am._music.bus == am.BUS_MUSIC and am._music_b.bus == am.BUS_MUSIC, "7.8 music players still on BUS_MUSIC after Sound On")
	_assert(am._sfx_pool[0].bus == am.BUS_SFX, "7.9 SFX bus intact after Sound On")
	_assert(am._ui_pool[0].bus == am.BUS_UI, "7.10 UI bus intact after Sound On")
