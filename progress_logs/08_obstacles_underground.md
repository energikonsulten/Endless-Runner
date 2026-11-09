# Progress Log – Cyberpunk Obstacles + Underground + Sequences

Follows `Develop docs/start/23_START_PROMPT_Obstacles_Underground.md` + `Develop docs/plans/21_Plan_Obstacles_Underground.md` + `Develop docs/prompts/22_prompts_Obstacles_Underground.md`.

---

## PROMPT 1 – New Cyberpunk Obstacle Visuals

**Status:** Complete

### Changes
- `Obstacle3D.gd` – stronger cyberpunk silhouettes + neon emission:
  - **LOW** → wide red neon barrier (jump)
  - **HIGH** → orange overhead frame accents (roll)
  - **FULL** → solid purple wall + clear **X mark** + magenta front stripe (change lane)
- Warning pulse timed to **~0.7s before impact** (distance = `speed * 0.7`), only when obstacle is on the **player’s current floor**
- Emission boost during warn window; yellow beacon retained
- `ObstacleFull3D.tscn` materials switched from cyan/blue train to purple/magenta wall look
- Floor-aware hit + jump-clear (street / train top / underground)

### How to test
Start a 3D run → red barriers, orange hangers, purple X-walls should pulse hard when approaching in your lane.

### Known issues
- Accent meshes are runtime-added (no new art assets)

---

## PROMPT 2 – Longer Sequence Obstacles + Choice / Required

**Status:** Complete

### Changes
- `Game3D.gd` – `_spawn_obstacle_sequence()` places **3–5** obstacles in a row
- **Optional route**: long FULL (train) chain on one lane + optional ramp; other lanes lightly pressured
- **Required / PATH LOCKED**: path lane has climbable trains; **other lanes fully blocked**
- Casual → more optional / safer spacing; Hardcore → tighter + higher required chance
- Regular single obstacles still spawn; sequences push spawn cooldown to avoid stacking

### How to test
Play ~10s → banners `OPTIONAL ROUTE` / `PATH LOCKED`. On required, only the free train lane is safe.

### Known issues
- Sequences currently street-focused (elevated via train tops, SS style)

---

## PROMPT 3 – Underground Floor (Core)

**Status:** Complete

### Changes
- Third floor: `floor_level = -1`, `floor_y_underground = -2.8`
- `Player3D`: `enter_underground()` / `exit_underground()` with invuln tween, collision pass-through, camera follow
- `Game3D.tscn`: `UndergroundFloor` StaticBody collision
- `ScrollingRoad3D`: dark red/purple underground slab + side walls + neon pipes + ceiling under street
- `FloorPortal3D` kinds: `UNDERGROUND_DROP` (3), `UNDERGROUND_EXIT` (4)
- Player always starts / resets / ad-revives on **street (floor 0)**

### How to test
Wait for `DROPZONE` (every 4th level) → walk into magenta drop → land in undergrid → find green `EXIT` climb out.

### Known issues
- Street floor remains solid (drop uses collision_mask toggle, not a true geometry hole)

---

## PROMPT 4 – Underground Spawn Logic (Choice + Reward)

**Status:** Complete

### Changes
- Entrance spawns on **level % 4 == 0** (levels 4, 8, 12…) on **one random lane**
- Always optional – ignore the drop to stay on street
- Inside: denser obstacles, **2× / high-value coins** (`configure_high_value(5)` magenta specials)
- Banner cues: `DROPZONE` / `UNDERGRID` / `EXIT` / `STREET`
- Stretch timer (~7.5s) + auto exit portal if still below
- Soft red/purple fog push while underground

### How to test
Reach level 4 (debug short levels ~12s) → drop in → scoop magenta high-value coins → exit pad.

### Known issues
- Underground density uses simple pack spawn (not full wave designer)

---

## PROMPT 5 – Cyberpunk Pop-up Text

**Status:** Complete

### Changes
| Old | New |
|-----|-----|
| CLOSE! | NEAR MISS |
| COMBO xN | SYNC xN / OVERCLOCK xN |
| Level banner | SYSTEM UPGRADE · LN |
| +N coins | CREDITS +N |
| MAGNET! / SHIELD! / … | MAG-LOCK / AEGIS / 2x CREDITS / BACKUP LIFE |
| FULL SPEED! | FULL THROTTLE |
| CONTINUED! | REBOOT |
| Underground | DROPZONE / UNDERGRID |

- Floating text: neon cyan outline, higher contrast

### How to test
Near-miss an obstacle, collect coins in a streak, level up – copy should feel cyberpunk.

### Known issues
- HUD layout unchanged (labels only)

---

## PROMPT 6 – Balance + Final Integration

**Status:** Working

### Verified
- Three layers coexist: train tops (1) / street (0) / underground (-1)
- Optional vs required sequences differ by mode
- Underground reward (dense + high-value coins) vs denser danger
- Casual vs Hardcore sequence cadence
- Start always street; death/restart resets underground state
- Godot 4.7 headless load of `Game3D.tscn` succeeds (no script errors)

### Final status
**working** – ready for playtest path: start → sequences → optional drop → required path → death → restart

### Known issues / follow-ups
- True geometry hole in street StaticBody not implemented (tween drop is stable)
- Sequence vs ramp overlap can feel busy at elite density – monitor in long Hardcore runs
- High-value coin look recolors mesh via script (no separate scene)

---

**Date:** 2026-08-04  
**Files touched:** `Obstacle3D.gd`, `ObstacleFull3D.tscn`, `FloorPortal3D.gd`, `Player3D.gd`, `ScrollingRoad3D.gd`, `Coin3D.gd`, `Game3D.gd`, `Game3D.tscn`, `LevelBanner.gd`
