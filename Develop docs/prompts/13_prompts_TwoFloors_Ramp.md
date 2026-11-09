# Two Floors – Ramp System (Subway Surfers style)

**Goal:** Replace free floor switching with ramp-based movement.  
Player always starts on the lower floor. Ramps / pads take the player to the upper floor. Holes and drops bring the player back down.

**Instructions for Grok Build:**

- Execute **ONE prompt at a time** in exact order.
- After each prompt, append a clear summary to `progress_logs/05_twofloors.md`.
- Summary must include: what changed, how to test, known issues.
- Keep existing systems (power-ups, score, modes, themes, robot character) working.
- Read `10_Design_Document_Pro.md` for art direction.

---

## PROMPT 1 – Remove Free Switching + Core Ramp Logic

You are a senior Godot 4 developer.

**Task: Change floor system to ramp-based**

1. Remove free floor switching with W / S / swipe up-down as teleport.
2. Player always starts on the **lower floor**.
3. Create a new **Ramp** object (Area3D or similar):
   - When player touches it → smoothly move player to upper floor.
   - Clear visual (glow, arrows, distinct shape).
4. Keep A/D (or swipe left/right) only for lane changes.
5. Jump and Roll stay on the current floor.
6. Make the transition feel smooth and readable (tween + camera support).

When finished, write summary to `progress_logs/05_twofloors.md` and stop.

---

## PROMPT 2 – Upper Floor Drops & Holes

You are a senior Godot 4 developer.

**Task: Ways to go back down**

1. Add **holes / gaps** on the upper floor that the player can fall through.
2. Add optional **down ramps** or slide zones.
3. Falling from upper to lower should feel fair and readable.
4. Player should land cleanly on the lower floor without soft-lock.
5. Keep collision and camera stable during falls.
6. Add simple fall feedback (particles / short camera reaction).

When finished, write summary to `progress_logs/05_twofloors.md` and stop.

---

## PROMPT 3 – Obstacles on Both Floors + Ramp Integration

You are a senior Godot 4 developer.

**Task: Obstacles & Ramps together**

1. Make sure obstacles spawn correctly on both floors.
2. Some obstacle patterns should force the player to use ramps or avoid them.
3. Ramps can be blocked or combined with low obstacles for interesting timing.
4. Warning indicators must respect which floor the player is on.
5. Hardcore mode: fewer ramps + tighter timing.
6. Casual mode: more generous ramp placement.

When finished, write summary to `progress_logs/05_twofloors.md` and stop.

---

## PROMPT 4 – Camera, Feel & Visual Clarity

You are a senior Godot 4 developer.

**Task: Make ramps feel great**

1. Camera should handle ramp up and fall down smoothly.
2. Add FOV kick or slight tilt when using a ramp.
3. Strong visual difference between lower (warmer/gold) and upper (cyan).
4. Clear ramp warning before the player reaches it.
5. Satisfying sound + particles on ramp use and on landing.
6. Near-miss and juice still work on both floors.

When finished, write summary to `progress_logs/05_twofloors.md` and stop.

---

## PROMPT 5 – Spawner Balance + Final Integration

You are a senior Godot 4 developer.

**Task: Balance & polish the new system**

1. Update obstacle/coin/power-up spawners so both floors feel fair.
2. After level 15 the density increase still works with ramps.
3. Full playtest of Casual and Hardcore with the new ramp system.
4. Fix any soft-locks, camera issues or unfair patterns.
5. Write final status in `progress_logs/05_twofloors.md`.

When finished, write the final summary to `progress_logs/05_twofloors.md`.

---

**End of prompts.**
