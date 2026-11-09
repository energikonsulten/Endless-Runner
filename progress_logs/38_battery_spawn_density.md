# 38 — Battery spawn density retune (2026-09-20)

## Goal
Cut battery flood after the +1%/cell economy. First ~30 s Casual L1 should show roughly **10–18 live batteries** (not hundreds of historical instances). Skilled break-even stays ≈ 1 cell / 2–3 s.

## Street knobs
Was interval **1.05** s / chance **0.52**. Now:

- interval **2.4** s, chance **0.42**
- Street lines **1–2** (was 3–7); jump-arc 3; second-lane extra rare

## Other paths (denser than street, not a flood)
- Intro: 2+2+2 + roof 2 (gold lines untouched)
- Ramp→truck: 2 lead-in + 4 parabola + 3 roof (was 7+8+6–7)
- Sky climb **6** / glass **6–7** (was 16 / 16–19)
- Jump chain: peak + 1 landing per pad (was peak + rise + 3 landings)
- UG ticker: chance 0.58 / interval ×0.72, lines 2–3 (was 0.82 / ×0.58 / 5–7)
- UG reward pack + cluster lines shortened; obstacles in those packs unchanged
- Obstacle-adjacent street lines 1–2 (was 4–10)

## Untouched
Recharge **+1.0**, Casual L1 drain **0.45**/s, Hardcore **0.60**, saver / charge_boost, gold coin spawn (2.25 / 0.55), coin/battery overlap, `BATTERY  N%` HUD, shop, UG continue/watch, ads, export, floors, obstacle placement.

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=50`
- Exit 0 (~86 s wall), no SCRIPT ERROR / Parse Error
- Session: `screenshots/session_2026-09-20_212135/` (28 PNG)
- Log: `recharge=+1.0 (upgrade 0)` · `Casual L1 drain=0.450/s` · `Hardcore base=0.60` · `charge_boost step=+0.25`
- Log: `battery spawn street interval=2.4 chance=0.42`
- Log: `spawn ~30s: 18 batteries live (129 spawned; street interval=2.4 chance=0.42; skilled break-even ≈ 1 cell / 2-3 s Casual L1)`
- 30 s sample landed in QA UG (L2); live **18** is top of 10–18 band. Historical spawned 129 (was 416).

## Files
- `scripts/main/Game3D.gd`
- `scenes/main/Game3D.tscn`
- `progress_logs/38_battery_spawn_density.md`
- `progress_logs/README.md`
