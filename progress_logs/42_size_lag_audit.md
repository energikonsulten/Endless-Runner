# Fas 42 — Size + lag audit

Jimmy, this is a measurement pass only. No floor, underground, obstacle, coin, battery, power-up, mode, robot, or audio behavior was changed. The game launched, ran, and quit (Godot exit code 0).

Measured on Windows, Godot 4.7.1.stable, Vulkan Forward Mobile, NVIDIA GeForce GTX 1070. The project window override is 360×640. These numbers are a desktop run, not a phone.

Log: `C:/Users/jimpa/AppData/Roaming/Godot/app_userdata/Endless Runner/perf_20260924_200553.csv`

Command that was run:

```
godot --path . -- --qa --perf --qa-seconds=90
```

`ScreenshotCapture` stayed off for that command (`--perf`). No new files under `screenshots/`.

---

## Size

### 1. Largest files

Exclusion for this list is only `.godot/` and `builds/`, as requested. Sixteen of the top 40 are the local Gradle tree under `android/build/` (copies of the same bundle and native libs for ABIs the release preset does not even ship). The Play package is the 709.1 MB file in `builds/`, not these intermediates.

| MB | Path |
|---:|---|
| 762.92 | `android/build/build/intermediates/intermediary_bundle/standardRelease/packageStandardReleaseBundle/intermediary-bundle.aab` |
| 709.09 | `android/build/build/outputs/bundle/standardRelease/build-standard-release.aab` |
| 687.60 | `android/build/build/intermediates/asset_pack_bundle/standardRelease/assetPackStandardReleasePreBundleTask/assetPackInstallTime/assetPackInstallTime.zip` |
| 107.50 | `android/build/libs/debug/godot-lib.template_debug.aar` |
| 98.46 | `android/build/libs/release/godot-lib.template_release.aar` |
| 98.46 | `android/build/build/intermediates/merged_jni_libs/standardRelease/mergeStandardReleaseJniLibFolders/out/godot-lib.template_release.aar` |
| 80.40 | `android/build/.../lib/x86/libgodot_android.so` (stripped copy) |
| 80.40 | `android/build/.../lib/x86/libgodot_android.so` (merged copy) |
| 75.04 | `android/build/.../base.zip` |
| 71.46 | `android/build/.../lib/armeabi-v7a/libgodot_android.so` (stripped) |
| 71.46 | `android/build/.../lib/armeabi-v7a/libgodot_android.so` (merged) |
| 70.63 | `android/build/.../lib/x86_64/libgodot_android.so` (stripped) |
| 70.63 | `android/build/.../lib/x86_64/libgodot_android.so` (merged) |
| 67.82 | `android/build/.../lib/arm64-v8a/libgodot_android.so` (stripped) |
| 67.82 | `android/build/.../lib/arm64-v8a/libgodot_android.so` (merged) |
| 65.93 | `assets/audio/music_lvl10.wav` |
| 65.93 | `assets/audio/Grid_Overdrive_lvl10_2026-08-06T190351.wav` (byte-identical to the file above) |
| 34.98 | `assets/player/Meshy_AI_cyber_runner_rigged_biped/...Run_Jump_and_Roll_withSkin.glb` |
| 34.98 | `...Animation_Idle_12_withSkin.glb` |
| 34.96 | `...Animation_Stumble_Walk_withSkin.glb` |
| 34.95 | `...Animation_Jump_Over_Obstacle_withSkin.glb` |
| 34.95 | `...Animation_Knock_Down_1_withSkin.glb` |
| 34.95 | `...Animation_Run_Turn_Left_withSkin.glb` |
| 34.94 | `...Animation_Run_Turn_Right_withSkin.glb` |
| 34.93 | `...Animation_Skill_01_withSkin.glb` |
| 34.93 | `...Animation_Walking_withSkin.glb` |
| 34.92 | `...Animation_Running_withSkin.glb` |
| 34.92 | `...Animation_RunFast_withSkin.glb` |
| 23.89 | eleven `..._texture_0.png` sidecars, one per clip (Walking through Idle). All 4096×4096. |

Same ranking with `android/build/` removed as well, so the game files are visible:

| MB | Path |
|---:|---|
| 65.93 | `assets/audio/music_lvl10.wav` |
| 65.93 | `assets/audio/Grid_Overdrive_lvl10_2026-08-06T190351.wav` |
| 34.98–34.92 | 11 Meshy GLBs (one per clip; each embeds the same character) |
| 23.89 × 11 | matching `*_texture_0.png` extracts |
| 11.00 × 7 | `music_underground.wav`, `music_menu.wav`, `music_lvl5.wav`, `music_lvl1.wav`, and three byte-identical ElevenLabs originals (`Sub-Sector_Grind…`, `Grid_Runnerlvl1…`, `Grid_Runner_Overdrive_lvl5…`, plus `Cyan_District_Menu…`) |
| 10.04 | `assets/models/speedboost_pickup.glb` |
| 9.75 | `assets/models/battery_pickup.glb` (v1 backup) |
| 7.89 | `tools/platform-tools/adb.exe` |
| 7.32 | `assets/models/battery_pickup_v2.glb` (the mesh the game actually loads) |
| 5.80 | `assets/models/speedboost_pickup_texture_0.png` |
| 5.41 | `battery_pickup_texture_0.png` and `battery_pickup_textures/base_color.png` |
| 5.26 | `assets/audio/music/lvl_10.ogg` |

### 2. MB by type

No `.exr` or `.hdr` files. That bucket is 0 MB.

| Set | Textures | glb/gltf | wav/ogg/mp3 | exr/hdr | Other |
|---|---:|---:|---:|---:|---:|
| Exclude `.godot/` and `builds/` only | 733.4 | 411.5 | 229.1 | 0 | 3859.5 |
| Also exclude `android/build/` (game checkout) | 731.5 | 411.5 | 229.1 | 0 | 21.3 |
| `assets/` only | 311.6 | 411.5 | 229.1 | 0 | 0.1 |

The 3859 MB of "other" is almost all `android/build/` (3840 MB). Of the 731.5 MB of textures in the game checkout, about 420.8 MB is `screenshots/` and about 311.6 MB is `assets/` (mostly the eleven 4096 Meshy PNGs).

### 3. Folders that should not ship

"In the AAB" is measured by opening `builds/EndlessRunner-release.aab` as a zip (709.1 MB, 5422 entries). Godot did not pack a single `.pck`. Imported files are loose under `assetPackInstallTime/assets/.godot/imported/`.

| Folder | On disk | In this AAB? |
|---|---:|---|
| `screenshots/` (QA sessions, 4999 files) | 420.8 MB | **Yes. 2437 `.ctex`, 318.0 MB.** The `.import` sidecars are only 0.5 MB. The pixels are the `.ctex` files, named `shot_####_t###s_…`, not under a `screenshots/` path. |
| `builds/` | 1524.0 MB | **No.** The AAB is the package. It does not contain itself. |
| `docs/` | 0.03 MB | **No.** |
| `Develop docs/` | 2.36 MB | **No.** |
| `progress_logs/` | 0.39 MB | **No.** |
| `tools/` | 16.79 MB | **Scripts only, ~0.01 MB** (`inspect_character.gdc`, `audio_probe.gdc`, `debug_hit.gdc`, and the other probe scripts). `platform-tools/adb.exe` is not in the AAB. `tools/*.py` is excluded. |
| `assets/ui/store/` (Play listing art) | ~6.8 MB of shots, feature graphic, 512 icon | **Yes. 2.99 MB of `.ctex`.** Example: `shot_01_street.png` shipped as a 406 KB `.ctex`, `play_feature_1024x500.png` as 439 KB. |
| Meshy sources `assets/player/Meshy_AI_cyber_runner_rigged_biped/` | 647.2 MB | **Yes. 205.9 MB of albedo `.ctex` (11 × 18.72 MB) + 74.3 MB of `.scn`.** These are the character, so they are supposed to ship. They ship eleven copies of one 4096 texture. |
| ElevenLabs / raw music wavs | see duplicates below | **The timestamped originals ship. The three `music_lvl*.wav` names do not.** |

`android/build/` is 3840 MB on disk and is not a source folder inside the AAB. It is the Gradle output, including extra ABI libs (`x86`, `x86_64`, `armeabi-v7a`) that the preset turns off.

### 4. Android export preset

Both presets. Keystore passwords are set on the release preset and are not written here.

| Key | Android Debug | Android Release |
|---|---|---|
| `export_filter` | `all_resources` | `all_resources` |
| `include_filter` | empty | empty |
| `exclude_filter` | `Develop docs/*,docs/*,progress_logs/*,*.log,*_err.log,tests/*,tools/*.py,assets/audio/music_lvl1.wav,assets/audio/music_lvl5.wav,assets/audio/music_lvl10.wav` | same |
| `architectures/armeabi-v7a` | false | false |
| `architectures/arm64-v8a` | true | true |
| `architectures/x86` | false | false |
| `architectures/x86_64` | false | false |
| `gradle_build/export_format` | 0 (APK) | 1 (AAB) |
| export path | `builds/EndlessRunner-debug.apk` | `builds/EndlessRunner-release.aab` |

There is **no texture-format key** on either preset. The only project setting is `textures/vram_compression/import_etc2_astc=true` in `project.godot`. That flag does nothing for the current imports: all 70 non-screenshot textures are `compress/mode=0` (Lossless), `detect_3d/compress_to=1`, and the shipped `.ctex` header is `GST2` wrapping a **lossless WebP (`VP8L`)**, with `vram_texture=false`. That is not ETC2 and not ASTC. A 4096 Meshy albedo is 18.72 MB in the AAB and is decoded to full RGBA on the GPU.

`all_resources` plus a short exclude list is why QA shots and listing art are in the AAB. `screenshots/*` and `assets/ui/store/*` are not excluded.

### 5. Duplicates and unreferenced files

Reference rule used: the file's `res://` path, basename, or `uid://` must appear in a `.gd`, `.tscn`, `.tres`, `.cfg`, or `.godot` file. Class-name uses are not paths. `SkinCatalog.gd` looks unreferenced by that rule and is used (`class_name` from `SaveManager.gd` and `SkinSelect.gd`). The other "unreferenced" scripts and scenes are `.gitkeep` files. There is no dead gameplay scene in this scan.

**Same sound as wav + ogg.** No pair shares a basename across `.wav` and `.ogg`. The music beds do exist twice, under different names, and MD5 says the wav pairs are the same bytes:

| Keep (playback) | Byte-identical extra | Disk each |
|---|---|---:|
| `music/lvl_10.ogg` (plays) and `music_lvl10.wav` (excluded) | `Grid_Overdrive_lvl10_2026-08-06T190351.wav` | 65.93 MB |
| `music/lvl_01.ogg` and `music_lvl1.wav` (excluded) | `Grid_Runnerlvl1_2026-08-06T184247.wav` | 11.00 MB |
| `music/lvl_05.ogg` and `music_lvl5.wav` (excluded) | `Grid_Runner_Overdrive_lvl5_2026-08-06T185047.wav` | 11.00 MB |
| `music_menu.wav` (this one is what plays) | `Cyan_District_Menu_2026-08-06T183721.wav` | 11.00 MB |
| `music_underground.wav` (this one is what plays) | `Sub-Sector_Grind_2026-08-06T192900.wav` | 11.00 MB |

`AudioManager.gd` line 1009 says the wav copies stay on disk and off the playback path. Level music loads `res://assets/audio/music/lvl_01.ogg`, `lvl_05.ogg`, `lvl_10.ogg`. The exclude list catches `music_lvl1.wav`, `music_lvl5.wav`, and `music_lvl10.wav` only. It does **not** catch the timestamped originals, and those are imported, so they are in the AAB (13.31 + 2.22 × 4 = **22.2 MB** of `.sample`).

Smaller ElevenLabs takes, also unreferenced by scenes and scripts, several of them in the AAB as tiny `.sample` files: `Bright_cyber_coin_pi_#*.wav`, `Short_cyberpunk_jump_#*.wav`, `Fast_low_cyber_slide_#*.wav`, `Quick_digital_swipe_*.wav`, `Quick_left-right_swi_*.wav`. About 1.6 MB on disk. `_old_synth/` repeats `jump/roll/coin/lane.wav` at a few dozen KB.

**Models.** Eleven Meshy GLBs are different clips of one character, not accidental copies, but each file is ~35 MB because the mesh and the 4096 albedo are embedded every time. `battery_pickup_v2.glb` is what runs (`Coin3D.gd` loads it; the log printed that path on every battery). `battery_pickup.glb` (9.75 MB) is the documented unused backup and is still listed as a fallback path, so a script reference exists. Its extracted PNGs (`battery_pickup_texture_0.png`, normal, metallic) have no script or scene reference and still shipped (5.41 MB + 5.32 MB `.ctex` in the AAB).

### 6. Textures over 2048

All of these are 4096×4096, import mode **Lossless (0)**, `detect_3d/compress_to=1`, and that detect hint did not change the mode. QA screenshots are 774×1377, under the cutoff, but there are 2437 of them.

| Pixels | Disk | File |
|---|---:|---|
| 4096² | 23.89 MB × 11 | each Meshy `*_texture_0.png` |
| 4096² | 0.22 MB | `battery_pickup_texture_0_metallic_roughness.png` |
| 4096² | 0.22 MB | `battery_pickup_textures/metallic_roughness.png` |
| 4096² | 0.22 MB | `speedboost_pickup_texture_0_metallic_roughness.png` |

### 7. Largest entries inside `builds/EndlessRunner-release.aab`

Uncompressed size inside the zip. Common prefix `assetPackInstallTime/assets/.godot/imported/` is shortened to `imported/`.

| MB | Entry |
|---:|---|
| 67.82 | `base/lib/arm64-v8a/libgodot_android.so` |
| 18.72 × 11 | `imported/Meshy_AI_…_texture_0.png-*.ctex` (Idle, Jump, Knock_Down, RunFast, Roll, Turn_Left, Turn_Right, Running, Skill, Stumble, Walking) |
| 13.31 | `imported/Grid_Overdrive_lvl10_….wav-*.sample` |
| 6.78–6.74 × 11 | `imported/Meshy_AI_….glb-*.scn` (same eleven clips) |
| 5.76 | `imported/speedboost_pickup_texture_0.png-*.ctex` |
| 5.50 | `imported/lvl_10.ogg-*.oggvorbisstr` |
| 5.41 | `imported/battery_pickup_texture_0.png-*.ctex` |
| 5.32 | `imported/battery_pickup_normal.png-*.ctex` |
| 5.01 | `imported/speedboost_pickup_normal.png-*.ctex` |
| 4.90 | `base/dex/classes.dex` |

Class totals inside the same AAB:

| MB | What |
|---:|---|
| 318.0 | 2437 QA screenshot `.ctex` |
| 205.9 | 11 Meshy albedo `.ctex` |
| 74.3 | 11 Meshy `.scn` |
| 48.6 | other `.ctex` (pickups, UI, icons) |
| 26.8 | 41 audio `.sample` (includes the unused wav masters) |
| 7.5 | 7 Ogg streams |
| 3.0 | store/listing `.ctex` |
| 67.8 | `libgodot_android.so` (arm64 only, which matches the preset) |

---

## What can be removed

Nothing below was deleted. "AAB" is what a new export saves if that data is no longer imported. Disk is the checkout.

| Remove or stop importing | Disk | Current AAB | Notes |
|---|---:|---:|---|
| `screenshots/` QA sessions | 420.8 MB | **318.0 MB** | Not used by the game. Add `screenshots/*` to `exclude_filter` and drop the `.import` files, or the next export packs them again. |
| Timestamped ElevenLabs wav duplicates (5 files, MD5-identical to the canonical wav) | 109.9 MB | **22.2 MB** | Keep `music_menu.wav`, `music_underground.wav`, and `music/lvl_*.ogg`. |
| `assets/ui/store/` listing art | ~6.8 MB | **3.0 MB** | Keep the files for Play Console. Exclude them from the game export. |
| v1 battery PNG sidecars already in the AAB (`battery_pickup_texture_0`, `battery_pickup_normal`) | ~9.5 MB of those PNGs | **10.7 MB** | v2 is what `Coin3D` loads. Do not delete `battery_pickup.glb` until the fallback path in `Coin3D.gd` is gone. |
| `android/build/` | **3840 MB** | 0 | Local Gradle output. Safe to delete; the next export rebuilds it. |
| `tools/platform-tools/` | ~8 MB of the 16.8 MB `tools/` folder | 0 | Local adb. The `.gd` probes do ship, but only as ~10 KB of `.gdc`. |
| `music_lvl1.wav` + `music_lvl5.wav` + `music_lvl10.wav` | 87.9 MB | 0 | Already excluded. Playback is the Ogg. Disk only. |
| `docs/`, `Develop docs/`, `progress_logs/` | 2.8 MB | 0 | Already excluded. |
| ElevenLabs one-shot takes + `_old_synth/` | ~1.6 MB | under 0.3 MB | Unreferenced alternates of coin, jump, slide, swipe. |
| Share one Meshy albedo across the 11 clips | 11 × 23.89 MB of PNGs on disk | **~187 MB** (10 of the 11 `.ctex` copies) | Not a safe delete. The GLB importer will recreate a `.ctex` per clip until the clips share one texture. This is robot art, left untouched here. |

Safe AAB cut without retouching the robot: about **318 + 22 + 3 + 11 ≈ 354 MB** of the 709 MB package. The character dedupe is another ~187 MB on top of that, later.

---

## Perf

Engine values actually in effect (not written in `project.godot`, read back by the logger):

| Setting | Value |
|---|---|
| `physics/common/physics_ticks_per_second` | 60 |
| `physics/common/physics_interpolation` | false |
| `display/window/vsync/vsync_mode` | 1 (enabled) |
| `application/run/max_fps` | 0 (uncapped; vsync is the only cap) |

90.0 s of run time after `ScreenshotCapture._run_active` flipped, casual, `--qa` god mode. 10122 frames.

| | |
|---|---|
| Average fps | **112.5** (frames / run time) |
| 1% low | **10.8 fps** |
| Frames over 33 ms | **89** during the run, plus 7 during boot |
| Node count | first run sample 2791, last 2816 (**+25**). Min 2446, max 2925. **Not a leak.** It breathes as things spawn and despawn. |
| Orphan nodes | **0** the whole run |
| Static memory | 119 MB → 124 MB |
| Draw calls | about 2480–3330 per sample (median 3069) |
| Typical frame | 8–11 ms. Street 9.6 ms, train 9.7, sky 8.6, underground 7.9. Underground was not the slow floor. |

1% low here means the average fps of the worst 1% of those 10122 frames (about 92 ms average inside that slice).

Of the 89 run spikes, 44 had process time over 33 ms and 25 had process time over 100 ms (worst process time **1219 ms**). The other 40 were frame gaps over 33 ms while process time stayed at or under 16 ms. Some of those gaps are consistent with stdout being captured while the game prints on every battery and every coin save. The hundreds-of-milliseconds process times are on the gameplay thread. Worst physics sample in a spike row was 595 ms; a normal physics sample is about 2 ms. This `--qa` run does **not** pay the per-physics-frame obstacle scan (see lag cause 4), so a phone build will be heavier than this.

Worst process-time spikes lined up with a burst of `Coin3D.tscn` + `battery_pickup_v2.glb`, often plus `ObstacleFull3D.tscn` or `FloorRamp3D.tscn`, on STREET, TRAIN, SKY, and the underground exit. One 148 ms TRAIN spike was `Magnet3D` + `SpeedBoost3D` + two `speedboost_pickup.glb` instantiations.

Exit also printed `18 ObjectDB instances were leaked at exit` and a null-material renderer warning. That is shutdown, not a growing orphan count. Orphans stayed 0 while the run was alive.

---

## Lag grep

### print / push_warning inside `_process` / `_physics_process`

These are the lines that sit in the function body. They are not all every frame.

| File:line | When it fires |
|---|---|
| `scripts/main/Game3D.gd:397` | once, when underground time runs out |
| `scripts/main/Game3D.gd:419` | once, at 30 s (`spawn ~30s`) |
| `autoload/AudioManager.gd:145` | only if music has stopped unexpectedly (checked every 0.75 s) |
| `scripts/menus/LoadingScreen.gd:84` | only if a preload fails |
| `scripts/menus/MainMenu.gd:311` | once, when warmup finishes. This run skipped the menu. |
| `autoload/ScreenshotCapture.gd:92` | QA auto-quit. Did not run this time because captures were off. |
| `tools/debug_hit.gd:14-38` | every frame, but only if that probe is the main scene. It is not an autoload. |

`Game3D._qa_update_floor_script` (lines 3929, 3941, 3950, 3955) prints a few QA backup lines. It is called from `_process` and only under `--qa`.

The prints that actually flooded this run are **not** in `_process`, but they run on the collect/spawn path during play:

- `scripts/powerups/Coin3D.gd:301` and `:306` — `print` on every battery mesh load
- `scripts/powerups/PowerUp3D.gd:342` and `:351` — `print` on every speedboost mesh load
- `autoload/SaveManager.gd:214` — `print` on every `save_game()`

### load() / instantiate() in per-frame loops

Nothing calls `load()` or `instantiate()` on every frame in the live game. Spawns are cooldown-gated from `Game3D._process` and do instantiate when the timer fires:

- `Game3D.gd:2209` coin, `:1401` obstacle, `:1241` ramp, `:1283` sky ramp, `:2470` power-up, `:2498` speedboost
- `Coin3D.gd:290` `load()` of `battery_pickup_v2.glb` **on every battery**, then `:292` `instantiate()`
- `PowerUp3D.gd:333` same pattern for the speedboost GLB
- `CyberRunnerModel.gd:594` `load()` + `:597` `instantiate()` the first time a clip is played (`play()` at line 190). Not every frame. `set_process(false)` is intentional (line 119) because a per-frame GLB load used to hitch.
- `LoadingScreen.gd:106` `load()` once per asset during boot, not during the run
- `tools/debug_hit.gd:9` and `:17` load every frame. Not in the running scene.

### get_nodes_in_group / get_children from the frame loop

| File:line | Called how |
|---|---|
| `Game3D.gd:950` | `_apply_scroll_speed` walks every child of obstacles, coins, power-ups, and portals. Called every gameplay frame from `_process` (`:301`). |
| `Game3D.gd:980` | `_update_near_miss` walks every obstacle child whenever its 2.5 s cooldown is clear. Called every frame from `_process` (`:411`). |
| `Player3D.gd:550` | `_is_lane_blocked` walks the whole `obstacles` group. `_physics_process:287` calls `_resolve_side_lane_block` every physics tick, which calls this. **`--qa` returns immediately at `Player3D.gd:571`**, so this 90 s run did not pay it. A normal run does, every physics frame. |
| `Player3D.gd:809` | `floor_portals` group, only while fast-falling |
| `CoinSpawner.gd:178` / `PowerUpSpawner.gd` | `obstacles` group only when choosing a lane to spawn, and those spawners are the 2D path. `Game3D` spawns coins itself. |

`Coin3D`, `Obstacle3D`, and `PowerUp3D` also call `get_first_node_in_group("player")` from `_physics_process` on every active instance. That is not the call the prompt named, and it is cheaper than a full group walk, but it is per object per physics tick.

### Pickups and obstacles after they pass the player

They are freed. Not a leak, and the node counter agrees.

- `Obstacle3D.gd:747` `_try_despawn` → `destroy()` → `queue_free()` at `:576` (or pool deactivate)
- `Coin3D.gd:560` same, `destroy()` at `:197`
- `PowerUp3D.gd:493` same, `destroy()` at `:142`
- `SkyPlatform3D.gd:152`, `FloorPortal3D.gd:572`

### HUD text every frame

`Game3D._process:423` calls `_update_hud()` every frame, including when the strings have not changed. Assignments with no previous-text check:

- `Game3D.gd:3737` score
- `:3744` coins
- `:3764`–`:3768` level bar (rebuilds a 10-character string every frame)
- `:3775` power-up line, and `:3777` re-applies a font override while a power-up is active
- `:3816` the status line (lane, floor, speed), every frame

`Game.gd:145` does the same for the old 2D scene. That scene is not the boot path.

`_update_underground_env` (`Game3D.gd:1964`–`:1968`) writes fog color, fog density, and ambient light every frame, lerped, even when the floor has not changed.

### QA that runs without `--qa`

`ScreenshotCapture._ready` (`autoload/ScreenshotCapture.gd:45`) turns captures **on for every debug/editor launch**, with no `--qa` required. `--qa` then forces them on again at line 60, and that used to override `--no-screenshots`. F9 toggles capture at any time. Release exports stay off unless `--screenshots` or `force_enable`.

`Game3D` god mode, wander, floor script, and UG hop are gated on `--qa` / `--god` (`Game3D.gd:232` and `:3822`). They do not run in a normal Play.

`tools/debug_hit.gd` would load scenes and print every frame, but nothing autoloads it.

This audit's only behavior change: `--perf` forces captures off and the new logger owns the 90 s quit. Without `--perf`, screenshots behave as before.

### Physics, vsync, max fps

`project.godot` does not set physics ticks, physics interpolation, vsync, or max fps. The running engine reported 60 Hz, interpolation off, vsync enabled, max fps 0. Renderer is `mobile` (`project.godot:67`).

### First-time shader compile

There are no `.gdshader` files. The hitch is still real:

- Shipped textures are lossless WebP, `vram_texture=false`. The first use decodes a 4096 image. Four clips are preloaded on the loading screen. The other seven load on the first `play()` (`CyberRunnerModel.gd:188`).
- `Obstacle3D._ready` calls `_apply_premium_look()`, which does `StandardMaterial3D.new()` per instance (`Obstacle3D.gd:536`, `:790`, `:806`, `:824`, `:847`, and the platform materials). The first variant of each look compiles a shader. Later instances still get a unique material, which is why draw calls sit around 3000.
- Same pattern in `Coin3D.gd`, `PowerUp3D.gd`, `FloorPortal3D.gd`, `SkyPlatform3D.gd`, and `ScrollingRoad3D.gd:177` onward (those road materials are at least created once).

Boot recorded 7 frames over 33 ms before the run started (scene load and the first materials). That is separate from the 89 in-run spikes.

---

## Top 5 likely lag causes

1. **Every battery reloads and instantiates `battery_pickup_v2.glb`, then prints.** `Coin3D.gd:290` and `:301`. The log printed that line once per battery (well over a hundred times in 90 s). The worst gameplay spikes (process time 140–1219 ms) list `battery_pickup_v2.glb` next to `Coin3D.tscn`. Speedboost does the same at `PowerUp3D.gd:333`.

2. **Every gold coin writes the save file and prints.** `Game3D.gd:2582` → `SaveManager.add_coins` (`SaveManager.gd:226`) → `save_game()` (`:176`) → `print` at `:214`. The run log is a long run of `[SaveManager] sparad` in bursts. That is disk I/O on the gameplay thread.

3. **Draw calls around 2500–3300, from unique materials plus eleven copies of one 4096 texture.** `Obstacle3D` builds a new `StandardMaterial3D` per obstacle. The Meshy albedo is imported lossless, 18.7 MB × 11 in the AAB, and decoded rather than sampled as ETC2/ASTC. A GTX 1070 still averaged 112 fps at 360×640. A phone GPU will not. This is the steady cost. The 1% low is the spikes, not this floor.

4. **Per-frame walks, and one that this QA run hid.** Every frame, `Game3D.gd:950` visits every spawned child and `_update_hud` rewrites five labels (`:3737`, `:3744`, `:3764`, `:3775`, `:3816`). Every physics frame in a real run, `Player3D.gd:550` scans every obstacle. `--qa` skips that scan at `:571`, so the 112 fps number is optimistic for Play.

5. **First-use shader and texture decode, not a missing project setting.** No custom shader. Imports are lossless WebP despite `import_etc2_astc=true`. The first obstacle look and the first deferred Meshy clip compile and decode on a live frame. `CyberRunnerModel.gd:117` already comments that background GLB loads caused hitches; the remaining clips still load on first `play()` (`:190`).

Node leak is not on this list. Orphans stayed 0 and the node count ended 25 above where the run started, inside a 2446–2925 band.

---

## Files touched

| File | Change |
|---|---|
| `autoload/PerfLogger.gd` | New. Runs only in a debug build with both `--qa` and `--perf`. Writes `user://perf_<session>.csv` once a second, plus a row for every frame over 33 ms (time, floor, underground flag, scenes instantiated since the previous frame). Quits after `--qa-seconds` of active run. |
| `project.godot` | One autoload line for `PerfLogger`, after `ScreenshotCapture`. |
| `autoload/ScreenshotCapture.gd` | `--perf` forces captures off so a measurement run does not grab the viewport. Without `--perf`, behavior is unchanged. |
| `progress_logs/42_size_lag_audit.md` | This report. |

No `.uid` was generated for the new script. Gameplay scripts were not edited.
