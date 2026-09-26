# Fas 49 — Camera out of the lime pad, one HUD label, pooled ramp batteries

Jimmy, the chase camera no longer hides the lime pad while it sits inside it. The pad mesh stays drawn. When a lime step is beside or under the lens, the camera slides at most 0.55 m sideways off that slab and, if the lens is actually over the slab, lifts just clear of the top. Chase distance is unchanged, so the robot stays in the frame. A point query still pushes the lens out if it is inside a solid (obstacles, train hull, sky). Floors, underground, obstacles, coins, power-ups, modes, the robot, and audio were not retuned. Nothing was pushed.

Double Coins v2 (`assets/models/double_pickup.glb`, 19,280 bytes, no textures) is rotated +90° around X and scaled 1.85. Native longest side is 0.35 m, so the plate still reads about 0.65 m, like the shield. The Fas 48 emission override is gone. The baked GLB materials are used as-is. The shared glow sphere is scaled to 0.38 on this pickup only, because at full size it covered the plate. The mesh is still preloaded, and AssetWarmup still instantiates `DoubleCoins3D` once at boot.

The duplicate "2× BOOST" line is no longer added to the power-up status text. The icon and the one timer sit at the bottom left, above the QA debug line.

Batteries are warmed into a pool of 12 at boot and reused, still under `HEAVY_SPAWN_CAP` of 2. The frame after a ramp no longer instantiates two battery meshes.

The v1 `double_pickup_*.png` textures are deleted. They are staged as removals.

---

## Camera series

`godot --path . -- --qa --qa-seconds=18 --shot-interval=0.4`. Test save only.  Session `screenshots/session_2026-09-26_163417/`. Not committed.

The old dark frame was `session_2026-09-26_142735/shot_0004` (about 43% near-black pixels, robot not in view). In this series the darkest frame is under 8% near-black. `shot_0020` through `shot_0024` are the lime-pad pass at t=15–17 s. The robot is in the street frames. `shot_0022_t16s` is the one frame where a side-lane lime pad still fills the lower right and the robot shows through the glass as a pale figure. The frame before and the frame after show the robot clearly on the road. The mesh-hide hack is gone.

---

## HUD

`godot --path . -- --selftest-hud` (no `--qa`). Exit 0. Test save only.

```
[SaveManager] TEST save — real file not opened
[LoadingScreen] selftest-hud → Game3D (not --qa)
[Game3D] HUD double labels=1 DoubleBuffTime=2× BOOST  10s
HUD_DOUBLE_OK
```

---

## Double pickup

`shot_0012_t29s_double_pickup_Game3D_L1_sky_city.png` in `screenshots/session_2026-09-26_163748/`. At lane distance the plate is a dark hex with a green rim and a gold "2". The "×" is soft at this 360×640 shot. It is not blown out to white. Not committed.

---

## Perf

`godot --path . -- --qa --perf --qa-seconds=90 --qa-scan`, windowed, twice. Orphans 0. Test save only. Neither run has a post-ramp row of `Coin3D.tscn` plus `battery_pickup_v2.glb`.

| | Fas 48 | Run 1 | Run 2 |
|---|---:|---:|---:|
| Average fps | 114.80 / 111.88 | **99.47** | **89.86** |
| 1% low fps | 59.76 / 54.61 | **47.18** | **45.94** |
| Spikes >33 ms after boot | 6 / 8 | **7** | **7** |
| Frames | 10333 / 10069 | 8953 | 8087 |
| Orphans | 0 | 0 | 0 |

Run 1 log `user://perf_20260926_163926.csv`:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=8953 avg_fps=99.47 low1_fps=47.18 spikes=7 nodes_first=2868 nodes_last=3017 orphans_last=0`

Run 2 log `user://perf_20260926_164103.csv`:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=8087 avg_fps=89.86 low1_fps=45.94 spikes=7 nodes_first=2863 nodes_last=2961 orphans_last=0`

Run 1 after boot: underground `+5` / `+6` nodes, a street ramp package (67 ms), a street hole (33.4 ms). Run 2 after boot: the same underground rows, one ramp + FULL package (92 ms), three `+44` node rows (neon pads, no battery GLB), and one 34.5 ms row with no scene. Average fps is below Fas 48. These two runs were late in a long windowed session.

`--selftest-hit` without `--qa`: `SELFTEST_HIT_OK`, exit 0, test save, and the log has no `Parameter "material" is null` lines.

Real `%APPDATA%\Godot\app_userdata\Endless Runner\endless_runner_save.cfg` after every run, including export:

| | |
|---|---|
| Bytes | 897 |
| mtime | 2026-09-26T12:16:01 |
| SHA256 | `F032877EC7B1A8EF37E7D9BC9E96FC5197F5963DEE4D6F2E6C6A45DBFAD4ADA1` |

Unchanged.

---

## Null material

The four lines are Godot 4.7 calling `material_casts_shadows`, `material_is_animated`, `material_get_instance_shader_parameters`, and `material_update_dependency` with a null material while the tree is freed ([godotengine/godot#85817](https://github.com/godotengine/godot/issues/85817)). A walk of every mesh at the moment of death found no null active material. The player placeholder meshes had both `material_override` and a surface override. When `material_override` is already set, the surface override is cleared. Coin meshes that replace their surface override do the same. After that, `--selftest-hit` prints `SELFTEST_HIT_OK` and does not print the four errors.

The two invisible floor preview meshes in `scenes/main/Game3D.tscn` had a null surface material. They now use a transparent material. That scene file is not in git, so the change is in the working tree and in the AAB only.

---

## AAB

Preset `Android Release`: version name `0.2.5`, version code `7`. Debug preset name `0.2.5-debug`, code 7. `export_presets.cfg` is gitignored and was not staged. The manifest inside the bundle contains `0.2.5` and the packed versionCode integer 7, and does not contain `0.2.4`, `0.2.3`, `0.2.2`, `0.2.1`, or `0.2.0`. No `double_pickup_*` texture ctex is in the bundle. The only double-pickup entries are the glb import scene and the `.import` file.

`builds/EndlessRunner-release.aab` (0.2.4 / code 6) was not rewritten.

| | |
|---|---|
| SHA256 (unchanged) | `88ABF9E8ED2D81C48EABAF0003550ECCACAB7E474345805D3FD51F899716FCF0` |
| Bytes | 134,107,918 |

The 0.2.3, 0.2.2, 0.2.1, and 0.2.0 backups were not rewritten.

```
godot --headless --path . --export-release "Android Release" builds/EndlessRunner-release-0.2.5-code7.aab
```

The zip was valid (`testzip` clean, 490 entries) when Godot printed the export done line. The export Godot was still running, so that process was stopped. The editor Godot was left running.

| | |
|---|---|
| Path | `builds/EndlessRunner-release-0.2.5-code7.aab` |
| Bytes | 131,800,318 |
| Size | **125.69 MB** |
| Shrink vs 0.2.4 | **2,307,600 bytes (2.20 MB)** |
| SHA256 | `8B926414358EC8D8824118706424E1455BCDB9827AB570BABF67B6123FDDBD3E` |
| Zip entries | 490 |
| Signature | `META-INF/ENDLESSR.SF`, `ENDLESSR.RSA`, `MANIFEST.MF` |
| Native | `base/lib/arm64-v8a/libgodot_android.so` and `libc++_shared.so` |

---

## Git

Local commit only. Not pushed. Staged list was the 17 paths in the commit. Not staged: `export_presets.cfg`, keystores, `builds/`, `screenshots/`, `android/`, `.godot/`, `shaders/`, the AAB, or the real save.

Commit: `88a5d2c9597360ef3453ee15866dc83faf3b7859`

---

## Files touched

| Path | What |
|---|---|
| `scripts/player/Player3D.gd` | Slide the chase cam off a lime pad. Push the lens out of a solid. Drop the dual material override that caused the shutdown errors. |
| `scripts/systems/SkyPlatform3D.gd` | Remove the Fas 47 mesh-hide. |
| `scripts/main/Game3D.gd` | One double-buff label, moved up-left. Battery pool of 12, still under the cap of 2. |
| `scripts/powerups/Coin3D.gd` | Reset pooled batteries on setup. One material override, not two. |
| `scripts/powerups/PowerUp3D.gd` | v2 plate, no emission override, smaller glow, scale 1.85. |
| `scripts/systems/PowerUpController3D.gd` | Status text skips Double Coins. |
| `scripts/menus/LoadingScreen.gd` | `--selftest-hud` opens Game3D on the test save. |
| `autoload/ScreenshotCapture.gd` | Optional `--shot-interval` for the camera series. |
| `assets/models/double_pickup.glb` | Art v2, 19,280 bytes, no textures. |
| `assets/models/double_pickup.glb.import` | Reimport (lightmap texel 0.25) so the stale v1 scene is not used. |
| `assets/models/double_pickup_*.png` and `.import` | Deleted. |
| `scenes/main/Game3D.tscn` | Transparent material on the two invisible floor meshes. Not in git. |
| `export_presets.cfg` | version 0.2.5 / code 7 (not committed) |
| `builds/EndlessRunner-release-0.2.5-code7.aab` | Signed release (not committed) |
| `screenshots/session_2026-09-26_163417/` | Camera series (not committed) |
| `screenshots/session_2026-09-26_163748/` | Double pickup shot (not committed) |
| `progress_logs/49_camera_hud_burst.md` | This report |
