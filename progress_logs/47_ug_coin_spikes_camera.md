# Fas 47 — Underground coin cap and lime-pad camera clip

Jimmy, underground gold coins and bridge pickups are now created at most two per frame, and the chase camera no longer fills the frame with the lime jump pad. Underground length, floors, obstacle types, coin and battery values, drain, power-ups, modes, the robot, audio, and the six batteries per neon step were not changed. Nothing was pushed.

Gold discs join the existing heavy queue (`HEAVY_SPAWN_CAP` 2). A queued disc keeps the Z it was given and scrolls at world speed until it is built, so the line stays on the same track position. Underground discs are placed in front of battery meshes in that queue, and they are decided 8–15 m ahead, so a bridge backlog cannot drag them into view. Neon-bridge batteries were already on that cap. The first two of a step can still be built on the pad frame. The other four wait. The count is still 6 per step.

The lime slab used to draw both sides. When the camera (about 7 m behind the runner) passed through a long step, the inside faces filled the picture. Lime steps now cull back faces, and the mesh hides while the camera is inside that step's box. Collision is unchanged. Sky glass and the chase offset are unchanged.

---

## Coins and bridge batteries

`godot --path . -- --qa --qa-seconds=55` (not `--perf`, so the line is printed). Exit 0. Test save only.

```
[Game3D] UG visit coins full timer_left=0.80 spawned=50
[Game3D] UG visit coins spawned=50 target=50
[Game3D] UG batteries spawned=0 UG coins spawned=50
[Game3D] neon bridge batteries per_step=[6, 6, 6, 6] total=24 was_per_step=2
```

Two later bridges in the same run were also `[6, 6, 6, 6]`.

---

## Perf

`godot --path . -- --qa --perf --qa-seconds=90 --qa-scan`, display held awake, twice. Orphans 0. Test save only.

| | Fas 46b | Run 1 | Run 2 |
|---|---:|---:|---:|
| Average fps | 106.74 | **106.92** | **110.67** |
| 1% low fps | 53.02 | **55.83** | **56.91** |
| Spikes >33 ms after boot | 7 | **6** | **7** |
| Frames | 9607 | 9624 | 9961 |
| Orphans | 0 | 0 | 0 |

Run 1 log `user://perf_20260926_142525.csv`:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=9624 avg_fps=106.92 low1_fps=55.83 spikes=6 nodes_first=2871 nodes_last=2707 orphans_last=0`

Run 2 log `user://perf_20260926_143008.csv`:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=9961 avg_fps=110.67 low1_fps=56.91 spikes=7 nodes_first=2856 nodes_last=2699 orphans_last=0`

Fas 46 on this machine the same day was 7–9 spikes and a 1% low of 46.6–53. Both runs here are at or under the Fas 45 bar of 7 spikes, and the 1% low is above that band.

The old underground-entry frame listed five gold discs (73 ms). These runs do not. The heaviest underground frame in run 1 lists two discs on the same entry hitch (71 ms, process 10 ms). Run 2 has no underground coin spike.

| Run | t (s) | ms | What was created |
|---|---:|---:|---|
| 1 | 40.5 | 71 | Underground entry. Two gold discs, not five. Process 10 ms. |
| 1 | 44.7 | 37 | `+6` nodes, no scene. Same row class as Fas 46b. |
| 1 | 45.2 | 66 | Street ramp + FULL. No coins. Fas 46b was 133 ms on this frame. |
| 1 | 45.3 | 34 | Two battery meshes, the frame after that ramp. |
| 1 | 71.4 | 60 | Neon pads (`+50` nodes) plus two battery meshes. |
| 1 | 78.7 | 67 | Street ramp package, one battery mesh. |
| 2 | 44.8 | 33 | `+6` nodes, no scene. |
| 2 | 45.3 | 63 | Street ramp + FULL. No coins. |
| 2 | 56.7 | 48 | Train ramp package, one battery mesh. |
| 2 | 71.4 | 51 | Neon pads (`+51` nodes) plus two battery meshes. |
| 2 | 71.5 | 33 | Next two battery meshes, just over 33 ms. |
| 2 | 78.7 | 59 | Street ramp package, one battery mesh. |
| 2 | 92.4 | 38 | Underground hole (`FloorHole3D`). No pickups. |

A pair of battery meshes can still land 0.3–0.8 ms over 33 ms when it is the frame after the pads or the ramp. It is the cap of two, not a burst of six. There is no five-coin frame.

Real `%APPDATA%\Godot\app_userdata\Endless Runner\endless_runner_save.cfg` after every run, including the accidental headless boot that loaded it once and did not write it:

| | |
|---|---|
| Bytes | 897 |
| mtime | 2026-09-26T12:16:01 |
| SHA256 | `F032877EC7B1A8EF37E7D9BC9E96FC5197F5963DEE4D6F2E6C6A45DBFAD4ADA1` |

Unchanged from before this phase.

---

## Screenshots and selftest

`godot --path . -- --qa --screenshots --qa-seconds=40` exit 0. 22 shots in `screenshots/session_2026-09-26_142735/`. `shot_0004` is the street frame that used to be a solid lime sheet. It is now the dark road, with only a small green corner of the pad. `shot_0009` is the jump chain from behind the robot, pad and batteries ahead, not a green fill. `shot_0012` is the drop with a gold coin in the open lane. Not committed.

`--selftest-hit` without `--qa`: `SELFTEST_HIT_OK`, exit 0, test save, real file not opened.

---

## AAB

Preset `Android Release`: version name `0.2.3`, version code `5`. Debug preset name `0.2.3-debug`, code 5. `export_presets.cfg` is gitignored and was not staged. `shaders/*` was added to its exclude list so an unused clip experiment is not in the bundle. The manifest inside the bundle contains `0.2.3` and does not contain `0.2.2`, `0.2.1`, or `0.2.0`.

`builds/EndlessRunner-release-0.2.2-code4.aab` was already the backup. It was not rewritten.

| | |
|---|---|
| SHA256 (unchanged) | `8007C9C8B8C22B5F77AEE1F48679F16D3CEA341D07092D8AE220B4FA8380EA70` |
| Bytes | 131,758,183 |

`builds/EndlessRunner-release-0.2.1-code3.aab` and `builds/EndlessRunner-release-0.2.0-code2.aab` were not rewritten.

```
godot --headless --path . --export-release "Android Release" builds/EndlessRunner-release.aab
```

The zip was valid when Godot printed the export done line. The export process had already exited. No Gradle daemon was left running. The editor Godot (no args, pid 20188) was left running.

| | |
|---|---|
| Path | `builds/EndlessRunner-release.aab` |
| Bytes | 131,760,211 |
| Size | **125.66 MB** |
| SHA256 | `B7EAE25A2C9BA67F963AC13854A4F04FFC0B1B786445CE4E7718A320D6908588` |
| Zip entries | 486 |
| Signature | `META-INF/ENDLESSR.SF`, `ENDLESSR.RSA`, `MANIFEST.MF` |
| Native | `base/lib/arm64-v8a/libgodot_android.so` and `libc++_shared.so` |

---

## Git

Local commit only. Not pushed. Staged list was the three paths below. Not staged: `export_presets.cfg`, keystores, `builds/`, `screenshots/`, `android/`, `.godot/`, `shaders/`, the AAB, or the real save.

Commit: `993ea45fccf318ce59a8796f5b6ac0f34aff55d7`

---

## Files touched

| Path | What |
|---|---|
| `scripts/main/Game3D.gd` | Gold discs use the heavy cap of 2. Underground discs queue ahead of battery meshes. Bridge count stays 6. |
| `scripts/systems/SkyPlatform3D.gd` | Lime steps cull back faces and hide the mesh while the camera is inside the step. |
| `export_presets.cfg` | version 0.2.3 / code 5, `shaders/*` excluded (not committed) |
| `builds/EndlessRunner-release.aab` | Signed release (not committed) |
| `screenshots/session_2026-09-26_142735/` | QA shots (not committed) |
| `progress_logs/47_ug_coin_spikes_camera.md` | This report |
| `shaders/lime_pad_near_clip.gdshader` | Unused clip trial. Not referenced, not committed, excluded from the export. |
