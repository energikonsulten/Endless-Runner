# 30 — Jump-boost down collision (2026-09-20)

## Goal
Airborne + down over a jump-boost (or boost→obstacle gap) must not clip through the pad into a fatal hit.

## Bug
`take_ramp_up()` did not clear `_fast_falling` (sky ramp did). Dive lerp cancelled the launch same frame; thin pad volume (~1.5 m) was often missed when ducking from above — worst on tight boost→train.

## Fix (smallest safe)
- Airborne + down overlapping a jump-boost: land/launch on the pad.
- Pad just ahead: down-cancel does not skip the volume.
- Tight boost→obstacle: pad wins; real hits still kill. Empty bank untouched.

## QA
- `godot --path . -- --qa --screenshots --qa-seconds=45` exit 0
- Session: `screenshots/session_2026-09-20_150733/` (29 PNG)
- `RAMP BOOST` + `SKY RAMP` triggered; no SCRIPT ERROR

## Files
- `scripts/player/Player3D.gd`
- `scripts/systems/FloorPortal3D.gd`
- `scripts/obstacles/Obstacle3D.gd`

## Untouched
Battery, speedboost, UG deepen, neon bridges, ads, export.
