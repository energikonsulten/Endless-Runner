# Progress Log – Long FULL Obstacles (Lane Shutdown)

Package: `37_START` + `36_prompts`  
Date: 2026-08-09  
(Also referred to as `progress_log_long_full` in the package docs.)

---

## PROMPT 1 – Make FULL Obstacles Variable Length

**Status:** Complete

### Changes
- `Obstacle3D` supports `length_multiplier` (1.0–10.0) via `setup(..., p_length_mul)` and `apply_length_multiplier()`
- Scales body mesh, collision box, stripe/neon, cab position, and climb roof to match Z length
- Short FULL (1×) still default for normal trucks
- Climb platform rebuilds for new length; despawn distance grows with train length

### Test
Spawn short + long FULL → roof runnable, hit box matches silhouette.

---

## PROMPT 2 – Lane Shutdown Behaviour

**Status:** Complete

### Changes
- Long FULL uses full collision half-depth for street hits → blocks lane for the whole body
- Street (floor 0) must lane-change or climb (roof / ramp); `_player_on_top` still clears roof runners
- Stronger warning lead-in for long FULL (`warn_dist` += body factor)
- Magenta neon bands along long roof for readable shutdown silhouette
- Side-entry / lane buffer still treat FULL as blocked when Z-overlapping

### Test
Stand in shut lane → death or forced dodge; run on top → safe.

---

## PROMPT 3 – Spawn Integration + Fairness

**Status:** Complete

### Changes
- `_spawn_long_full_shutdown()`: one shut lane + always one free street lane + optional light 3rd-lane pressure
- Length: **casual 3–6×**, **hardcore 5–10×**
- Spawn chance ~14% casual / ~22% hardcore (not constant)
- Coins on roof along length; safe-lane coin line; extra `_spawn_obs_cd` breathing room after
- Pattern 3 + ramp trains can spawn medium-long FULL with roof coins
- Short FULL still used for intro / normal patterns

### Test
Long section → free lane or roof path; then open stretch.

---

## PROMPT 4 – Final Polish & Safety

**Status:** Complete

### Checks
- Short FULL (1×) and long (3–10×) share same setup path
- Collision Z matches visual length; roof StaticBody length matches
- Soft-lock avoided: free lane always reserved on dedicated long spawn
- No intentional changes to LOW/HIGH, underground, power-ups, modes
- Headless scene load should still succeed with Game3D parse OK

### Remaining notes
- Ultra-long (10×) trains need enough despawn lead; `despawn_z_past_player` scales with length
- Ramp-up onto long flak still uses existing FloorPortal3D + FULL roof
- Balance: if long FULLs feel rare/dense, tune `long_chance` and breathing multipliers only

---

## Files touched
- `scripts/obstacles/Obstacle3D.gd`
- `scripts/main/Game3D.gd`
- `Develop docs/prompts/36_prompts_Long_Full_Obstacles.md` (sorted)
- `Develop docs/start/37_START_PROMPT_Long_Full.md` (sorted)
- `Develop docs/README.md` (package 14)
- `progress_logs/14_long_full.md` (this file)
