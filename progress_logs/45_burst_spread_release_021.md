# Fas 45 — Burst spread, safe tests, release 0.2.1

Jimmy, heavy spawns are now created at most two per frame. QA and selftests write `user://test_save.cfg` and do not open the real save. The signed release bundle is `builds/EndlessRunner-release.aab` (125.65 MB, version 0.2.1, versionCode 3). Nothing was pushed.

Spawn lanes, density, track timing, floors, underground rules, obstacle types, coin and battery values, drain, power-ups, modes, the robot, and audio were not changed. Only when a heavy node is created moved, and its Z keeps scrolling while it waits so it lands on the same track position.

---

## Perf 42 / 44 / 45

Same machine as Fas 44: Windows, Godot 4.7.1.stable, Vulkan Forward Mobile, GTX 1070, project window 360×640. 90 s after the run is active. `--perf` keeps captures off. `--qa-scan` keeps the lane-block walk on.

| | Fas 42 | Fas 44 honest (`--qa-scan`) | Fas 45 (`--qa --perf --qa-scan`) |
|---|---:|---:|---:|
| Average fps | 112.5 | 123.79 | **64.00** |
| 1% low fps | 10.8 | 56.00 | **50.54** |
| Spikes >33 ms after boot | 89 | 7 | **2** |
| Frames | 10122 | 11142 | 5760 |
| Orphans at end | 0 | 0 | 0 |

Log: `user://perf_20260924_221940.csv`

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=5760 avg_fps=64.00 low1_fps=50.54 spikes=2 orphans_last=0`

The two counted spikes are the first run frames (84.8 ms and 38.2 ms, about 4.3 s wall, no spawn list). Steady samples sit on 15.63 ms, which is a 64 Hz presentation lock, not the old 38–109 ms instantiate hitch. 1% low stays above 50. Spike target was <=5 after boot.

---

## What changed

### Burst queue

`Game3D` instantiates at most 2 heavy nodes per frame: FULL (hyperloop rebuild), ramp pads, battery GLBs, and the speedboost GLB. Gold discs, LOW, and HIGH stay immediate. Decisions (lane, Z, RNG, gap, rival slot) still run in the original call. A queued job is visible to those checks and scrolls in `_physics_process` at the same speed a live node would use, including pause. When it is created it is placed at that Z.

### Test save

`SaveManager` picks `user://test_save.cfg` before `load_game()` when the command line has `--qa`, `--god`, or `--selftest…`. Otherwise it still uses `user://endless_runner_save.cfg`. `tests/selftest_save.gd` reads only the active path and fails if that path is the real file.

Write then read: `SELFTEST_SAVE_WRITE_OK 17`, `SELFTEST_SAVE_READ_OK 17`.

Real file `%APPDATA%\Godot\app_userdata\Endless Runner\endless_runner_save.cfg` after every test:

| | |
|---|---|
| Bytes | 897 |
| mtime | 2026-09-24T20:36:40 |
| SHA256 | `8C579C72919EEE57771F7E19EE9C3FC90836402586BEB7B52439A1ACA3D74712` |

Unchanged from before this phase. `--selftest-hit` (not `--qa`) printed `SELFTEST_HIT_OK` and took the death path.

### Screenshots

`godot --path . -- --qa --screenshots --qa-seconds=40` exited 0. 26 shots in `screenshots/session_2026-09-24_222215/`. Street shot shows the textured robot, green batteries, yellow coins, red LOW and yellow FULL. Underground shot shows the red tunnel, gold coins, and the same robot. Not committed (screenshots/ is ignored).

---

## AAB

Preset `Android Release`: version name `0.2.1`, version code `3`. Debug preset name is `0.2.1-debug`, code 3. `export_presets.cfg` is gitignored and was not staged. The manifest inside the bundle contains `0.2.1` and not `0.2.0`.

```
godot --headless --path . --export-release "Android Release" builds/EndlessRunner-release.aab
```

| | |
|---|---|
| Path | `builds/EndlessRunner-release.aab` |
| Bytes | 131,751,230 |
| Size | **125.65 MB** |
| SHA256 | `DC7CBF387C1F2DC089A906AF9FDAD8EB4589D798B0559E905BF7A49FCD143ABA` |
| Zip entries | 486 |
| Signature | `META-INF/ENDLESSR.SF`, `ENDLESSR.RSA`, `MANIFEST.MF` |
| Native | `base/lib/arm64-v8a/libgodot_android.so` only |

Godot printed `[ DONE ] export` and the process had already exited. No leftover Godot or Java process. The wrapper's exit code was -1; the zip still opens and is signed.

---

## Git

`.gitignore` does not list `scripts/` or `autoload/`. They were simply never added. `export_presets.cfg` is ignored and is not a tracked file, so the version bump stays local. Not pushed.

Local commit `1f5e5b732c3b8d2d5d05bf30d5890c1668285258` adds `scripts/`, `autoload/`, `tests/`, `tools/meshy_shared_albedo_import.gd`, and `progress_logs/42`–`45`. It does not add `export_presets.cfg`, keystores, `builds/`, `screenshots/`, `android/`, `.godot/`, or media. Not pushed (`main` is ahead of `origin/main` by that commit).

---

## Files touched

| Path | What |
|---|---|
| `scripts/main/Game3D.gd` | Heavy-spawn queue, cap 2, scroll-correct reservations |
| `autoload/SaveManager.gd` | Test path chosen before load |
| `tests/selftest_save.gd` | Disk checks use the test path only |
| `export_presets.cfg` | version 0.2.1 / code 3 (not committed) |
| `builds/EndlessRunner-release.aab` | Signed release (not committed) |
| `screenshots/session_2026-09-24_222215/` | QA shots (not committed) |
| `progress_logs/45_burst_spread_release_021.md` | This report |
