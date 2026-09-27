# Fas 51 — Ramp and neon-pad spikes

Jimmy, ramp + FULL no longer share a frame, and lime jump-chain pads are built a few per frame from shared meshes. HEAD the same afternoon had a 78 ms ramp package and 59–67 ms neon `+44` rows. The two final 90 s runs have neither, and 4 spikes each after boot (HEAD was 6 and 7). Batteries stay 6 per neon step. Nothing was pushed. The 0.2.4 / 0.2.5 / 0.2.6 bundles were not rewritten.

---

## What changed

Gameplay layout is the same: ramp→train packages, 6 batteries per neon step, UG gold ~50, obstacle density.

- **AssetWarmup** instantiates FULL at mul 4.5 and 8.0, a street ramp, a lime pad, and a glass pad so torus / lime-pad shaders compile on the loading screen (8 frames, was 3).
- **FULL and ramp pools** of 3, same pattern as the battery pool. `HEAVY_SPAWN_CAP` stays 2. Ramp and FULL each consume the whole cap, so a street ramp package is two frames instead of one.
- **Hyperloop meshes** (torus, cylinder, box, sphere) and materials stay in a static cache after warmup. A pooled FULL with the same length skips the rebuild.
- **Lime pads** join the heavy queue (2 per frame). Sky glass uses the shared unit box and is built immediately — spreading 8 glass pieces created extra 33 ms frames. `add_child` + `setup` is one visual, not two. `_sky_pad_covers` sees pending lime jobs, so the 6 landings per step still fit.

---

## Gameplay check

`godot --path . -- --qa --screenshots --qa-seconds=40`. Test save only. Exit 0. 27 shots in `screenshots/session_2026-09-27_173352/`. Not committed.

```
[Game3D] neon bridge batteries per_step=[6, 6, 6, 6] total=24 was_per_step=2 lanes=[0, 1, 0, 1] pad=10.1 gap=4.6
```

Same line again later in that run. Street, train, sky, and underground shots show the robot, lime pads, hyperloop rings, and UG gold discs.

`--selftest-hit` without `--qa`. Exit 0. Test save only. `SELFTEST_HIT_OK`. No `Parse Error` / `SCRIPT ERROR` / `Parameter "material" is null`.

---

## Perf

Same machine, windowed, Vulkan Forward Mobile, GTX 1070, 360×640. Display held awake. `--qa --perf --qa-seconds=90 --qa-scan`. Orphans 0. Test save only.

HEAD was this tree before the diff, two runs back to back this afternoon. After is the final code (lime pads queued, sky glass immediate).

| | HEAD | After |
|---|---|---|
| Average fps | 98.38 / 95.60 | **95.26 / 94.07** |
| 1% low fps | 50.07 / 48.52 | **53.06 / 52.93** |
| Spikes >33 ms after boot | 6 / 7 | **4 / 4** |
| Frames | 8855 / 8605 | 8574 / 8467 |
| Orphans | 0 / 0 | 0 / 0 |

HEAD logs:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=8855 avg_fps=98.38 low1_fps=50.07 spikes=6 nodes_first=2863 nodes_last=2851 orphans_last=0`

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=8605 avg_fps=95.60 low1_fps=48.52 spikes=7 nodes_first=2858 nodes_last=3192 orphans_last=0`

After logs:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=8574 avg_fps=95.26 low1_fps=53.06 spikes=4 nodes_first=2858 nodes_last=3172 orphans_last=0`

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=8467 avg_fps=94.07 low1_fps=52.93 spikes=4 nodes_first=2858 nodes_last=2969 orphans_last=0`

HEAD after-boot construction rows that this phase targeted:

| Run | t (s) | ms | Spawned |
|---|---:|---:|---|
| 1 | 59.3 | 59 | `+44` nodes (neon pads) |
| 1 | 79.7 | 78 | `FloorRamp3D.tscn;+90` (ramp + FULL) |
| 2 | 57.1 | 69 | `FloorRamp3D.tscn;…;+114` (ramp + FULL) |
| 2 | 71.8 | 67 | `+44` nodes (neon pads) |
| 2 | 83.9 | 68 | `+44` nodes (neon pads) |

Final after-boot rows: underground `+5` / `+6`, `FloorHole3D`, and one 33 ms sky `+1`. No `FloorRamp3D` and no `+44` neon burst. Process time on the leftover 50–70 ms rows is 11–14 ms (present stall), not the old 60 ms instantiate.

An intermediate pair before sky glass was taken off the queue was 13 / 4 spikes. The 13 was a TRAIN cluster of 33 ms frames from spreading 8 glass pieces. Lime-only queue is the kept behavior.

Real `%APPDATA%\Godot\app_userdata\Endless Runner\endless_runner_save.cfg` after every run, including export:

| | |
|---|---|
| Bytes | 897 |
| mtime | 2026-09-26T12:16:01 |
| SHA256 | `F032877EC7B1A8EF37E7D9BC9E96FC5197F5963DEE4D6F2E6C6A45DBFAD4ADA1` |

Unchanged.

---

## AAB

Spikes decreased, so this was exported. Preset `Android Release`: version name `0.2.7`, version code `9`. Debug preset `0.2.7-debug`, code 9. `export_presets.cfg` is gitignored and was not staged. The manifest contains `0.2.7` and versionCode `9`, and does not contain `0.2.6`, `0.2.5`, `0.2.4`, `0.2.3`, `0.2.2`, `0.2.1`, or `0.2.0`.

```
godot --headless --path . --export-release "Android Release" builds/EndlessRunner-release-0.2.7-code9.aab
```

The zip was valid when Godot printed the export done line (`testzip` clean, 490 entries, signature `META-INF/ENDLESSR.SF`, `ENDLESSR.RSA`, `MANIFEST.MF`). The export Godot was still running after that and was stopped. The editor Godot was left running.

| | |
|---|---|
| Path | `builds/EndlessRunner-release-0.2.7-code9.aab` |
| Bytes | 131,807,419 |
| Size | **125.70 MB** |
| SHA256 | `D26F52C17C91D6D0250176F8E7D2AFAFA78AC1B86A044726160175387F3B0E85` |
| Zip entries | 490 |
| Native | `base/lib/arm64-v8a/libgodot_android.so` and `libc++_shared.so` |

`builds/EndlessRunner-release.aab` was not rewritten.

| | |
|---|---|
| SHA256 | `88ABF9E8ED2D81C48EABAF0003550ECCACAB7E474345805D3FD51F899716FCF0` |
| Bytes | 134,107,918 |
| mtime | 2026-09-26T15:30:42 |

`builds/EndlessRunner-release-0.2.6-code8.aab` was not rewritten.

| | |
|---|---|
| SHA256 | `0AF2C8B4CCA6091F9716A70FDBD4C2C939C47BDCFF53D751F803BD4066DFA528` |
| Bytes | 131,801,164 |
| mtime | 2026-09-26T17:41:04 |

`builds/EndlessRunner-release-0.2.5-code7.aab` was not rewritten.

| | |
|---|---|
| SHA256 | `8B926414358EC8D8824118706424E1455BCDB9827AB570BABF67B6123FDDBD3E` |
| Bytes | 131,800,318 |
| mtime | 2026-09-26T16:46:37 |

---

## Git

Local commits only. Not pushed. Not staged: `export_presets.cfg`, keystores, `builds/`, `screenshots/`, `android/`, `.godot/`, `shaders/`, the AAB, or the real save.

Code commit: `b6cf537065d6b38de78e93ef675684aa31a19dd7` — spread ramp, FULL, and lime-pad construction.

---

## Files touched

| Path | What |
|---|---|
| `scripts/systems/AssetWarmup.gd` | Setup FULL 4.5 + 8.0, ramp, lime pad, glass pad. |
| `scripts/menus/LoadingScreen.gd` | Keep warmup 8 frames. |
| `scripts/obstacles/Obstacle3D.gd` | Mesh cache, skip same-mul rebuild, restore street hyperloop on pooled UG reuse. |
| `scripts/systems/FloorPortal3D.gd` | Shared pad materials, pooled destroy. |
| `scripts/systems/SkyPlatform3D.gd` | Shared unit box and materials. One build in `setup`, not `_ready` then `setup`. |
| `scripts/main/Game3D.gd` | FULL/ramp pools, extra-heavy cap, lime pads queued, pending pads visible to `_sky_pad_covers`. |
| `export_presets.cfg` | version 0.2.7 / code 9 (not committed) |
| `builds/EndlessRunner-release-0.2.7-code9.aab` | Signed release (not committed) |
| `screenshots/session_2026-09-27_173352/` | QA series (not committed) |
| `progress_logs/51_ramp_neon_spikes.md` | This report |
