# Fas 48 — DoubleCoins is 2× coins and 2× battery

Jimmy, DoubleCoins still lasts 10 seconds and still stacks the same way. Coins stay at 2×. Each battery pickup is also 2× while it is active: the 1% cell, plus any Charge Boost shop levels, is multiplied by 2, and SpeedBoost's own recharge multiplier is unchanged on top of that. Drain, battery spawn, other power-ups, floors, underground, obstacles, modes, the robot, and audio were not changed. Nothing was pushed.

The gold cube is the hex plate from `res://assets/models/double_pickup.glb` (1,192 tris). It lies flat facing +Y, so it is rotated +90° around X and scaled 1.85 (about 0.65 m, the same read as the shield and the old cube). Emission uses the base color at energy 3.5, so the black plate stays dark and the gold and green light up. The gold glow sphere is still there. Bob and spin are the same as the other power-ups. The mesh is preloaded, and AssetWarmup instantiates the pickup once at boot. The HUD timer uses `res://assets/ui/icon_double.png` and the label is "2× BOOST".

Model textures are VRAM compressed with a 1024 cap. The 128×128 HUD icon stays lossless, same as the other UI icons, with the same 1024 cap.

---

## Battery charge

`godot --path . -- --qa --qa-seconds=120` (not `--perf`, so the line is printed). Exit 0. Test save only. 98 pickups at +1%, 5 at +2%.

```
[Game3D] battery pickup recharge=+1.0% double=off applied=+1.0
[Game3D] battery pickup recharge=+2.0% double=on applied=+2.0
```

Charge Boost on this test save was level 0, so the shop add was 0. The 2× still multiplies `(battery_recharge + charge_boost)` before SpeedBoost's 1.75×.

---

## Perf

`godot --path . -- --qa --perf --qa-seconds=90 --qa-scan`, display held awake, twice. Orphans 0. Test save only. No DoubleCoins mesh on a spike row. The rows are the same ramp, neon-pad, and battery-pair frames as Fas 47.

| | Fas 47 (Grok) | Run 1 | Run 2 |
|---|---:|---:|---:|
| Average fps | 106.92 / 110.67 | **114.80** | **111.88** |
| 1% low fps | 55.83 / 56.91 | **59.76** | **54.61** |
| Spikes >33 ms after boot | 6 / 7 | **6** | **8** |
| Frames | 9624 / 9961 | 10333 | 10069 |
| Orphans | 0 | 0 | 0 |

Run 1 log `user://perf_20260926_152455.csv`:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=10333 avg_fps=114.80 low1_fps=59.76 spikes=6 nodes_first=2858 nodes_last=2785 orphans_last=0`

Run 2 log `user://perf_20260926_152631.csv`:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=10069 avg_fps=111.88 low1_fps=54.61 spikes=8 nodes_first=2863 nodes_last=2854 orphans_last=0`

Fas 47 on this machine the same day was 6 and 7 spikes here, and 7–8 on the other runs, with a 1% low of 50.5–56.9. Run 2's eighth spike is a street hole (47 ms), the same class as Fas 47, not the new pickup.

Real `%APPDATA%\Godot\app_userdata\Endless Runner\endless_runner_save.cfg` after every run, including export:

| | |
|---|---|
| Bytes | 897 |
| mtime | 2026-09-26T12:16:01 |
| SHA256 | `F032877EC7B1A8EF37E7D9BC9E96FC5197F5963DEE4D6F2E6C6A45DBFAD4ADA1` |

Unchanged from before this phase.

---

## Screenshots and selftest

`godot --path . -- --qa --qa-seconds=120` exit 0. 70 shots in `screenshots/session_2026-09-26_152207/`. Not committed.

`shot_0011_t24s_double_pickup_Game3D_L1_street_city.png` is the new plate in the lane: hex, gold coin, green battery, "2x", with the gold glow behind it.

`shot_0012_t24s_double_buff_Game3D_L1_street_city.png` is the HUD icon and the "2× BOOST 10s" timer.

`--selftest-hit` without `--qa`: `SELFTEST_HIT_OK`, exit 0, test save, real file not opened.

---

## AAB

Preset `Android Release`: version name `0.2.4`, version code `6`. Debug preset name `0.2.4-debug`, code 6. `export_presets.cfg` is gitignored and was not staged. The manifest inside the bundle contains `0.2.4` and `versionCode` 6, and does not contain `0.2.3`, `0.2.2`, `0.2.1`, or `0.2.0`.

`builds/EndlessRunner-release-0.2.3-code5.aab` was already the backup. It was not rewritten.

| | |
|---|---|
| SHA256 (unchanged) | `B7EAE25A2C9BA67F963AC13854A4F04FFC0B1B786445CE4E7718A320D6908588` |
| Bytes | 131,760,211 |

`builds/EndlessRunner-release-0.2.2-code4.aab`, `builds/EndlessRunner-release-0.2.1-code3.aab`, and `builds/EndlessRunner-release-0.2.0-code2.aab` were not rewritten.

```
godot --headless --path . --export-release "Android Release" builds/EndlessRunner-release.aab
```

The zip was valid (496 entries, `testzip` clean) when Godot printed the export done line. The export Godot and the Gradle daemon it started were still running, so those two processes were stopped. The editor Godot (no args, pid 20188) was left running.

| | |
|---|---|
| Path | `builds/EndlessRunner-release.aab` |
| Bytes | 134,107,918 |
| Size | **127.89 MB** |
| SHA256 | `88ABF9E8ED2D81C48EABAF0003550ECCACAB7E474345805D3FD51F899716FCF0` |
| Zip entries | 496 |
| Signature | `META-INF/ENDLESSR.SF`, `ENDLESSR.RSA`, `MANIFEST.MF` |
| Native | `base/lib/arm64-v8a/libgodot_android.so` and `libc++_shared.so` |

---

## Git

Local commit only. Not pushed. Staged list was the 18 paths in the commit. Not staged: `export_presets.cfg`, keystores, `builds/`, `screenshots/`, `android/`, `.godot/`, `shaders/`, the AAB, or the real save.

Commit: `0b0e153918872d82e24085ad369cc3d3f582244a`

---

## Files touched

| Path | What |
|---|---|
| `scripts/powerups/PowerUp3D.gd` | Double pickup mesh, +90° X, scale 1.85, gold/green emission, preload cache. |
| `scripts/systems/AssetWarmup.gd` | Warm `DoubleCoins3D` once at boot. |
| `scripts/systems/PowerUpController3D.gd` | 2× battery multiplier on top of Charge Boost. HUD name "2× BOOST". |
| `scripts/main/Game3D.gd` | Apply the multiplier, print the QA line, HUD icon and timer. |
| `scripts/powerups/PowerUp.gd` | Type name "2× BOOST". |
| `scripts/systems/PowerUpController.gd` | 2D status text "2× BOOST" (name only). |
| `scripts/main/Game.gd` | 2D banner text "2× BOOST!" (name only). |
| `assets/models/double_pickup.glb` | New mesh, 2.56 MB. |
| `assets/models/double_pickup_*.png` | Extracted 1024 textures, VRAM. |
| `assets/ui/icon_double.png` | HUD icon, 19 KB. |
| `*.import` next to those files | Import settings. |
| `export_presets.cfg` | version 0.2.4 / code 6 (not committed) |
| `builds/EndlessRunner-release.aab` | Signed release (not committed) |
| `screenshots/session_2026-09-26_152207/` | QA shots (not committed) |
| `progress_logs/48_double_boost.md` | This report |
