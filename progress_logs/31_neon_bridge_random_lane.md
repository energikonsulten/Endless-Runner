# 31 — Neon bridge random lane (2026-09-20)

## Goal
Jump-chain neon steps no longer climb in one straight lane; each step/landing can differ (±1 max) so lane changes stay playable.

## Change
- Jump chain (4 lime steps): random lane per step, adjacent often differ, max ±1 lane.
- Batteries stay on steps + landings at that step's lane (density from pass 27).
- QA forces a lane zigzag so shots show it (`lanes=[0,1,0,1]`).
- Jump-boost down fix (Player3D / FloorPortal3D / Obstacle3D) untouched.

## QA
- `godot --path . -- --qa --screenshots --qa-seconds=50` exit 0
- Session: `screenshots/session_2026-09-20_151823/` (28 PNG)
- Log: `jump chain lanes=[0, 1, 0, 1]` (twice); shot_0003 zigzag on train

## Files
- `scripts/main/Game3D.gd`

## Untouched
Battery contrast, drain, jump-boost down, ads, export.
