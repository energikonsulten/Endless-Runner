# 35 — Coins return + battery upgrades + shop economy (2026-09-20)

## Goal
Bring gold coins back as shop currency (separate from batteries). Add battery-focused shop upgrades. Tune spawn + prices so the first upgrade is 1–2 solid runs, not trivial.

## Economy targets
- Mediocre run ~20–35 coins
- Good run ~50–80 coins
- First existing upgrade still 1–2 solid runs (`base_cost` 30–40)
- New upgrades slightly pricier (`base_cost` 45–50, `cost_per_level` 35–40)
- Coins do **not** replace batteries for survival

## Price table (cost to buy next level)

| id | name | L0 | L1 | L2 | L3 | L4 | max |
|---|---|---:|---:|---:|---:|---:|---:|
| `run_speed` | Start Speed | 30 | 55 | 80 | 105 | 130 | 5 |
| `magnet_duration` | Magnet Time | 35 | 65 | 95 | 125 | 155 | 5 |
| `shield_duration` | Shield Time | 35 | 65 | 95 | 125 | 155 | 5 |
| `coin_value` | Coin Value | 40 | 75 | 110 | 145 | 180 | 5 |
| `slower_battery_drain` | Battery Saver | 45 | 80 | 115 | 150 | 185 | 5 |
| `battery_charge_boost` | Charge Boost | 48 | 86 | 124 | 162 | 200 | 5 |
| `speedboost_duration` | Boost Time | 50 | 90 | 130 | — | — | 3 |

First upgrade 30–40 coins ≈ 1 mediocre + a bit, or 1 good run. New battery upgrades 45–50 ≈ 1 good run or 2 mediocre.

## Spawn / pickup split
- **Batteries** (cyan cell / v2 mesh): bank recharge + score. Existing street / ramp / bridge / UG / jump-chain spawn kept. Magnet still pulls them.
- **Gold coins** (standing gold neon disc): shop wallet (`SaveManager.total_coins`). Own spawn (`interval` 2.25 s, `chance` 0.55, lines of 3–4) plus extras on ramps, sky glass, jump-chain landings, intro. Reachable-lane / height filters reused. Magnet pulls both (`_coins_root`).
- Batteries no longer call `add_coins`. Gold does.

## Upgrades (applied in Game3D)
- Keep: `run_speed`, `magnet_duration`, `shield_duration`, `coin_value` (now gold pickups only)
- Add: `slower_battery_drain` (−4% drain / level, max 5) as a **multiplier** on the existing `base*(1+0.05*(level-1))` formula
- Add: `battery_charge_boost` (+1.5 charge per battery pickup / level, max 5)
- Add: `speedboost_duration` (+1 s / level, max 3)

## HUD
- Left: SCORE + BATTERY bar (unchanged)
- Right: `COINS` = meta wallet (`total_coins`). Old BANK duplicate hidden.

## Untouched
UG deepen/portal, jump-boost down, bridge random lanes, drain-per-level *formula* (only extra shop multiplier), ads, export. Hits still `Player3D.kill()` (qa_god CLI only). Empty bank still `_trigger_battery_empty_death()` → `Player3D.kill()`.

## 30 s check
First 30 s = L1 Casual: drain 2.15/s unchanged at upgrade 0. Batteries still required to live. Gold coins are wallet only.

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=55`
- Exit 0 (~130 s wall), no SCRIPT ERROR / Parse Error
- Session: `screenshots/session_2026-09-20_160643/` (29 PNG)
- Log: `economy: gold coins=shop wallet; batteries=survival recharge+score`
- Price table printed (Start Speed L0=30 … Boost Time L0=50)
- Drain L1 Casual 2.150/s, saver_mul=1.00, recharge=+9.0 (upgrade 0)
- Shot 0001: gold discs + cyan batteries on street; HUD `COINS` wallet + `BATTERY` bar
- Shot 0003: batteries on train roof + gold on the side
- Shot 0028: shop lists Battery Saver / Charge Boost / Boost Time
- Hits still gated on `qa_god`. Empty-bank death path untouched

