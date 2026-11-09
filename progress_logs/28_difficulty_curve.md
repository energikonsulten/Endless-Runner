# 28 — Gradual difficulty curve (2026-09-19)

## Goal
Verify the run gets gradually harder over time. Density was **flat 1.0 from L1–L15** (only speed stepped). Tune existing LevelManager / Game3D knobs only.

## Gap
- Speed already ramped per level (Casual +1.2 m/s, Hardcore +1.55).
- Spawn CD in time already shrank via `interval * (12 / speed) / dens`.
- `_density_scale` stayed **1.0 until L16**. FULL shutdown chance was a constant 0.34 / 0.42 after intro.

## Fix (existing knobs)
`_density_scale` now lerps L1→L15, then the old post-15 ceiling. FULL chance tracks density (capped 0.62). Intro CD extra + min_gap unchanged. Shutdown still leaves a free lane. Battery / speedboost / UG / neon bridges untouched.

Numbers from live knobs (`Game3D.tscn` base 13.5, spawn interval 1.55; Casual step 1.2 / Hardcore base+2.5 step 1.55 interval 1.24). QA printed the Casual table.

### Casual (base 13.5, step 1.2, interval 1.55)

| Band | Level | t | speed | dens | FULL | spawn CD |
|------|-------|---|-------|------|------|----------|
| Early / intro | L1 | 0–30 s (intro 26 s) | 13.5 | 1.00 | 0.00 | 2.14 s |
| Early→mid | L2 | 30 s | 14.7 | 1.02 | 0.35 | 1.24 s |
| Mid | L5 | 120 s | 18.3 | 1.08 | 0.37 | 0.94 s |
| Mid→late | L10 | 240 s | 24.3 | 1.18 | 0.40 | 0.70 s (min_gap) |
| Late | L15 | 360 s | 30.3 | 1.28 | 0.44 | 0.70 s |
| Elite | L20 | ~480 s | 31.1 | 1.48 | 0.50 | 0.70 s |
| Ceiling | L24+ | | ~32.0 | 1.65 | 0.56 | 0.70 s |

### Hardcore (base 16.0, step 1.55, interval 1.24)

| Band | Level | speed | dens | FULL | spawn CD |
|------|-------|-------|------|------|----------|
| Intro 16 s | L1 | 16.0 | 1.00 | 0.16 | 1.16 s |
| L2 | | 17.6 | 1.03 | 0.43 | 0.83 s |
| L5 | | 22.2 | 1.11 | 0.47 | 0.60 s |
| L10 | | 30.0 | 1.24 | 0.52 | 0.55 s (min_gap) |
| L15 | | 37.7 | 1.38 | 0.58 | 0.55 s |
| L20 | | 38.7 | 1.66 | 0.62 cap | 0.55 s |
| Ceiling | | ~40.8 | 1.85 | 0.62 | 0.55 s |

Level durations unchanged: L1–L4 = 30 s each (L5 at 120 s); L5+ = 24 s each.

## 30 s check
First 30 s = L1 Casual: dens 1.00, FULL shutdown 0 (seeded intro trucks only), spawn CD 2.14 s, pattern 1 only, sequences delayed 22 s. Fair. QA 55 s hit L2 (speed 14.7 / dens 1.02 / FULL 0.35 / CD 1.24 s).

## Untouched
Hits still `Player3D.kill()` (qa_god CLI only). Empty bank still `_trigger_battery_empty_death()` → `kill()`.

## QA
- `godot --path . -- --qa --screenshots --qa-seconds=55` exit 0 (~67 s)
- Session: `screenshots/session_2026-09-19_210359/` (31 files)
- No SCRIPT ERROR / Parse Error
- Log lists curve table L1→L20 (all knobs increase) and live `curve L1` then `curve L2`

## Files
- `scripts/main/Game3D.gd`
- `progress_logs/28_difficulty_curve.md`
- `progress_logs/README.md`
