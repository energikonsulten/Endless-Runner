# 24 — Battery bank economy (2026-09-19)

## Build
- Prompt: `Develop docs/start/_jeff_run_battery_economy.txt`
- Coin pickups treated as batteries. Run energy bank 0–100 drains while the run is live; pickup recharges a fixed amount. Empty bank uses the existing `Player3D.kill()` path (Casual continue unchanged).

## Changes
- HUD: `BATTERY` % + bar under SCORE (SafeArea-padded). Old `COINS` run counter hidden.
- Drain: Casual 2.15/s (~46 s empty), Hardcore 2.85/s (~35 s). Pickup +9, capped at 100. Score still gains from pickups.
- Empty bank → same death as obstacle hit. Extra life / video continue refill. QA god does not die (bar can hit 0).
- Pickup look: cyan cylinder placeholder; swaps to Meshy `assets/powerups/battery.glb` if it lands.
- Pickup SFX: `assets/audio/battery.wav` (temp chirp); ElevenLabs file at that path replaces it. Falls back to `coin.wav`.
- Magnet still pulls batteries. Spawn lanes / unreachable fixes / UG / floors / ads / export untouched.

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=50`
- Exit 0, no SCRIPT ERROR, 24 PNGs
- Session: `screenshots/session_2026-09-19_194228/`
- HUD: shot_0001 `BATTERY 100`; 0002 `91` (drain); 0009 `100` after pickups; 0024 `71`
- Cyan cell pickups on open lanes. Hits still gated on `qa_god`. Empty-bank death path: `_trigger_battery_empty_death()` → `Player3D.kill()`
- Placeholder SFX until Godot imports `battery.wav` (falls back to `coin.wav`)
