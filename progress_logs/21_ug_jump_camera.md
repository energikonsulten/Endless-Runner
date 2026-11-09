# 21 — Underground jump camera (2026-09-18)

## Build history
1. `_jeff_run_ug_jump_camera.txt` — exit 1 (max turns 40); partial clamp on `is_jumping`
2. `_jeff_run_ug_jump_camera_retry.txt` — exit 0 (max turns 60) ~20:09 Europe/Stockholm

## Fix
- Root cause: `is_jumping` cleared same physics frame as takeoff while still `is_on_floor`, so jump clamp never applied in air; cam rode through UG ceiling and looked at floor.
- Now: lock world-Y at standing UNDER height while airborne underground (`ug_lift`), softer pitch toward horizon. Exit tween skipped for this clamp.
- Street / Train / Sky unchanged. UG ≤15s denser untouched.

## Files
- `scripts/player/Player3D.gd` (primary)
- Earlier partial also touched `scripts/main/Game3D.gd` (19:35) — denser pass + any helper; jump fix landed in Player3D

## QA
- Session: `screenshots/session_2026-09-18_200752/` (26 PNGs)
- ug_jump samples: 0015, 0017, 0019, 0020, 0022, 0023, 0025 — robot in frame, track/obstacles visible, ceiling only vanishing-point wedge
- ug_exit: 0026 STREET
