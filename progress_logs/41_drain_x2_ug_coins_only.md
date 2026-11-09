# 41 — Drain ×2 + UG coins only / no drain (2026-09-21)

## Goal
Double battery drain bases again (after fas 40). Underground: gold coins only, and no battery drain while the floor is UNDER. Resume drain on Street / Train / Sky.

## Numbers
- Casual L1 base **2.70**/s (was 1.35). Hardcore base **3.60**/s (was 1.80).
- Formula unchanged: `drain = base * (1 + 0.05 * (level - 1)) * saver_mul`
- Casual curve: L1=2.700/s, L2=2.835, L5=3.240, L10=3.915, L15=4.590, L20=5.265
- UNDER floor: effective drain **0** (bank frozen). Empty-bank death does not fire on UNDER. Street / Train / Sky use the formula again.
- UG spawn: batteries skipped. Gold coins still spawn (reward pack + gold spawner). Magnet and overlap helpers unchanged.
- Recharge **+1.0**. Charge Boost **+0.25**/lvl. Battery Saver mul unchanged (`saver_mul=1.00` at upgrade 0).
- Street spawn still interval **2.4** / chance **0.42**. `BATTERY N%` HUD untouched.

## Untouched
Shop prices, UG continue force-Street, ads, export, obstacle types, floors. Hits still `Player3D.kill()` (qa_god CLI only). Empty bank outside UNDER still `_trigger_battery_empty_death()` → `Player3D.kill()`.

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=50`
- Exit 0 (~81 s wall), no SCRIPT ERROR / Parse Error
- Session: `screenshots/session_2026-09-21_214305/` (27 PNG)
- Log: `Casual L1 drain=2.700/s (street)` · `Hardcore base=3.60` · `HC base=3.60` · `recharge=+1.0 (upgrade 0)` · `saver_mul=1.00`
- Log: `battery drain formula: base*(1+0.05*(level-1))*upgrade_mul additive L1=base recharge=+1.0+0.0 saver_mul=1.00`
- Live street: `battery bank 100/100 drain=2.700/s L1=2.70`
- Curve table casual drain matches the doubled bases (L1=2.700 … L20=5.265)
- UG enter: `UG drain=0` · `UG batteries spawned=0 UG coins spawned=2`
- UG exit: `UG drain=0` · `UG batteries spawned=0 UG coins spawned=9`
- Street spawn log unchanged: `battery spawn street interval=2.4 chance=0.42`
- After UG exit, street/jump-chain battery meshes spawn again
- UG shot `shot_0016_t56s_auto_Game3D_L2_ug_city.png` shows gold coins on UNDER, no battery pickups, `BATTERY 72%`
- Quit printed 4 engine `Parameter "material" is null` lines plus an ObjectDB leak warning. Renderer shutdown noise, not a script error, and not from this change.

## Files
- `scripts/main/Game3D.gd`
- `progress_logs/41_drain_x2_ug_coins_only.md`
- `progress_logs/README.md`
