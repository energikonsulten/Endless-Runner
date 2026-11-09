# 37 — Battery +1%/cell economy retune (2026-09-20)

## Goal
One battery pickup recharges **+1%** of the bank (was +9). Drain + street spawn retuned so Casual L1 skilled break-even stays ≈ 1 cell every 2–3 s — not “need 2 batteries per second.”

## Numbers
- Base recharge **+1.0** (cap 100). Speedboost still multiplies that amount (`speedboost_battery_mul` 1.75).
- Charge Boost **+0.25 per shop level** (was +1.5). L0 = +1.0/cell, L5 ≈ **+2.25**/cell.
- L1 drain bases: Casual **0.45**/s, Hardcore **0.60**/s.
- Formula unchanged: `drain = base * (1 + 0.05 * (level - 1)) * saver_mul`
- Casual curve: L1=0.450/s, L2=0.473, L5=0.540, L10=0.652, L15=0.765, L20=0.878
- Empty bank still `_trigger_battery_empty_death()` → `Player3D.kill()`. Extra life / video continue refill unchanged.
- Coin/battery no-overlap helper and `BATTERY  N%` HUD unchanged.

## Spawn audit
Street battery knobs nudged slightly after the recharge cut (was interval 1.15 / chance 0.48):

- interval **1.05** s, chance **0.52** (UG still uses the same knobs × tighter mul)
- Ramp / bridge / jump-chain trail *counts* unchanged
- QA ~30 s: **416** batteries spawned (includes intro + QA train/sky/jump-chain packs)
- Street cadence ≈ 1 line / 2.0 s → skilled play catching ~1 cell per line matches 1 cell / 2–3 s at Casual L1 (drain 0.45 / recharge 1.0)

## Untouched
Shop prices / upgrade ids, gold coin economy, overlap rewrite, UG watch/continue, ads, export, floors, obstacles. Hits still `Player3D.kill()` (qa_god CLI only).

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=50`
- Exit 0 (~61 s wall), no SCRIPT ERROR / Parse Error
- Session: `screenshots/session_2026-09-20_210842/` (27 PNG)
- Log: `recharge=+1.0 (upgrade 0)` · `Casual L1 drain=0.450/s` · `Hardcore base=0.60` · `charge_boost step=+0.25`
- Log: `spawn ~30s: 416 batteries spawned (street/ramp/bridge/UG; skilled break-even ≈ 1 cell / 2-3 s Casual L1)`
- Live curve L1 drain=0.450/s casual. Upgrades charge+0. Hits still gated on `qa_god`. Empty-bank death path untouched

## Files
- `scripts/main/Game3D.gd`
- `scenes/main/Game3D.tscn`
- `scripts/systems/UpgradeCatalog.gd`
- `progress_logs/37_battery_one_pct_economy.md`
- `progress_logs/README.md`
