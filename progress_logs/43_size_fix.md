# Fas 43 — Size fix

Jimmy, this pass only changes what gets exported and how large textures are imported. No floor, underground, obstacle, coin, battery, power-up, mode, robot rig/animation, or audio playback script was edited. Version stayed `0.2.0` / code `2`. Nothing was committed.

The Play upload file was not touched.

| File | Bytes | Last write |
|---|---:|---|
| `builds/EndlessRunner-release.aab` | 743,537,978 (709.09 MB) | 2026-09-22 20:09:34 |
| `builds/EndlessRunner-measure-43.aab` | 178,265,065 (170.01 MB) | 2026-09-24 20:38:34 |

Measure command (same preset, different output path):

```
godot --headless --path . --export-release "Android Release" builds/EndlessRunner-measure-43.aab
```

The zip CRC check passed. It is a signed bundle (`META-INF/ENDLESSR.SF`, `ENDLESSR.RSA`, `MANIFEST.MF`), arm64 `libgodot_android.so` only, asset pack present. PowerShell printed `EXIT:-1` for that process. Import and the 40 s QA both printed `EXIT:0`. No Godot process was left running. The measure file contains the new ASTC textures, so the bundle itself is the finished export.

Target was under 150 MB. It is **170.01 MB**. The two pieces this phase was not allowed to shrink are already 142.11 MB uncompressed: the 11 Meshy `.scn` files (74.29 MB, mesh, not decimated) and `libgodot_android.so` (67.82 MB).

---

## MB before / after

Uncompressed size inside the AAB. Before is `builds/EndlessRunner-release.aab` (5422 entries, 763.30 MB uncompressed). After is the measure file (504 entries, 234.90 MB uncompressed). Zip size is the file on disk.

| Class | Before MB | After MB |
|---|---:|---:|
| QA screenshot `.ctex` | 318.44 | 0 |
| Store / listing `.ctex` | 2.53 | 0 |
| 11 Meshy albedo `.ctex` | 205.87 | 58.67 |
| 11 Meshy `.scn` | 74.29 | 74.29 |
| Other `.ctex` | 48.62 | 13.86 |
| Audio `.sample` | 26.77 | 4.58 |
| Ogg streams | 7.46 | 7.46 |
| Native `.so` | 69.13 | 69.13 |
| `classes.dex` | 4.90 | 4.90 |
| Other entries | 5.29 | 2.03 |
| **Uncompressed total** | **763.30** | **234.90** |
| **Zip file** | **709.09** | **170.01** |

Zip delta: **−539.08 MB**.

Android export packs the ASTC/ETC2 copy only. The editor also wrote a BPTC copy under `.godot/imported/` for the desktop GPU. That second copy is not in the AAB.

---

## Top 15 entries in the measure AAB

Uncompressed. Prefix `assetPackInstallTime/assets/.godot/imported/` shortened to `imported/`.

| MB | Entry |
|---:|---|
| 67.82 | `base/lib/arm64-v8a/libgodot_android.so` |
| 6.78 | `imported/…Run_Jump_and_Roll_withSkin.glb-….scn` |
| 6.77 | `imported/…Knock_Down_1_withSkin.glb-….scn` |
| 6.76 | `imported/…Stumble_Walk_withSkin.glb-….scn` |
| 6.76 | `imported/…Jump_Over_Obstacle_withSkin.glb-….scn` |
| 6.75 | `imported/…Idle_12_withSkin.glb-….scn` |
| 6.75 | `imported/…Run_Turn_Left_withSkin.glb-….scn` |
| 6.75 | `imported/…Run_Turn_Right_withSkin.glb-….scn` |
| 6.75 | `imported/…Skill_01_withSkin.glb-….scn` |
| 6.75 | `imported/…Walking_withSkin.glb-….scn` |
| 6.74 | `imported/…Running_withSkin.glb-….scn` |
| 6.74 | `imported/…RunFast_withSkin.glb-….scn` |
| 5.50 | `imported/lvl_10.ogg-….oggvorbisstr` |
| 5.33 | `imported/…Walking_withSkin_texture_0.png-….astc.ctex` |
| 5.33 | `imported/…Stumble_Walk_withSkin_texture_0.png-….astc.ctex` |

The other nine Meshy albedos are the same 5.33 MB ASTC. No `shot_` screenshot, no `assets/ui/store` art, no `Grid_Overdrive` sample, no v1 `battery_pickup_texture_0` / `battery_pickup_normal`, no BPTC texture. `music_menu.wav` and `music_underground.wav` are still the playback files (2.04 MB `.sample` each). Level music is still the Ogg streams.

---

## 1. Export filter

Both Android presets. Existing excludes kept. Added:

`screenshots/*`, `assets/ui/store/*`, `builds/*`, `tools/platform-tools/*`, `assets/audio/_old_synth/*`, `assets/audio/Grid_Overdrive_lvl10_2026-08-06T190351.wav`, `assets/models/battery_pickup_texture_0.png`, `assets/models/battery_pickup_normal.png`, `assets/models/battery_pickup_texture_0_metallic_roughness.png`, `assets/models/battery_pickup_textures/*`

`android/build/` was not added. `android/.gdignore` already keeps that Gradle tree out of the Godot filesystem. `builds/*` excludes resources from the pack. It does not block writing the export file.

---

## 2. Duplicates moved

Archive root: `C:\Users\jimpa\Documents\Endless_Runner_archive\`. Relative paths kept. Each file moved with its `.import` sidecar. Nothing was deleted. MD5 of each wav matched the canonical file before the move.

Grep of `.gd` / `.tscn` / `.tres` found one hit: `tools/_diag_aud.gd` loads `Grid_Overdrive_lvl10_2026-08-06T190351.wav`. That wav stayed on disk and was excluded instead. The other four timestamped masters are not referenced and were moved (44.01 MB of wav):

| Moved | MD5 match |
|---|---|
| `assets/audio/Grid_Runnerlvl1_2026-08-06T184247.wav` | `music_lvl1.wav` |
| `assets/audio/Grid_Runner_Overdrive_lvl5_2026-08-06T185047.wav` | `music_lvl5.wav` |
| `assets/audio/Cyan_District_Menu_2026-08-06T183721.wav` | `music_menu.wav` |
| `assets/audio/Sub-Sector_Grind_2026-08-06T192900.wav` | `music_underground.wav` |

V1 battery PNG sidecars are not named in any `.gd` / `.tscn` / `.tres`. They were moved (19.36 MB of png). The imported `battery_pickup.glb` scene does reference the three loose sidecars (`texture_0`, normal, metallic). `battery_pickup.glb` itself stayed, because `Coin3D.gd` still has it as a fallback. QA loaded `battery_pickup_v2.glb` only. Reimport did not recreate the moved PNGs.

| Moved |
|---|
| `assets/models/battery_pickup_texture_0.png` |
| `assets/models/battery_pickup_normal.png` |
| `assets/models/battery_pickup_texture_0_metallic_roughness.png` |
| `assets/models/battery_pickup_textures/base_color.png` |
| `assets/models/battery_pickup_textures/normal.png` |
| `assets/models/battery_pickup_textures/metallic_roughness.png` |

`assets/models/battery_pickup_v2_textures/` (base color + emission) is not what the v2 scene uses. The v2 scene points at the four jpgs. Those two PNGs were compressed, not moved. They still ship at 1.33 MB each.

---

## 3. Textures

`project.godot` already has `textures/vram_compression/import_etc2_astc=true`. Imports were lossless (`compress/mode=0`, WebP `VP8L`). Switched large textures to VRAM Compressed (`compress/mode=2`), mipmaps on, high quality on. After reimport, `vram_texture=true` and the AAB entries are `.astc.ctex` (GST2, no WebP).

| Set | Limit | Normal map | Result in the AAB |
|---|---:|---|---|
| 11 Meshy `*_texture_0.png` (4096, one shared MD5) | 2048 | off | 5.33 MB × 11 (was 18.72) |
| Speedboost albedo + normal, battery v2 jpgs, v2 base/emission | 1024 | on for `speedboost_pickup_normal.png` and `battery_pickup_v2_2.jpg` (lavender tangent normal). Off for the color maps | 1.33 MB each |
| Speedboost metallic/roughness (4096 but a flat 0.22 MB PNG) | 1024 | off | 1.33 MB. Fixed-rate ASTC is larger than the old tiny lossless file |

Left lossless on purpose:

- UI / HUD: menu background, launcher icons, player skin sprites, shadow.
- Road / floor tiles (`road_tile` 480×512, `far_tile` 720×512, `side_tile` 200×512). Already under the 2048 cap and under 0.1 MB together. Compressing them would not move the AAB and would soften the floor.
- Obstacle and pickup sprites (`obstacle_low` / `high` / `full`, `coin.png`, shield, magnet, and the other power-up icons). All are under 120 px. They are the red / orange / purple read. ETC2 blocks on those sprites were not worth a few kilobytes.

---

## 4. Meshy `.scn` (74.29 MB)

`gltf/embedded_image_handling=1` is Extract Textures. Each GLB is one clip of the same character. Source triangle count is the same on all 11. No mesh was decimated. LOD and shadow-mesh import flags were left as they were.

| Clip | Tris | Verts | GLB | Of which embedded PNG | Imported `.scn` |
|---|---:|---:|---:|---:|---:|
| Idle_12 | 284,172 | 156,307 | 34.98 MB | 23.89 MB | 6.75 MB |
| Jump_Over_Obstacle | 284,172 | 156,307 | 34.96 MB | 23.89 MB | 6.76 MB |
| Knock_Down_1 | 284,172 | 156,307 | 34.95 MB | 23.89 MB | 6.77 MB |
| Run_Jump_and_Roll | 284,172 | 156,307 | 34.98 MB | 23.89 MB | 6.78 MB |
| Run_Turn_Left | 284,172 | 156,307 | 34.95 MB | 23.89 MB | 6.75 MB |
| Run_Turn_Right | 284,172 | 156,307 | 34.94 MB | 23.89 MB | 6.75 MB |
| RunFast | 284,172 | 156,307 | 34.92 MB | 23.89 MB | 6.74 MB |
| Running | 284,172 | 156,307 | 34.92 MB | 23.89 MB | 6.74 MB |
| Skill_01 | 284,172 | 156,307 | 34.93 MB | 23.89 MB | 6.75 MB |
| Stumble_Walk | 284,172 | 156,307 | 34.96 MB | 23.89 MB | 6.76 MB |
| Walking | 284,172 | 156,307 | 34.93 MB | 23.89 MB | 6.75 MB |

The 11 PNGs are byte-identical. Decompressing `…Running….scn` gives 13.7 MB of scene data and one external path, the sibling `*_texture_0.png`. No PNG, WebP, or GST2 payload inside the `.scn`. The 74.29 MB is the skinned mesh plus the clip (and the importer's existing LODs/shadow meshes), not the albedo. The albedo is the separate `.ctex`, which is what the 2048 ASTC limit changed.

The `.scn` size is unchanged. Sharing one albedo across the 11 clips would drop about 53 MB more (10 of the 11 × 5.33 MB). That needs an import/scene change and was not done here.

---

## 5. QA, 40 s

```
godot --path . -- --qa --screenshots --qa-seconds=40
```

Godot 4.7.1.stable, Vulkan Forward Mobile, GTX 1070. Exit code 0. Auto-quit after 40 s of run, 23 shots in `screenshots/session_2026-09-24_203545/`. Robot loaded (`CyberRunnerModel` ready, core clips). Every battery log line was `battery_pickup_v2.glb`. Coins saved. Music paths that play (`music_menu.wav`, `music_underground.wav`, `lvl_01/05/10.ogg`) loaded. No script error during the run. On quit, the same null-material renderer lines and `18 ObjectDB instances were leaked at exit` as in Fas 42.

Shots checked: `shot_0001` (run start), `shot_0002`, `shot_0008`, `shot_0010`. The runner reads as the dark suited robot with cyan and magenta accents, not a missing texture. Coins read as yellow. Batteries read as green cells. LOW is the red/white barrier, HIGH is the orange barricade, FULL is the yellow barrel with the purple mark. `shot_0004` is the camera inside a green mesh for one frame. That is a QA camera clip, not a failed import.

---

## Files touched or moved

| Path | What |
|---|---|
| `export_presets.cfg` | Android Debug and Android Release `exclude_filter` only |
| 11 `assets/player/Meshy_AI_cyber_runner_rigged_biped/*_texture_0.png.import` | VRAM, mipmaps, size 2048, normal map off |
| `assets/models/speedboost_pickup_texture_0.png.import` | VRAM, mipmaps, size 1024 |
| `assets/models/speedboost_pickup_normal.png.import` | VRAM, mipmaps, size 1024, normal map on |
| `assets/models/speedboost_pickup_texture_0_metallic_roughness.png.import` | VRAM, mipmaps, size 1024 |
| `assets/models/battery_pickup_v2_0.jpg.import`, `_1.jpg`, `_3.jpg` | VRAM, mipmaps, size 1024 |
| `assets/models/battery_pickup_v2_2.jpg.import` | VRAM, mipmaps, size 1024, normal map on |
| `assets/models/battery_pickup_v2_textures/base_color.png.import` | VRAM, mipmaps, size 1024 |
| `assets/models/battery_pickup_v2_textures/emission.png.import` | VRAM, mipmaps, size 1024 |
| Four ElevenLabs wavs + six v1 battery PNGs, each with `.import` | Moved to `C:\Users\jimpa\Documents\Endless_Runner_archive\` |
| `builds/EndlessRunner-measure-43.aab` | New measure file |
| `screenshots/session_2026-09-24_203545/` | QA shots from this run. Excluded from the export |
| `progress_logs/43_size_fix.md` | This report |

Not moved, excluded instead: `assets/audio/Grid_Overdrive_lvl10_2026-08-06T190351.wav`.
