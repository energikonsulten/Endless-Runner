# Fas 52 — Revive pads, opaque ramps, level-up hitch

Jimmy, a revive no longer throws away the lime pads of a neon bridge, ramp pads are opaque again, and the 32 / 62 / 92 s level frames are no longer 80–100 ms. Two 90 s runs after the change have 3 and 2 spikes. The same-session HEAD run (`22bd2b1`) had 6, including a ~100 ms frame at each level change. Nothing was pushed. No AAB was exported.

---

## Cause of the level-up cost

The handler itself is about 8 ms. A timed pass (microseconds, written after the frame) split it like this for level 2:

| Step | µs |
|---|---:|
| Achievements | 38 |
| Analytics append | 6877 |
| Density | 92 |
| Road theme + world environment | 88 |
| Screenshot hook | 25 |
| Audio + banner | 684 |
| Apply speed | 131 |
| **Total** | **7936** |

Almost all of the script time is `AnalyticsManager` opening the session log and appending one JSON line. Road colors and the world environment are under 0.1 ms of CPU.

The 80–100 ms frames are not that work. HEAD process time on those frames stays about 11 ms while the wall frame is 88–102 ms. The frames are the debug lines `[Game3D] curve L…` and `[LevelManager] → Level …` blocking on the captured console. Turning those two lines off for `--perf` removes the 32 / 62 / 92 s spikes even when the environment update and the level banner still run on that frame. Turning the whole handler off (which also removes the prints) removes them too. Skipping only the environment update does not.

The 7 ms analytics append now waits until the next frame. The level banner's size-48 strings (`LVL2` … `LVL15` and the short banners) are drawn once during the boot hold, before the run clock starts, so the outline atlas is already warm.

---

## What changed

Gameplay layout is the same. Bridges are still 6 batteries per step. The hazard clear used by an extra life no longer deletes a lime pad (`chain_step > 0`), queued or already in the world, and it no longer frees a parked pool node (`_active == false`).

Ramp and FULL always join the heavy queue. Each still costs the whole cap of 2, so they never share a frame with each other. A pooled train keeps the tube built at warmup and only moves the cylinder, rings, rails, hull, and roof. A pooled ramp skips the material walk when it is reused as the same kind.

Ramp pad materials are opaque again. The shared material cache from `b6cf537` could mark a pad transparent. Opaque colors now force `TRANSPARENCY_DISABLED` and alpha 1. The underground glow keeps its own transparent material and does not write back into the shared pad.

---

## Gameplay check

`godot --path . -- --qa --screenshots --qa-seconds=22`. Test save only. Exit 0.

```
[Game3D] revive pads=4 steps=4
[Game3D] neon bridge batteries per_step=[6, 6, 6, 6] total=24 was_per_step=2 lanes=[0, 1, 0, 1] pad=10.1 gap=4.6
```

The revive line is a god-mode chain placed inside the 0.55 s hazard window, then the same clear an extra life uses. 4 steps had batteries and 4 pads were still there (queued or already built). The probe is removed after the log so it does not add a second bridge. The real intro bridge is the 24-battery line. Shots are in `screenshots/session_2026-09-27_190105/`. Not committed.

The phase 51 ramp (before this opacity fix) is `screenshots/session_2026-09-27_173352/shot_0002_t12s_auto_Game3D_L1_street_city.png` and `shot_0005_t17s_auto_Game3D_L1_street_city.png`. The new street/train frames are `shot_0002` and `shot_0004` in `session_2026-09-27_190105`.

`--selftest-hit` without `--qa`. Exit 0. Test save only. `SELFTEST_HIT_OK`. No `Parse Error` / `SCRIPT ERROR`.

---

## Perf

Same machine, windowed, Vulkan Forward Mobile, GTX 1070, 360×640. `--qa --perf --qa-seconds=90 --qa-scan`. Orphans 0. Test save only.

Order this session: two runs on the new code, then one run with the edits stashed so the scripts were `22bd2b1` again.

| | HEAD `22bd2b1` | After |
|---|---|---|
| Average fps | 106.06 | **95.67 / 102.51** |
| 1% low fps | 51.22 | **47.33 / 53.90** |
| Spikes >33 ms once the run is active | 6 | **3 / 2** |
| Frames | 9546 | 8611 / 9226 |
| Orphans | 0 | 0 / 0 |

HEAD:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=9546 avg_fps=106.06 low1_fps=51.22 spikes=6 nodes_first=2858 nodes_last=2926 orphans_last=0`

After:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=8611 avg_fps=95.67 low1_fps=47.33 spikes=3 nodes_first=2892 nodes_last=3118 orphans_last=0`

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=9226 avg_fps=102.51 low1_fps=53.90 spikes=2 nodes_first=2882 nodes_last=3167 orphans_last=0`

HEAD level frames (process time stayed 10–13 ms):

| t (s) | ms | What |
|---|---:|---|
| 32.7 | 102 | level 2, no new scene |
| 62.7 | 98 | level 3, `+1` node |
| 92.7 | 88 | level 4, `FloorHole3D` (underground entrance) |

After: no row at ~32 s, ~62 s, or ~92 s. No `FloorRamp3D` or `ObstacleFull3D` spike. The counted spikes are underground coin waves of 33–55 ms (`+5` / `+6` nodes), under the cap of 5.

Real `%APPDATA%\Godot\app_userdata\Endless Runner\endless_runner_save.cfg` after the runs:

| | |
|---|---|
| Bytes | 897 |
| mtime | 2026-09-26T12:16:01 |
| SHA256 | `F032877EC7B1A8EF37E7D9BC9E96FC5197F5963DEE4D6F2E6C6A45DBFAD4ADA1` |

Unchanged. Same digest as Fas 51.

---

## Files touched

| Path | What |
|---|---|
| `scripts/main/Game3D.gd` | Keep lime pads and parked pool nodes in the hazard clear. Queue ramp and FULL. Warm the train tube and the level banner. Defer the analytics line. God-mode revive pad count. |
| `scripts/obstacles/Obstacle3D.gd` | Resize a pooled long tube instead of rebuilding it. |
| `scripts/systems/FloorPortal3D.gd` | Opaque ramp materials. Skip the material walk when the kind did not change. |
| `scripts/ui/LevelBanner.gd` | Draw banner strings once during boot. Do not restyle the label on every show. |
| `scripts/managers/LevelManager.gd` | Skip the level line during `--perf`. |
| `progress_logs/52_revive_ramp_level.md` | This report |
