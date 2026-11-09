# 26 — Speedboost power-up (2026-09-19)

## Build
- Prompt: `Develop docs/start/_jeff_run_speedboost.txt`
- New power-up slot (not magnet). Pickup: +22% run speed for 10 s; battery pickups recharge 1.75×. Spawn ~once per minute.

## Changes
- `PowerUp.Type.SPEEDBOOST` (5). Amber lightning pickup (`SpeedBoost3D.tscn`); Meshy `assets/powerups/speedboost.glb` swaps in if present.
- Duration 10 s. First spawn 8 s, then 60 s cooldown after spawn/pickup (Hardcore 72 s).
- Scroll multiplier 1.22 via `_scroll_speed_now()` (LevelManager `world_speed` unchanged). Battery recharge `×1.75` while active. Drain / empty-kill / UG / unreachable lanes untouched.
- HUD: SyncLabel `BOOST` under SCORE on pickup; PowerUpLabel `BOOST 10s` while active.
- SFX: `assets/audio/speedboost.wav` if present, else `powerup.wav`.

## Files
- `scripts/powerups/PowerUp.gd`
- `scripts/powerups/PowerUp3D.gd`
- `scenes/powerups/SpeedBoost3D.tscn`
- `scripts/systems/PowerUpController3D.gd`
- `scripts/main/Game3D.gd`
- `scenes/main/Game3D.tscn`
- `scripts/player/Player3D.gd`
- `autoload/AudioManager.gd`
- `autoload/AnalyticsManager.gd`
- `scripts/menus/LoadingScreen.gd`

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=50`
- Exit 0, no SCRIPT ERROR / Parse Error, 26 PNGs
- Session: `screenshots/session_2026-09-19_202748/`
- Log: `[Game3D] speedboost first=8.0s interval=60.0s` then `speedboost spawned lane=1 floor=1`
- SFX placeholder: `speedboost.wav not imported yet — powerup.wav placeholder`
- HUD: BATTERY drain 100→91 (shot_0001/0002); hits still gated on `qa_god`. Empty-bank death path untouched (`_trigger_battery_empty_death()` → `Player3D.kill()`).
- Active path (code): `PowerUpController3D` 10s timer + `get_run_speed_multiplier()` 1.22 / `get_battery_recharge_multiplier()` 1.75; HUD `BOOST Ns`.
