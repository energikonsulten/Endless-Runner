# 3D Endless Runner – Professional Design Implementation

**Target:** Premium look for 10M+ users  
Based on: `10_Design_Document_Pro.md`

**Instructions for Grok Build:**

- Execute **ONE prompt at a time** in exact order.
- After each prompt, append a clear summary to `progress_logs/04_prodesign.md`.
- Summary must include: what changed, how to test, known issues.
- Keep all existing systems working.
- Follow the art direction in the Design Document strictly (stylized cyber-realism, strong silhouettes, high readability).

---

## PROMPT 1 – New Robot Character (Core)

You are a senior Godot 4 developer and technical artist.

**Task: Implement the new slim humanoid robot character**

1. Replace current player with a slim humanoid robot:
   - Clear head with glowing visor
   - Slim torso
   - Distinct legs and light arms
   - Running lights / emission accents
2. Add clean animations: Run, Jump, Roll.
3. Support existing skins (Cyan default, Ember, Neon) with emission.
4. Keep all gameplay logic, collision and power-up visuals working.
5. Adjust camera framing so the new character looks heroic and readable.

When finished, write summary to `progress_logs/04_prodesign.md` and stop.

---

## PROMPT 2 – Two Floors System

You are a senior Godot 4 developer.

**Task: Full Two-Floor gameplay**

1. Implement Lower Floor (street) and Upper Floor (elevated path).
2. Controls:
   - Swipe Up / W → move to Upper Floor
   - Swipe Down / S → move to Lower Floor (or roll if already lower)
3. Both floors have 3 lanes.
4. Obstacles spawn on both floors and are clearly floor-specific.
5. Smooth, readable transition between floors.
6. Camera handles both heights cleanly.
7. Visual distinction: different edge color + slight tint per floor.

When finished, write summary to `progress_logs/04_prodesign.md` and stop.

---

## PROMPT 3 – Casual vs Hardcore Mode

You are a senior Godot 4 developer.

**Task: Mode Select + Hardcore rules**

1. On Main Menu → Play, show big clear choice:
   - Casual
   - Hardcore
2. Hardcore differences:
   - Higher base speed + faster ramp
   - Darker visual tone
   - Reduced extra lives / harder power-up balance
   - Separate highscore if possible
3. Casual remains the balanced default experience.
4. Mode is stored for the run and affects LevelManager + spawner + visuals.

When finished, write summary to `progress_logs/04_prodesign.md` and stop.

---

## PROMPT 4 – Environment Themes + Hardcore Variants

You are a senior Godot 4 developer and environment artist.

**Task: Dynamic environments**

1. Create at least 3 themes that change every 4–5 levels:
   - Neon City (bright)
   - Industrial Tunnel
   - Cyber Night
2. Hardcore uses darker, more aggressive versions (red/magenta lighting, heavier fog).
3. Clean transition at level boundaries.
4. Keep mobile performance good.
5. Strong silhouettes and readable lighting at high speed.

When finished, write summary to `progress_logs/04_prodesign.md` and stop.

---

## PROMPT 5 – Post-15 Difficulty + Obstacle Clarity

You are a senior Godot 4 developer.

**Task: Endless difficulty + better obstacles**

1. After level 15: gradually increase obstacle density and reduce gaps.
2. Hard ceiling so it stays elite but playable.
3. Hardcore ramps faster than Casual.
4. Improve obstacle models and add clear warning pulse before impact.
5. Make sure obstacles work correctly on both floors.

When finished, write summary to `progress_logs/04_prodesign.md` and stop.

---

## PROMPT 6 – Premium Juice + Final Pro Pass

You are a senior Godot 4 developer.

**Task: Premium feel + integration**

1. Polish camera (dynamic FOV, tilt, floor transitions).
2. Strong collect / near-miss / shield / death feedback.
3. Ensure robot character, two floors, modes and environments all work together.
4. Full playthrough of both Casual and Hardcore.
5. Final status report in `progress_logs/04_prodesign.md`.

When finished, write the final summary to `progress_logs/04_prodesign.md`.

---

**End of prompts.**
