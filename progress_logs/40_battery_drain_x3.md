# 40 — Battery drain ×3 base (2026-09-21)

## Goal
Battery bank drains **3 times as fast from the start**. Keep the existing faster-per-level scale. Empty bank still death. Do not retune spawn.

## Numbers
- Casual L1 base **1.35**/s (was 0.45). Hardcore base **1.80**/s (was 0.60).
- Formula unchanged: `drain = base * (1 + 0.05 * (level - 1)) * saver_mul`
- Casual curve: L1=1.350/s, L2=1.418, L5=1.620, L10=1.958, L15=2.295, L20=2.633
- Recharge **+1.0**. Charge Boost **+0.25**/lvl. Battery Saver mul unchanged (`saver_mul=1.00` at upgrade 0).
- Street spawn still interval **2.4** / chance **0.42** (fas 38). Overlap + `BATTERY N%` HUD untouched.

## Untouched
Shop prices, coins, UG continue, ads, export, obstacles, floors. Hits still `Player3D.kill()` (qa_god CLI only). Empty bank still `_trigger_battery_empty_death()` → `Player3D.kill()`.

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=45`
- Exit 0 (~77 s wall), no SCRIPT ERROR / Parse Error
- Session: `screenshots/session_2026-09-21_211540/` (27 PNG)
- Log: `Casual L1 drain=1.350/s` · `Hardcore base=1.80` · `recharge=+1.0 (upgrade 0)` · `saver_mul=1.00`
- Log: `battery drain formula: base*(1+0.05*(level-1))*upgrade_mul additive L1=base recharge=+1.0+0.0 saver_mul=1.00`
- Live: L1 drain=1.350/s then L2 drain=1.418/s casual
- Spawn log unchanged: `battery spawn street interval=2.4 chance=0.42`
- Quit printed 4 engine `Parameter "material" is null` lines plus an ObjectDB leak warning. Renderer shutdown noise, not a script error, and not from this drain change.

## Files
- `scripts/main/Game3D.gd`
- `progress_logs/40_battery_drain_x3.md`
- `progress_logs/README.md`
