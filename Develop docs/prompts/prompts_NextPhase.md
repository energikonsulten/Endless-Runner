# 3D Endless Runner – Next Phase Prompts
**Major Features: New Character, Two Floors, Hardcore, Post-15 Difficulty, Environments**

**Instructions for Grok Build (read carefully):**

- Execute **ONE prompt at a time** in the exact order below.
- Do **not** start the next prompt until the current one is fully finished.
- After each prompt is complete, append a clear summary to the file `progress_logs/03_nextphase.md` (create it if it does not exist).
- The summary must include:
  - What was created/changed
  - How to test it
  - Any known issues
- Keep code clean, commented and consistent with the existing project.
- Read `EndlessRunner_Project_Brief.md` before every prompt.
- Preserve all existing systems (score, power-ups, upgrades, save, ads, etc.).

---

## PROMPT 1 – New Player Character (Robot)

You are a senior Godot 4 developer. We are upgrading a 3D endless runner.

**Task: New Player Character**

1. Replace the current player with a **slim humanoid robot** or **robot dog** style character.
   - Must have clear legs and a slim body.
   - Readable silhouette at high speed.
2. Add proper basic animations:
   - Run cycle
   - Jump
   - Roll / slide
3. Keep all existing controls, collision, skins system and power-up visuals working.
4. Make the character feel premium and distinct.
5. Update camera framing if needed so the new model looks good.

When finished, write a clear summary into `progress_logs/03_nextphase.md` and stop.

---

## PROMPT 2 – Two Floors System

You are a senior Godot 4 developer. We are upgrading a 3D endless runner.

**Task: Two Floors (Upper + Lower)**

1. Add a **two-floor** system:
   - Lower floor (current road)
   - Upper floor (elevated path)
2. Player can switch floors:
   - Swipe up / W / Up arrow → go to upper floor (if not already there)
   - Swipe down / S / Down arrow → go to lower floor (or roll if already on lower)
3. Obstacles must exist on both floors.
4. Camera and collision must handle both heights cleanly.
5. Keep the 3-lane system on both floors.
6. Make the transition feel smooth and readable.

When finished, write a clear summary into `progress_logs/03_nextphase.md` and stop.

---

## PROMPT 3 – Casual vs Hardcore Mode

You are a senior Godot 4 developer. We are upgrading a 3D endless runner.

**Task: Game Mode Selection (Casual / Hardcore)**

1. When the player presses **Play** on Main Menu, show a mode select:
   - **Casual** (default)
   - **Hardcore**
2. Differences for Hardcore:
   - Higher base speed
   - Faster difficulty ramp
   - Fewer or no extra lives from power-ups (or much rarer)
   - Darker / more aggressive visual tone
   - Separate highscore tracking if possible
3. Casual stays as the normal balanced experience.
4. Mode choice must be saved for the run and respected by LevelManager, spawner and scoring.

When finished, write a clear summary into `progress_logs/03_nextphase.md` and stop.

---

## PROMPT 4 – Post Level 15 Difficulty Ramp

You are a senior Godot 4 developer. We are upgrading a 3D endless runner.

**Task: Endless Difficulty After Level 15**

1. After level 15 the game continues forever.
2. Gradually increase obstacle density and reduce safe gaps over time.
3. Set a **hard ceiling** so it stays extremely hard but still humanly playable (elite level).
4. Speed can continue to increase very slightly or stay at max.
5. Show some feedback that difficulty is still rising (optional subtle indicator).
6. Works in both Casual and Hardcore (Hardcore rises faster).

When finished, write a clear summary into `progress_logs/03_nextphase.md` and stop.

---

## PROMPT 5 – Changing Environments per Level + Hardcore Variant

You are a senior Godot 4 developer. We are upgrading a 3D endless runner.

**Task: Dynamic Environments**

1. Change the environment every few levels (not necessarily every single level).
2. Create at least 3 distinct themes (example):
   - City / Neon
   - Tunnel / Industrial
   - Night / Cyber or Dark
3. Hardcore mode should use a darker, more intense version of the themes.
4. Transition should feel smooth (or at least clean at level boundaries).
5. Keep performance acceptable on mobile.

When finished, write a clear summary into `progress_logs/03_nextphase.md` and stop.

---

## PROMPT 6 – Advanced Models & Final Integration

You are a senior Godot 4 developer. We are upgrading a 3D endless runner.

**Task: Advanced Models + Full Integration**

1. Improve obstacle models and key props to a higher visual standard.
2. Make sure the new robot character, two floors, modes and environments all work together cleanly.
3. Fix any conflicts with power-ups, camera, death, restart and UI.
4. Do a full playthrough test of both Casual and Hardcore.
5. Write a final status report in `progress_logs/03_nextphase.md`.

When finished, write the final summary into `progress_logs/03_nextphase.md`.

---

**End of prompts.**  
After all prompts are done, the user will bring `progress_logs/03_nextphase.md` back for review.
