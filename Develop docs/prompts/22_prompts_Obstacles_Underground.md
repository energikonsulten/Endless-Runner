# Cyberpunk Obstacles + Underground + Longer Sequences
**Optimized for stability**

**Goal:**  
Tydliga cyberpunk-hinder, längre sekvenser med val/krav, underjord som risk/reward (var ~4:e nivå), och cyberpunk-pop-up-text.

### HARD RULES (must follow every prompt)
- Execute **ONE prompt at a time**. Never start the next before the current is finished and logged.
- After each prompt → append summary to `progress_logs/08_obstacles_underground.md`.
- **Do not break** existing systems: power-ups, scoring, SaveManager, modes (Casual/Hardcore), themes, robot character, ramps, ads, IAP, achievements.
- Prefer small, safe changes. Reuse existing scripts and patterns.
- If something already works, do not rewrite it unless required.
- After code changes: make sure the game still launches and a basic run is possible.
- Keep public methods and signals compatible.

---

## PROMPT 1 – New Cyberpunk Obstacle Visuals

You are a senior Godot 4 developer. Optimize for stability.

**Task: Make all obstacles clearly cyberpunk and readable**

1. Update obstacle models/meshes to strong silhouettes:
   - Low obstacle → wide red neon barrier (jump over)
   - High obstacle → orange overhead frame/bar (roll under)
   - Full block → solid purple wall with clear X mark (change lane)
2. Add strong neon emission / glow so they never blend into environment.
3. Keep collision shapes correct.
4. Add clear warning pulse ~0.7s before impact (only on player’s current floor).
5. Do not change spawn logic yet – only visuals + warning.

When finished, write a clear summary (what changed, how to test, known issues) into `progress_logs/08_obstacles_underground.md` and stop.

---

## PROMPT 2 – Longer Sequence Obstacles + Choice / Required

You are a senior Godot 4 developer. Optimize for stability.

**Task: Longer obstacle sequences with optional and required paths**

1. Create sequence spawner that can place 3–5 obstacles in a row.
2. Support two types of long obstacles:
   - **Optional**: Player can choose to go up on a long elevated section (risk/reward).
   - **Required**: Other lanes are blocked – player must take the upper path or crash.
3. Sequences can span current floors (lower ↔ upper).
4. Keep existing single obstacles working.
5. Casual = more optional / safer spacing. Hardcore = tighter + more required.

When finished, write summary to `progress_logs/08_obstacles_underground.md` and stop.

---

## PROMPT 3 – Underground Floor (Core)

You are a senior Godot 4 developer. Optimize for stability.

**Task: Add Underground as third floor**

1. Add new floor level below the lower floor (Underground).
2. Visual style: darker, red/purple neon, heavier fog.
3. Player can only enter via a clear drop/hole.
4. Camera and collision must stay stable when falling down and climbing back up.
5. Player starts every run on the normal lower floor (never Underground).
6. Keep existing ramp/upper system intact.

When finished, write summary to `progress_logs/08_obstacles_underground.md` and stop.

---

## PROMPT 4 – Underground Spawn Logic (Choice + Reward)

You are a senior Godot 4 developer. Optimize for stability.

**Task: Underground appears as optional risk/reward**

1. Underground entrance spawns roughly every 4th level.
2. Entrance is placed on **one random lane** only.
3. It is always optional – player chooses to drop or stay on normal path.
4. Inside Underground:
   - Denser / more dangerous obstacles
   - Significantly more coins (2–3×)
   - Special high-value coins
5. Clear visual + short text cue when entrance appears (“DROPZONE” or “UNDERGRID”).
6. Safe exit back to lower floor after a short stretch.

When finished, write summary to `progress_logs/08_obstacles_underground.md` and stop.

---

## PROMPT 5 – Cyberpunk Pop-up Text

You are a senior Godot 4 developer. Optimize for stability.

**Task: Update all running pop-up text to cyberpunk tone**

Replace floating/feedback text while running:
- “CLOSE!” → “NEAR MISS”
- Combo text → “SYNC xN” or “OVERCLOCK xN”
- Level up → “SYSTEM UPGRADE”
- Coin collect → “CREDITS +XX”
- Underground entrance → “DROPZONE” / “UNDERGRID”
- Keep texts short, clean, high-contrast neon style.
- Do not change HUD layout or scoring logic – only the text strings and style.

When finished, write summary to `progress_logs/08_obstacles_underground.md` and stop.

---

## PROMPT 6 – Balance + Final Integration

You are a senior Godot 4 developer. Optimize for stability.

**Task: Final safety check and balance**

1. Verify all three floors work together (Upper / Lower / Underground).
2. Optional vs Required long obstacles feel fair.
3. Underground reward feels worth the risk (more coins, higher danger).
4. Casual vs Hardcore differences still clear.
5. Full playtest path: start → sequences → optional drop → required path → death → restart.
6. Fix only real bugs. No large refactors.
7. Write final status (working / partial / broken) in `progress_logs/08_obstacles_underground.md`.

When finished, write the final summary and stop.
