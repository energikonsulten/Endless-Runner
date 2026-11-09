# 32 — Battery road contrast (2026-09-20)

## Goal
Batteries blended into street/deck (dark baked GLB, no emission). Darker core + brighter mint neon rim so pickups pop at a glance.

## Change
- `battery_pickup.glb` already wired — no new Art drop. Godot material pass only.
- Dark graphite albedo multiplier; baked texture used as emission so cyan/magenta bands glow.
- Unshaded inverted-hull rim (mint, not street-edge cyan). One extra pass, no new particles.
- Slight visual scale 1.22 (HV 1.36 / UG 1.28). Collision sphere 0.55 unchanged.
- Bob 0.06 → 0.07 (still local-only). Spawn / recharge / drain untouched.

## QA
- `godot --path . -- --qa --screenshots --qa-seconds=40` exit 0 (~109 s)
- No SCRIPT ERROR / Parse Error
- Session: `screenshots/session_2026-09-20_152859/` (23 PNG)
- Log: `[Coin3D] battery mesh res://assets/models/battery_pickup.glb`
- Shots: mint rim + dark core vs asphalt (0001 jump-chain, 0003 train landings, 0005/0006 sky line, 0013 UG). Distinct from road neon.
- Hits still gated on `qa_god` (`Player3D.kill` untouched). Empty-bank death path untouched (`_trigger_battery_empty_death`).

## Files
- `scripts/powerups/Coin3D.gd`
- `scenes/powerups/Coin3D.tscn`

## Untouched
Drain/level, coins/upgrades, neon bridge lanes, ads, export.
