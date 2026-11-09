# 27 — Neon bridge battery density

**When:** 2026-09-19 ~20:52 Europe/Stockholm  
**Build:** `_jeff_run_neon_bridge_batteries.txt` exit 0 (~9.4 min)  
**Session:** `screenshots/session_2026-09-19_205241/` (26 PNG)

## Goal
More reachable batteries on neon multi-step bridges so climbing feels rewarding. Keep unreachable filters; leave speedboost / battery drain / UG deepen alone.

## Changes
- **Jump chain** (4 lime neon steps): 1 peak battery per hop (lift kept) + 1 on climb + **3 on each landing**. Extra pickups do not use `chain_step` (no boost stack).
- **Sky climb:** 14→16 on climb, 16→19 on glass (spacing 1.05). Still `allow_mid` / unreachable filter.
- Ramp→truck, drain, speedboost art, UG, ads, export untouched.

## QA
- `godot --path . -- --qa --screenshots --qa-seconds=50` exit 0
- No SCRIPT ERROR / Parse Error
- QA GOD: jump chain → batteries on steps+landings
- Shot ~0003: lime steps with batteries on landings
- Shots ~0005–0007: sky glass denser battery line
- Hits still kill without `--qa`; empty bank still kills

## Files
- `scripts/main/Game3D.gd`

## Next (Director)
Difficulty curve audit.
