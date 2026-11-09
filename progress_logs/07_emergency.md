# Emergency Playable Pass – Progress Log

Follows `Develop docs/start/18_START_EMERGENCY.md` + `Develop docs/prompts/17_EMERGENCY_PLAYABLE_PASS.md`.

**Status:** Executed (code already in tree from emergency feel pass). Smoke-tested clean.

---

## Checklist vs requirements

| # | Requirement | Status | Where |
|---|-------------|--------|--------|
| 1 | Camera SS (behind/above, 3 lanes, large player) | **Done** | `Player3D.gd` cam: z≈4.85, y≈2.75, pitch −16.5°, FOV 52–60, scale 1.48 |
| 2 | Robot premium silhouette / materials / glow | **Done** | `_apply_colors()` stronger metal + visor/eyes/leg lights |
| 3 | Jump snappy/weighty, roll low/clear | **Done** | jump_force 10.8, gravity 32, jump phases + landing roll/slide anim |
| 4 | Floors one world via ramps (not two dimensions) | **Done** | upper Y **2.45** (was 3.6); supports/scaffolding; ramp FOV mild |
| 5 | Obstacles readable shapes/colors | **Done** | LOW chevron barrier, HIGH hang-gate, FULL blue crate + beacons |
| — | No new features / systems intact | **Done** | Controls, score, PUs, modes untouched |
| — | Log this file | **Done** | This document |

---

## What changed (summary)

### Camera
- Subway Surfers chase: behind + slightly above, gentle lateral follow
- Player larger (`visual_scale = 1.48`)
- No wild tilt/FOV; upper floor only slightly raises cam

### Robot
- Cleaner metallic materials, high-contrast glow accents
- Stronger visor/eye/leg light emission

### Jump & roll
- Jump: stretch → hang → landing squash; faster fall after apex
- Roll: low flat slide, pitch forward, ~0.62s, head stays readable

### Floors
- Upper deck at **2.45 m** (train height) shared asphalt family
- Pillars/braces tie upper into street; ramp uses existing portal system
- Holes still drop to lower; start always lower

### Obstacles
- LOW = red barrier + yellow chevrons  
- HIGH = orange overhead gate  
- FULL = blue crate + bands  
- Bright yellow warning beacon

---

## How to test

1. Play → **Casual**
2. First 20 s: large robot, clear 3 lanes, dense neon sides
3. **W** jump (snappy), **S** roll (low slide)
4. Walk into **cyan ramp** → upper ~2.45 m (same track feel)
5. Orange **hole** → drop back to street
6. Read red / orange / blue obstacles at speed

### Smoke test (prior run)
- `RAMP UP` logged, DeathScreen OK, **no SCRIPT ERROR**

---

## Known residual issues

- Procedural robot (not imported high-poly mesh)
- Holes are trigger pads (not true mesh gaps in StaticBody)
- Optional: further ramp mesh that physically spans 0→2.45 continuously

**Emergency pass: complete.**

---

## Follow-up fix (SS trains — 2026-08-03)

User reported: W jump unreliable, camera under “lower floor” (only road visible), dual continuous roads wrong.

### Redesign
- **Removed** continuous upper road deck + UpperFloor StaticBody
- **Single street** only
- Blue **trains (FULL)** have climbable roofs — jump/run on top (SS style)
- **W jump** uses coyote time + jump buffer (reliable every press when near ground)
- Camera further back (z=6.2, y=3.4, pitch −22°) so robot is always framed
- Ramp = boost jump onto trains (not world teleport)
- Obstacles spawn only on street; readable on ground

### Test
Play → see robot + red/orange/blue street obstacles → W always jumps → land on blue train roof → run on top.
