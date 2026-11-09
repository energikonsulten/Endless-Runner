# 23 — Unreachable coins / power-ups (2026-09-18)

## Build
- Prompt: `Develop docs/start/_jeff_run_unreachable_coins.txt`
- File: `scripts/main/Game3D.gd`, `scripts/powerups/PowerUp3D.gd`

## Unreachable cases blocked
1. **Street-height pickup inside a FULL hull** — no lane-change into the wall; jump path is the roof (Y rel ≥ 2.15), not run-height coins in the tube.
2. **Jump-height pickup on a HIGH** — jump hits HIGH; roll stays on the ground.
3. **Dead-band Y (0.88–1.92)** and **floaters above jump peak** that are not sky (≥3.35).
4. **Sky-height pickup with no glass/pad** on that lane at Z.
5. **Power-up at street Y while underground** — `PowerUp3D.setup` now uses UG floor Y.
6. **Random coin/power-up lane sitting on a blocked path** — snap to an open lane (magnet is not the path).

## Kept
- Ramp → truck trails (`allow_mid`)
- Jump-chain peak coins (`chain_step`)
- Roof coins on FULL (Y ≈ 2.5)
- UG ≤15s denser counts/intervals
- UG jump camera, floor systems, robot, audio, HUD, ads

## QA
- Command: `godot --path . -- --qa --screenshots --qa-seconds=50`
- Session: `screenshots/session_2026-09-18_203606/` (25 PNGs)
- Boot: `[Game3D] QA GOD mode`, intro hyperloop + ramp trail, UG ≤15s, sky path
- No SCRIPT ERROR. Hits still gated on `qa_god` (Play without `--qa` still kills)
- Shots: street coins on open lanes; roof coins on FULL; sky coins on glass; UG coins on the free path
