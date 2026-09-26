# Fas 50 — Track scenes, fade the lime pad, log the fps gap

Jimmy, the chase lens no longer looks through a lime slab. Fragments of a jump-chain pad closer than 3.05 m are discarded, and the pad is fully opaque again by 3.55 m, so a step you are standing on (the lens is about 3.4 m above it) stays visible. The sideways camera nudge from Fas 49 is unchanged. Two 0.4 s series, 49 and 50 frames, have no frame over 20% green, and the robot is in every frame. Nothing was pushed.

The fps target (average at least 115, 1% low at least 55, spikes at most 7) was not met. The same-afternoon comparison does not show a single change that would get there. The cause is logged below. The camera did improve, so 0.2.6 / code 8 was exported to a new file. The 0.2.4 and 0.2.5 bundles were not rewritten.

---

## Git

Local commits only. Not pushed. `main` was `20a6b57` before this phase.

Commit `d10d5be17596e2dc01c41f60114f86d3cd18187d` tracks the scenes and `project.godot`, and ignores build output and keystores.

`.gitignore` keeps every previous line and adds `builds/`, `android/`, `*.jks`, and `keystore*.properties`. `git check-ignore` confirms `export_presets.cfg`, `builds/`, `android/`, `screenshots/`, `*.jks`, and `keystore*.properties`.

Secret scan of the staged diff (password, keystore, api key, token, secret, ca-app-pub, client_id, private key) matched only the new ignore pattern `keystore*.properties`. No file over 1 MB was staged. Largest file is `scenes/main/Game3D.tscn` at 10,869 bytes. Nothing over 5 MB. `scenes/main/Game3D.tscn` is committed as it was, including the transparent material on the two invisible floor meshes.

45 files, 100,757 bytes:

| Path | Bytes |
|---|---:|
| `.gitignore` | 429 |
| `project.godot` | 1,869 |
| `scenes/` (43 files) | 98,459 |

`scenes/main/Game.tscn`, `Game3D.tscn`, `ScrollingBackground.tscn`, `scenes/menus/` (6 scenes + `.gitkeep`), `scenes/obstacles/` (9 scenes + `.gitkeep`), `scenes/player/Player.tscn`, `Player3D.tscn`, `scenes/powerups/` (14 scenes + `.gitkeep`), `scenes/ui/` (5 scenes + `.gitkeep`).

A checkout of the repo still cannot build the AAB. These folders are not in git (sizes are the whole folder, including the few model files already tracked):

| Folder | Files | Size |
|---|---:|---:|
| `assets/` | 209 | 650.1 MB |
| `assets/audio/` | 94 | 185.1 MB |
| `assets/player/` | 34 | 408.3 MB |
| `assets/models/` | 26 | 47.8 MB |
| `assets/ui/` | 31 | 8.8 MB |
| `assets/environment/` | 6 | 0.1 MB |
| `assets/obstacles/` | 6 | under 0.1 MB |
| `assets/powerups/` | 12 | under 0.1 MB |
| `icon.svg` | 1 | 250 bytes |

`android/` (1,030 files, about 1.5 GB) is the local Gradle build and is now ignored. `export_presets.cfg` stays ignored. They were not added.

---

## Camera

A 1.5 m cutoff does not cover the bad frame. The low side-lane step sits about 2.2 m from the chase lens and still filled the lower half of `screenshots/session_2026-09-26_170055/shot_0022` (50.7% green) and `shot_0023` (35.3% green). The fade is per fragment: alpha goes to 0 inside 3.05 m and is fully back by 3.55 m. Sky glass is unchanged. The shader lives in `SkyPlatform3D.gd`, so `shaders/` stays untracked.

Green pixel: `g > 110` and `g > r + 15` and `g > b + 40`. That rule marks the old bad frames and does not mark the yellow lane lines.

`godot --path . -- --qa --qa-seconds=18 --shot-interval=0.4`, twice. Test save only. The capture loop used to force a 0.5 s floor, so 0.4 s was ignored. The floor is now 0.25 s, which is what the flag already allowed. Event shots (train, sky, run start) are included, so each series is longer than 40 frames. Every frame was scored.

| Series | Frames | Over 20% green | Worst frame |
|---|---:|---:|---|
| `screenshots/session_2026-09-26_173132/` | 49 | 0 | 14.19% `shot_0027_t23s` |
| `screenshots/session_2026-09-26_173301/` | 50 | 0 | 13.55% `shot_0027_t24s` |

In both worst frames the robot is in the lower center, on the road, with a lime band ahead of it rather than a green wash over the lens. The contact sheet of the first series shows the robot in every thumbnail. Not committed.

`--selftest-hit` without `--qa`. Exit 0. Test save only. `SELFTEST_HIT_OK`. The log has no `Parameter "material" is null` lines.

---

## Fps

Same machine, windowed, Vulkan Forward Mobile, GTX 1070, 360×640. `--qa --perf --qa-seconds=90 --qa-scan`. Orphans 0. Test save only. The Fas 48 column is the copy of `e410a00` measured this afternoon in `Endless_Runner_archive/verify_phase50/`. HEAD-before is this tree before the fade. After is this tree.

| | Fas 48 | HEAD before | After |
|---|---|---|---|
| Average fps | 102.51 / 106.09 | 96.84 / 105.21 | **106.53 / 103.59** |
| 1% low fps | 47.28 / 46.37 | 43.62 / 45.61 | **51.83 / 47.11** |
| Spikes >33 ms after boot | 7 / 10 | 11 / 10 | **8 / 8** |
| Frames | 9227 / 9548 | 8716 / 9469 | 9588 / 9324 |

After logs:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=9588 avg_fps=106.53 low1_fps=51.83 spikes=8 nodes_first=2863 nodes_last=3113 orphans_last=0`

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=9324 avg_fps=103.59 low1_fps=47.11 spikes=8 nodes_first=2863 nodes_last=3023 orphans_last=0`

The target was not met. It is not a one-line revert.

Fas 48's own morning runs were 114.80 and 111.88. The same commit, measured again this afternoon on the copy, was 102.51 and 106.09. That drop is the machine, not the diff. Against that afternoon baseline, HEAD before this phase was about 3% lower on average (101.0 vs 104.3), and the gap is smaller than the spread between two runs of the same build.

What the diff from `e410a00` to HEAD actually is:

- The new per-frame work is one physics point query and a walk of the sky pads, added in Fas 49. Sampled `physics_ms` after boot was 4.29 vs 2.85 on the first pair and 3.17 vs 3.66 on the second, so it is not a steady tax big enough to explain a fall from 114 to 100.
- The v2 double-pickup change removed the emission override (energy 3.5) and shrank the glow sphere to 0.38. That is less bloom, not more.
- The floor material fix is a transparent material on `InvisibleMesh` nodes that are `visible = false`. They do not draw.
- Spikes on both sides are the same classes: underground coin batches, a street ramp package, and `+44` node rows. Not a new hitch from the camera query.

The query objects are now reused instead of allocated every physics tick. That is the small, behavior-preserving change. It did not reach the target, because today's Fas 48 copy does not reach it either.

---

## AAB

Camera improved, so this was exported. Preset `Android Release`: version name `0.2.6`, version code `8`. Debug preset `0.2.6-debug`, code 8. `export_presets.cfg` is gitignored and was not staged. The manifest contains `0.2.6` and versionCode `8`, and does not contain `0.2.5`, `0.2.4`, `0.2.3`, `0.2.2`, `0.2.1`, or `0.2.0`.

```
godot --headless --path . --export-release "Android Release" builds/EndlessRunner-release-0.2.6-code8.aab
```

The zip was valid when Godot printed the export done line (`testzip` clean, 490 entries, signature `META-INF/ENDLESSR.SF`, `ENDLESSR.RSA`, `MANIFEST.MF`). The export Godot (console, started 17:38) was still running after that. It was not stopped from here. The editor Godot (started 12:05) was left running.

| | |
|---|---|
| Path | `builds/EndlessRunner-release-0.2.6-code8.aab` |
| Bytes | 131,801,164 |
| Size | **125.69 MB** |
| SHA256 | `0AF2C8B4CCA6091F9716A70FDBD4C2C939C47BDCFF53D751F803BD4066DFA528` |
| Zip entries | 490 |

`builds/EndlessRunner-release.aab` was not rewritten.

| | |
|---|---|
| SHA256 | `88ABF9E8ED2D81C48EABAF0003550ECCACAB7E474345805D3FD51F899716FCF0` |
| Bytes | 134,107,918 |
| mtime | 2026-09-26T15:30:42 |

`builds/EndlessRunner-release-0.2.5-code7.aab` was not rewritten.

| | |
|---|---|
| SHA256 | `8B926414358EC8D8824118706424E1455BCDB9827AB570BABF67B6123FDDBD3E` |
| Bytes | 131,800,318 |
| mtime | 2026-09-26T16:46:37 |

Real `%APPDATA%\Godot\app_userdata\Endless Runner\endless_runner_save.cfg` after every run, including export:

| | |
|---|---|
| Bytes | 897 |
| mtime | 2026-09-26T12:16:01 |
| SHA256 | `F032877EC7B1A8EF37E7D9BC9E96FC5197F5963DEE4D6F2E6C6A45DBFAD4ADA1` |

Unchanged.

---

## Git for the camera change

Local commit only. Not pushed. Not staged: `export_presets.cfg`, keystores, `builds/`, `screenshots/`, `android/`, `.godot/`, `shaders/`, the AAB, or the real save.

Code commit: `6d1703e` — fade the lime pad, reuse the camera query, honor `--shot-interval` 0.4.

---

## Files touched

| Path | What |
|---|---|
| `.gitignore` | Ignore `builds/`, `android/`, `*.jks`, `keystore*.properties`. |
| `project.godot` | Tracked, unchanged content. |
| `scenes/` | Tracked, including the transparent floor materials in `Game3D.tscn`. |
| `scripts/systems/SkyPlatform3D.gd` | Lime fragments near the lens fade to nothing. |
| `scripts/player/Player3D.gd` | Reuse the solid-check query objects. |
| `autoload/ScreenshotCapture.gd` | `--shot-interval` 0.4 is no longer raised to 0.5. |
| `export_presets.cfg` | version 0.2.6 / code 8 (not committed). |
| `builds/EndlessRunner-release-0.2.6-code8.aab` | Signed release (not committed). |
| `screenshots/session_2026-09-26_173132/` | Camera series 1 (not committed). |
| `screenshots/session_2026-09-26_173301/` | Camera series 2 (not committed). |
| `progress_logs/50_git_camera_fps.md` | This report. |
