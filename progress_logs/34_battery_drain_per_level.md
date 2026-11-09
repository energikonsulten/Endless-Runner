# 34 — Battery drain per level (2026-09-20)

## Goal
Battery bank drains 5% faster per level. Empty bank still death. Pickup recharge unchanged.

## Formula (additive, not compound)
```
drain = base * (1 + 0.05 * (level - 1))
```
- Casual base 2.15/s, Hardcore base 2.85/s
- L1 = 1.00× base (intro fair, same as log 24)
- L2 = 1.05×, L5 = 1.20×, L10 = 1.45×, L20 = 1.95×
- Pickup recharge still +9. Empty bank still `_trigger_battery_empty_death()` → `Player3D.kill()`

## 30 s check
First 30 s = L1 Casual: drain 2.15/s, same as before (~46 s empty from 100). Fair.

## Untouched
Pickup charge amounts, battery contrast/v2 mesh, coins/upgrades shop, ads, export. Hits still `Player3D.kill()` (qa_god CLI only).

## QA
- `godot --path . -- --qa --screenshots --qa-seconds=40` exit 0 (~51 s)
- No SCRIPT ERROR / Parse Error
- Session: `screenshots/session_2026-09-20_154959/` (22 PNG)
- Log: `battery drain formula: base*(1+0.05*(level-1)) additive L1=base recharge=+9.0 unchanged`
- Curve table Casual: L1 drain=2.150/s, L2=2.257, L5=2.580, L10=3.117, L15=3.655, L20=4.192
- Live: L1 drain=2.150/s then L2 drain=2.257/s
- Hits still gated on `qa_god`. Empty-bank death path untouched (`_trigger_battery_empty_death()` → `Player3D.kill()`)

## Files
- `scripts/main/Game3D.gd`
- `progress_logs/34_battery_drain_per_level.md`
- `progress_logs/README.md`
