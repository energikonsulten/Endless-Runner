# Fas 44 — Lag fix + shared albedo

Jimmy, this pass shares one robot albedo, stops the per-coin save and the per-battery GLB load, and cuts the per-frame HUD / list / obstacle walks. Spawn rules, floors, underground, obstacle types, coin and battery values, drain, power-ups, modes, the robot rig and clips, and audio playback were not changed. Version was not bumped. Nothing was committed.

The Play upload file was not touched.

| File | Bytes | Last write |
|---|---:|---|
| `builds/EndlessRunner-release.aab` | 743,537,978 (709.09 MB) | 2026-09-22 20:09:34 |
| `builds/EndlessRunner-measure-44.aab` | 131,742,832 (125.64 MB) | 2026-09-24 21:46:49 |

Measure command (same preset, different output path):

```
godot --headless --path . --export-release "Android Release" builds/EndlessRunner-measure-44.aab
```

The zip opens (486 entries). It is a signed bundle (`META-INF/ENDLESSR.SF`, `ENDLESSR.RSA`, `MANIFEST.MF`) with arm64 `libgodot_android.so` only. Godot printed export `[DONE]` and then sat idle; that process was killed after the AAB was on disk and the zip checked out. Release bytes and mtime are unchanged.

---

## Perf before / after

Same machine class as Fas 42: Windows, Godot 4.7.1.stable, Vulkan Forward Mobile, GTX 1070, project window 360×640, vsync on. 90 s of run after `ScreenshotCapture` / PerfLogger marks the run active. `--perf` keeps captures off.

Fas 42 (`--qa --perf`, obstacle scan skipped because god mode returns early):

| | Fas 42 | Fas 44 normal (`--qa --perf`) | Fas 44 honest (`--qa --perf --qa-scan`) |
|---|---:|---:|---:|
| Average fps | 112.5 | **121.90** | **123.79** |
| 1% low fps | 10.8 | **56.57** | **56.00** |
| Spikes >33 ms after boot | 89 | **8** | **7** |
| Frames | 10122 | 10971 | 11142 |
| Orphans at end | 0 | 0 | 0 |

Logs:

- `user://perf_20260924_214003.csv` — normal. `[PerfLogger] DONE ... avg_fps=121.90 low1_fps=56.57 spikes=8`
- `user://perf_20260924_214222.csv` — `--qa-scan`, so `Player3D._resolve_side_lane_block` does not return early on `qa_god`. The scan uses the live obstacle list and the same z cutoff as `blocks_lane_entry`.

1% low is above the 50 fps target on both runs. Spikes are far under 89, but not under 5. The leftovers are the first presented run frame and a few frames that instantiate a burst of batteries plus a ramp or FULL obstacle (process time about 10–37 ms, frame gap 38–80 ms). They are not the old per-coin save or per-battery `load()`.

---

## AAB

Uncompressed size inside the zip. Before is Fas 43's measure file (170.01 MB zip, 234.90 MB uncompressed). After is `builds/EndlessRunner-measure-44.aab`.

| | Fas 43 | Fas 44 |
|---|---:|---:|
| Zip file | 170.01 MB | **125.64 MB** |
| Uncompressed total | 234.90 MB | **181.56 MB** |
| 11 Meshy albedo `.astc.ctex` | 58.67 MB | **5.33 MB (one file)** |
| 11 Meshy `.scn` | 74.29 MB | 74.29 MB |

Zip delta vs Fas 43: **−44.37 MB**. Uncompressed delta: **−53.34 MB**, which is the ten dropped 5.33 MB ASTC copies. The `.scn` files are still the skinned meshes and clips. One albedo entry remains:

`...Running_withSkin_texture_0.png-e2cfbeffc626e07e1e6e674072bd95fe.astc.ctex` (5,592,484 bytes).

No Idle / Walk / Jump / Roll / Turn / Knock / Stumble / Skill albedo `.ctex` is in the bundle. `speedboost_pickup_texture_0` is a different model and is still there.

---

## What changed

### Shared albedo

All 11 Meshy PNGs were MD5 `2F909BB64D3276EB402898902CC68858`. Each `.glb.import` now discards the embedded image (`gltf/embedded_image_handling=0`) and runs `tools/meshy_shared_albedo_import.gd`, which sets every surface albedo to:

`assets/player/Meshy_AI_cyber_runner_rigged_biped/Meshy_AI_cyber_runner_rigged_biped_Animation_Running_withSkin_texture_0.png`

Headless check after reimport: `ALBEDO_ALL_OK 11` (one surface each, same texture). The other ten PNGs and their `.import` sidecars were moved, not deleted, to `C:\Users\jimpa\Documents\Endless_Runner_archive\` with the same relative paths. The visible robot still uses that texture in `CyberRunnerModel._apply_premium_materials`. QA shots show the dark suit with cyan and magenta, not a missing texture.

### Battery and speedboost load

`Coin3D` preloads `battery_pickup_v2.glb` once. Spawns instantiate that cached scene. The per-spawn print is gone. Speedboost does the same for `speedboost_pickup.glb`.

### Save

`add_coins` only marks the save dirty. `set_achievement_stats` does too, because a coin used to save again through that path. `save_game` no longer prints. A flush runs on death / score submit, shop spend (still an immediate `save_game`), world pause, `NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_APPLICATION_FOCUS_OUT`, `NOTIFICATION_WM_CLOSE_REQUEST`, and at most every 10 s while dirty.

Headless, not `--qa`: write process loaded 17, added 17, confirmed the file was still 17 before the close notification, then 34 after it. A second process printed `SELFTEST_SAVE_READ_OK 34`.

The first write attempt ran inside `--script` `_initialize` before `SaveManager._ready` and saved a blank file over the real bank. The test now waits until the autoload has loaded. The original file is intact at:

`C:\Users\jimpa\Documents\Endless_Runner_archive\save_backup_phase44\endless_runner_save.cfg`

That backup is `total_coins=106381`, raw 18377, session/absolute 176561, hardcore 735. Copying it back onto the live `user://` file was blocked from this session, so the live save is the QA leftover (coins in the 200s, highscores wiped by that first bad write). Restore it by copying the backup over:

`%APPDATA%\Godot\app_userdata\Endless Runner\endless_runner_save.cfg`

### Obstacles, HUD, lists

One cached `StandardMaterial3D` per type and accent color. LOW stays `(1, 0.02, 0.12)` red, HIGH `(1, 0.38, 0)` orange, FULL `(0.28, 0.04, 0.48)` purple. The warning pulse duplicates that material for the one obstacle that is pulsing, then puts the shared one back, so other copies do not flash together.

`Game3D` keeps the direct children of obstacles, coins, power-ups, and portals in a list updated on enter/exit, and scroll, pause, and near-miss walk that list. HUD labels change `.text` only when the string changes.

`Player3D` walks `Obstacle3D.live_list()` and skips anything farther than `lane_block_z_window()` (`_hit_z_half_extent() + 0.35`, the same test `blocks_lane_entry` already uses). `--qa` still skips the scan. `--qa-scan` does not.

### Warmup and prints

`LoadingScreen` instantiates all 11 clips, LOW/HIGH/FULL, ramp, hole, a battery, a gold coin, speedboost, magnet, and one particle under an off-play-space camera for a few frames, then frees them. Clip animations are cached so the first `play()` of a deferred clip copies the animation instead of instantiating the GLB again.

Gameplay `print` calls in `Game3D`, `Player3D`, `CyberRunnerModel`, `PowerUpController3D`, and `ScrollingRoad3D` run only in a debug build and not when `--perf` is set, so the measurement log is not the thing stalling frames. Boot tables that are multi-line still print once before the run clock.

### Hit test

`godot --headless --path . -- --selftest-hit` (not `--qa`) printed `SELFTEST_HIT_OK` and exited 0. A LOW obstacle spawned on the player's lane at z=0 after boot; the run took the death path (`dying — world frozen`).

### Screenshots

`godot --path . -- --qa --screenshots --qa-seconds=40` exited 0. 23 shots in `screenshots/session_2026-09-24_214421/`. `shot_0001` and `shot_0002`: textured robot, yellow coins, green batteries, red LOW with an X, yellow/purple FULL barrels. `shot_0009`: orange HIGH gate. `shot_0017`: underground red and orange gates. No missing robot texture.

---

## Files touched or moved

| Path | What |
|---|---|
| 11 `assets/player/Meshy_AI_cyber_runner_rigged_biped/*.glb.import` | Discard embedded image, shared-albedo import script |
| `tools/meshy_shared_albedo_import.gd` | Editor post-import. Excluded from the Android pack |
| 10 `*_texture_0.png` plus `.import` | Moved to `Endless_Runner_archive` (Running kept) |
| `scripts/player/CyberRunnerModel.gd` | Shared albedo on the body, clip animation cache |
| `scripts/systems/AssetWarmup.gd` | Load-screen instantiate warmup |
| `scripts/menus/LoadingScreen.gd` | Preload the other clips, run warmup, `--selftest-hit` route |
| `scripts/powerups/Coin3D.gd` | Preload battery GLB, no per-spawn print |
| `scripts/powerups/PowerUp3D.gd` | Preload speedboost GLB, no per-spawn print |
| `autoload/SaveManager.gd` | Dirty flag, deferred flush, no per-save print |
| `scripts/obstacles/Obstacle3D.gd` | Shared materials, live list, z window |
| `scripts/player/Player3D.gd` | Z-window scan, `--qa-scan` |
| `scripts/main/Game3D.gd` | Cached scroll lists, HUD text, pause flush, selftest hit |
| `scripts/systems/PowerUpController3D.gd`, `ScrollingRoad3D.gd` | Gameplay prints gated |
| `export_presets.cfg` | Exclude the editor import script only |
| `tests/selftest_save.gd`, `tests/check_albedo.gd` | Headless checks. `tests/*` stays excluded |
| `builds/EndlessRunner-measure-44.aab` | New measure file |
| `screenshots/session_2026-09-24_214421/` | QA shots. Excluded from the export |
| `progress_logs/44_lag_fix_shared_albedo.md` | This report |
