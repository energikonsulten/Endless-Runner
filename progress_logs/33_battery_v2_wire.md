# 33 — Wire Art battery_pickup_v2 (2026-09-20)

## Goal
Swap Coin3D mesh to Art `battery_pickup_v2.glb` (dark body, strong emission). Keep v1 on disk as backup.

## After
Contrast material pass (log 32) ran first without v2 on disk. Art landed v2; this wire follows.

## Change
- Mesh: `res://assets/models/battery_pickup_v2.glb` (bounds = v1; collision 0.55 untouched)
- Material: Art emission map, Godot energy 4.0, dark albedo + mint rim
- Spawn / economy / drain / lanes / jump-boost untouched

## QA
- exit 0; log `[Coin3D] battery mesh ...battery_pickup_v2.glb`
- Session: `screenshots/session_2026-09-20_154103/` (20 PNG)

## Files
- `scripts/powerups/Coin3D.gd`
- `assets/models/battery_pickup_v2.glb.import` + textures imports
