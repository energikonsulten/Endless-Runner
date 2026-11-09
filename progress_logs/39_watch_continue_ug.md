# 39 — Watch / extra life continue from Underground (2026-09-20)

## Goal
Casual "watch: extra life" after an underground death must resume a coherent Street run — no half-UG road, wrong camera Y, leftover DROPZONE/portal juice, or UG fog while standing on street.

## Resume strategy
**Force Street** (preferred). There is no complete UG-restore path (road + env + Y + portal). Continue already snapped the player to street Y via `reset_for_new_run()`, but the world stayed underground.

## Trace
DeathScreen `reward_extra_life_requested` → `Game3D._on_reward_extra_life` (Hardcore returns) → AdManager rewarded → `_on_rewarded_life_earned` → `_continue_after_rewarded` → `_reset_player` / `Player3D.reset_for_new_run`.

Bug: `_reset_player` early-returned after player reset and only cleared `_underground_active` / timer. Street mesh stayed hidden (`set_street_layer_visible(false)`), UG fog/key light kept lerping, drop/exit Y tween could still finish, portal FOV/dip leftover.

## Fix
- Continue captures UG (`_underground_active`, `floor_level == -1`, or `underground_*` transition) **before** reset.
- `_force_surface_to_street()`: clear UG flags, show street layer, `AudioManager.set_underground(false)`, snap player+camera to street Y, kill portal bursts, hide DROPZONE/SURFACING HUD, snap env via `_update_underground_env(10.0)`.
- `_reset_player` always restores street layer + UG flags (safety net for play-again too).
- `Player3D.reset_for_new_run` kills `_floor_tween` (enter/exit UG) and snaps chase cam / portal juice.

Casual continue unchanged otherwise (battery = `battery_start`, 2 s invuln, controls unlocked). Hardcore video continue still blocked.

## Untouched
Battery +1%/drain/spawn density, coin overlap, HUD %, shop, ads wiring beyond this continue hook, export, obstacle types, UG ≤15 s denser numbers.

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=55`
- Exit 0 (~68 s wall), no SCRIPT ERROR / Parse Error
- Session: `screenshots/session_2026-09-20_213437/` (31 PNG)
- UG path in QA: `ug_enter` UNDER → SURFACING → `ug_exit` STREET (`shot_0029` street_city). God-mode does not die, so watch-continue was not fired.
- Code path (not playtested): `_continue_after_rewarded` → `_resume_was_underground()` → `_force_surface_to_street()`. Log assert when it fires: `continue force STREET — ug_active=false floor=0 exit_spawned=false exit_warned=false street_layer=on`.

## Files
- `scripts/main/Game3D.gd`
- `scripts/player/Player3D.gd`
- `progress_logs/39_watch_continue_ug.md`
- `progress_logs/README.md`
