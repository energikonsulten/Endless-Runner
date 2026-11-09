# 27 — Speedboost art wire (2026-09-19)

## Build
- Prompt: wire `speedboost_pickup.glb` + whoosh/end oggs. Placeholders only if assets missing.

## Changes
- Pickup mesh: `res://assets/models/speedboost_pickup.glb` (skip `*_hi`). Amber prism/glow hidden when glb loads.
- Activate SFX: `sfx_speedboost_whoosh.ogg`. Expire SFX: `sfx_speedboost_end.ogg`. Fallback `powerup.wav`.
- Duration 10 s / first 8 s / interval 60 s / speed 1.22 / battery 1.75 / HUD layout / hits / empty-bank kill untouched.

## Files
- `scripts/powerups/PowerUp3D.gd`
- `autoload/AudioManager.gd`
- `scripts/main/Game3D.gd`
- `assets/models/speedboost_pickup.glb.import` (Godot)
- `assets/audio/sfx_speedboost_whoosh.ogg.import` (Godot)
- `assets/audio/sfx_speedboost_end.ogg.import` (Godot)

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=40`
- Exit 0, no SCRIPT ERROR / Parse Error, 23 PNGs
- Session: `screenshots/session_2026-09-19_204049/`
- Log: `[PowerUp3D] speedboost mesh res://assets/models/speedboost_pickup.glb` then `speedboost spawned lane=1 floor=1`
- SFX: `speedboost whoosh SFX wired` / `speedboost end SFX wired`
- Hits still gated on `qa_god`. Empty-bank death path untouched.
