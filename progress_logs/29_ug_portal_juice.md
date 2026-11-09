# 29 — Underground enter/exit visual juice (2026-09-19)

## Build
- Prompt: underground enter/exit visual juice pass (Godot 4, Cyber Runner)
- Goal: DROPZONE / SURFACING read as a cyber portal beat without rewriting floors or ug_lift jump tilt.

## Changes
- FloorPortal3D UG drop: dark well + neon magenta rim, emissive pulse, light shaft, 8 sparks, omni (no shadows). Consume flash.
- Auto-surface: amber ring + shaft burst at player; SURFACING HUD held ~3 s (amber).
- Player3D: FOV squeeze + local Y dip on enter; FOV widen + local Y lift on exit. No pitch. Jump cam untouched.
- DROPZONE banners when the hole is in frame (not 80 m out) and again on land.
- Optional whoosh: pitched dropzone sting under existing drop_ug / exit_ug.

## Untouched
- UG ≤15 s denser, battery/speedboost/difficulty numbers, floor layout, ads, export, hit-kill / empty-bank.

## Files
- `scripts/systems/FloorPortal3D.gd`
- `scripts/player/Player3D.gd`
- `scripts/main/Game3D.gd`
- `autoload/AudioManager.gd`

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=50`
- Exit 0, no SCRIPT ERROR, 28 PNGs
- Session: `screenshots/session_2026-09-19_212225/`
- Timeline: `0011` ug_enter STREET (magenta shaft/rim) → `0012` DROPZONE HUD → `0013` ug_enter UNDER + DROPZONE → ug_jumps (no pitch tilt) → `0022` SURFACING amber ring/shaft + HUD → `0026` ug_exit STREET
- Hits still kill / empty bank still kills: Obstacle3D.kill + `_trigger_battery_empty_death` untouched. `--qa` god skips hits by design.
