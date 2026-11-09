# 20 — Underground shorter denser (2026-09-18)

## Build
- Prompt: `Develop docs/start/_jeff_run_ug_shorter_denser.txt`
- Grok CLI exit 0 (~11 min), terminal 19086
- Files: `scripts/main/Game3D.gd`, `scenes/main/Game3D.tscn`

## Changes (from Build summary)
- UG visit cap: 45 s → **15 s**, then auto-surface (SURFACING ~3 s before)
- Obstacle + coin density raised **only on UNDER**; Hardcore denser than Casual
- LOW red / HIGH orange / FULL purple kept
- Never two FULL in same Z-band; at least one open lane per Z-band
- Street / Train / Sky length untouched
- Camera / robot / audio / HUD / ads / export untouched

## QA
- Session: `screenshots/session_2026-09-18_192453/` (17 PNGs)
- Command: `godot --path . -- --qa --screenshots --qa-seconds=45`
- HUD: `QA GOD` + `QA WANDER` present
- Timeline: STREET/TRAIN/SKY → `shot_0012` ug_enter UNDER → dense UNDER (`0015`) → `SURFACING` (`0016`) → `shot_0017` ug_exit STREET
- Visual: red/orange/purple X obstacles + coin rows; center path open on enter
- Hit-kill without `--qa`: unchanged (no Player3D/Obstacle3D touch)

## Next (Director)
- UG camera hop-clip (not started)
- Auditor: review UNDER density + exit timing on this session
