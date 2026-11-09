# Screenshot QA + Hyperloop fix – session_2026-08-09_202725

## Session notes
- 11 shots, L1 only (~60s), death
- Screenshots correctly oriented (flip_y fix worked)
- Character upright, facing run direction
- HUD floor labels OK (STREET / TRAIN)
- **No long lane-block trucks visible** — only short magenta X cubes / boost pads

## Root cause
FULL obstacles almost always spawned at `length_mul ≈ 1` (short cube). Long spawn chance was only ~14% and easy to miss in a short L1 run. Visual was a single box — length hard to read.

## Fix
1. FULL rebuilt as **hyperloop**: multi-segment pods, cyan rings, side rails, front X face, climbable roof
2. Lengths: casual **3–8.5×** (~10–30 m), hardcore **3.5–10×**
3. Spawn rate raised (~34–42% + forced early loops)
4. Intro: **two hyperloops** (4.5× and 3.5×) immediately visible
5. Ramp packages always attach a real hyperloop (never mul=1 cube)

## Verified headless
- Intro: plat 15.8 m + 12.3 m, HyperloopVisual kids 17 / 15
- Runtime spawn: mul 3.6, multi-part mesh

## Follow-up for player
Run again — you should see long magenta/cyan segmented tubes shutting a lane with roof coins.
