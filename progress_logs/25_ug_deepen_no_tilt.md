# 25 — Underground deepen, no jump tilt (2026-09-19)

## Build
- Prompt: `Develop docs/start/_jeff_run_ug_deepen_no_tilt.txt`
- Goal: Jimmy dislikes UG jump camera tilt. Remove `ug_lift` pitch/Y clamps; deepen UG so chase cam keeps the track.

## Changes
- Reverted Player3D UG jump cam hacks (`ug_lift` pitch + world-Y lock). Street / Train / Sky cam unchanged.
- UG floor **−5.5 → −8.5**. Overhead slab stays just under street (`y = −0.18`); tunnel height **5.2 → 8.32**.
- Collision `UndergroundFloor` dropped with the run surface. Coins / obstacles / portals / power-ups share the new floor Y.
- Battery mesh + SFX already wired — verified, not re-done:
  - `assets/models/battery_pickup.glb`
  - `assets/audio/sfx_battery_pickup.ogg`
  - `assets/audio/sfx_battery_low_warn.ogg`
- UG ≤15 s denser, battery economy, ads, export, speedboost untouched.

## Files
- `scripts/player/Player3D.gd`
- `scripts/systems/ScrollingRoad3D.gd`
- `scripts/main/Game3D.gd`
- `scenes/main/Game3D.tscn`
- `scripts/obstacles/Obstacle3D.gd`
- `scripts/powerups/Coin3D.gd`
- `scripts/powerups/PowerUp3D.gd`
- `scripts/systems/FloorPortal3D.gd`

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=45`
- Exit 0, no SCRIPT ERROR, 24 PNGs
- Session: `screenshots/session_2026-09-19_201414/`
- Battery: `sfx_battery_pickup.ogg` + `sfx_battery_low_warn.ogg` wired; Coin3D mesh `battery_pickup.glb`
- Timeline: STREET/TRAIN/SKY unchanged → `0012` ug_enter UNDER → `0013`/`0015`/`0017`/`0018`/`0020`/`0021`/`0023` ug_jump (track in frame, no pitch tilt, ceiling only vanishing wedge) → SURFACING → `0024` ug_exit STREET
- HUD: BATTERY drain 100→93, QA GOD + QA WANDER
- Hit-kill / empty-bank: code paths untouched (Obstacle3D.kill + `_trigger_battery_empty_death`). `--qa` god skips hits by design.
