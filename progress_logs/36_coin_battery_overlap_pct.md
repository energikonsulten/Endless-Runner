# 36 — Coin/battery no-overlap + battery % HUD (2026-09-20)

## Goal
Gold coins and battery pickups must never spawn in the same lane/slot. Battery HUD always shows a `%` sign.

## Exclusion
Shared helper `_pickup_rival_occupies_slot(lane, spawn_z, kind)` on `_coins_root`:

- Before a **gold coin** spawn: reject if a live battery is on the same lane with `|Δz| ≤ z_near`.
- Before a **battery** spawn: reject if a live gold coin is on the same lane with `|Δz| ≤ z_near`.
- `z_near` = half lane width (~1.0, lanes at −2/0/+2) clamped to one pickup slot (1.0–1.4).
- Same-kind lines still stack as before. Dead/collected pickups are ignored.

Wired at both `_spawn_one_coin` and `_spawn_one_coin_at_y` (street, ramp, sky, jump-arc, UG, intro). Magnet still pulls both. Reachable-lane / height / unreachable obstacle filters unchanged.

## HUD
- Label: `BATTERY  73%` (`"BATTERY  %d%%" % pct`). Scene + fallback start as `BATTERY  100%`.
- SCORE and `COINS` wallet untouched. Bar still `show_percentage = false` (label carries the `%`).

## Untouched
Drain rate, recharge amount, shop upgrades, UG continue/watch, ads, export, floors, obstacles.

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=45`
- Exit 0 (~107 s wall), no SCRIPT ERROR / Parse Error
- Session: `screenshots/session_2026-09-20_205727/` (27 PNG)
- HUD: shot 0001 `BATTERY 100%`; 0002 `92%`; 0027 `77%`. SCORE + COINS wallet still present
- Shots: gold discs and cyan batteries on **separate** lanes/slots (0001 street, 0003/0005 train, 0006 sky). No stacked coin+battery
- Hits still gated on `qa_god`. Drain/recharge print unchanged (`casual=2.15` `recharge=+9.0`)

## Files
- `scripts/main/Game3D.gd`
- `scenes/main/Game3D.tscn`
- `progress_logs/36_coin_battery_overlap_pct.md`
- `progress_logs/README.md`
