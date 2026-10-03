# Fas 53: Android hang on LoadingScreen "Caching Game3D.tscn" at 0%

Date: 2026-10-03 (Europe/Stockholm). Target phone: OnePlus 12 (CPH2581), Android 16, arm64.

## Symptom
Phone stays on the loading screen at 0% with status "Caching Game3D.tscn". PC is fine. 0.2.1 was confirmed OK.

## Evidence (no device or emulator was available: `adb devices` empty, no AVD)
- The first preload item is Game3D.tscn. The status text is only set after `load_threaded_request` returned OK, and
  the bar only moves when that item leaves THREAD_LOAD_IN_PROGRESS. So the threaded request never finished.
- 0.2.8 (bbf8d99) does not contain Log.gd (it was exported before eeb584b), so the Fas 52b gate is not the cause.
  Log.gd resolves correctly in a PCK exported from HEAD and run on PC.
- AAB contents are consistent: no `res://` reference in any exported .scn is missing, the file list is identical to 0.2.1
  apart from the double_pickup files, class cache has the same 27 classes, arm64-v8a only, no export-filter casualty.
- LoadingScreen.gd preload list and polling logic are unchanged since 0.2.1. What changed is the Game3D dependency tree
  (more preloaded scenes and glb pickups, bigger scripts). Every preload was `load_threaded_request(path, "", true)`
  (use_sub_threads = true), which the phone's worker pool never completed.
- On PC the same request completes in about 1.5 s.

## Fix
- LoadingScreen preloads on the main thread, one resource per step (sync `ResourceLoader.load`). No worker threads,
  so no deadlock against the pool. The "Caching X" text is painted for 2 frames before each blocking load.
- 20 s budget: after that the remaining preload is skipped and an error line is shown on screen.
- A null result from load() is handled explicitly (error line on screen, keep going). Missing paths are skipped.
- Loaded resources are kept in `AssetWarmup.kept`. MainMenu no longer does its own threaded warmup; it takes Game3D from
  there or falls back to `load()` / `change_scene_to_file`.

## Rule
Do not use `ResourceLoader.load_threaded_request(..., use_sub_threads=true)` for the boot/Play path.
## Plan B (Fas 53b): SKIP_PRELOAD switch, default OFF
`scripts/systems/AssetWarmup.gd` has `const SKIP_PRELOAD := false` and `AssetWarmup.skip_preload()`
(the constant OR the `-- --skip-preload` command-line switch). When on:
- LoadingScreen does no pre-caching and goes straight to the menu (or the QA / selftest scene).
- AssetWarmup.spawn() does nothing.
- MainMenu skips its warmup. Play shows "Laddar..." for 2 frames, then loads Game3D with a plain `load()`.

0.2.10 / code 12 steps:
1. Set `const SKIP_PRELOAD := true` in scripts/systems/AssetWarmup.gd and commit that.
2. In export_presets.cfg set both presets to `version/code=12` and `version/name="0.2.10"` / `"0.2.10-debug"` (do not commit).
3. `godot --headless --path . --export-release "Android Release" builds/EndlessRunner-release-0.2.10-code12.aab`
4. Kill only the hung Gradle java process, then verify manifest, jarsigner, SHA256 and the protected hashes.