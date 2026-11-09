# Long FULL Obstacles – Lane Shutdown
**Optimized for stability**

**Goal:**  
FULL-hinder (flak / buss / tåg) ska kunna vara 3–10× längre än idag.  
De ska kunna stänga en lane helt – man kommer inte förbi om man inte är uppe på flaket eller har hopp-boost.

### HARD RULES
- Execute **ONE prompt at a time**
- After each prompt → append summary to `progress_logs/14_long_full.md`
- Do not break existing systems (LOW/HIGH, ramps, underground, coins, power-ups, modes)
- Prefer small safe changes
- Game must still launch after every prompt

---

## PROMPT 1 – Make FULL Obstacles Variable Length

You are a senior Godot 4 developer. Optimize for stability.

**Task: Give FULL obstacles variable length (3–10× current)**

1. Find the current FULL / truck / train obstacle (ObstacleFull3D or equivalent).
2. Add support for variable length (scale in Z or longer mesh).
3. Allow length multiplier from ~3× up to ~10× the current short version.
4. Collision must match the visual length exactly.
5. Keep the ability to jump up onto the roof / flak and run on top.
6. Short version must still exist (for normal use).

When finished, write summary to `progress_logs/14_long_full.md` and stop.

---

## PROMPT 2 – Lane Shutdown Behaviour

You are a senior Godot 4 developer. Optimize for stability.

**Task: Long FULL can fully shut down a lane**

1. When a long FULL is placed on a lane, that lane is effectively blocked at street level.
2. Player on street level (floor 0) cannot pass through – must either:
   - Change to another open lane, OR
   - Be on top of the flak (floor 1) / have jump boost to reach the top.
3. Make the height clearly require being elevated (or strong jump).
4. Visuals must show it is a solid long barrier (strong silhouette + neon warning).
5. Do not break existing ramp-up onto truck logic.

When finished, write summary to `progress_logs/14_long_full.md` and stop.

---

## PROMPT 3 – Spawn Integration + Fairness

You are a senior Godot 4 developer. Optimize for stability.

**Task: Spawn long FULL fairly**

1. Long FULL (3–10×) should appear in sequences, not constantly.
2. When a long FULL shuts a lane, always leave at least one safe path (other lane or clear ramp/jump opportunity).
3. Casual = shorter longs + more warning. Hardcore = longer + tighter.
4. Coins can still appear on top of the long flak as reward.
5. After a long FULL section → short breathing room.
6. Test that player can still recover and that death feels fair.

When finished, write summary to `progress_logs/14_long_full.md` and stop.

---

## PROMPT 4 – Final Polish & Safety

You are a senior Godot 4 developer. Optimize for stability.

**Task: Final check**

1. Full test: normal FULL, long FULL (different lengths), jump onto flak, run on top, lane change around it.
2. Confirm collision is solid and length is correct.
3. Confirm no soft-lock if player is on the wrong lane.
4. Fix only real bugs.
5. Write final status + any remaining notes in `progress_logs/14_long_full.md`.

When finished, write the final summary and stop.
