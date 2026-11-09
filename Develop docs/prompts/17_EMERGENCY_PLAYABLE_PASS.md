# EMERGENCY PLAYABLE PASS
**Goal:** Make the game feel good and playable again (Subway Surfers standard)

You are a senior Godot 4 game director.  
The game currently feels cheap and unsatisfying. Fix the core feel problems only. Do **not** add new features.

Read:
- `01_EndlessRunner_Project_Brief.md`
- `10_Design_Document_Pro.md`

---

### CRITICAL PROBLEMS TO FIX NOW

**1. CAMERA**
- Reposition the camera so it feels like Subway Surfers (behind and slightly above the player, clear view of 3 lanes ahead).
- Player must look large and readable.
- Smooth follow, no weird angles.

**2. ROBOT VISUAL**
- Improve the robot so it no longer looks low-resolution or ugly.
- Stronger silhouette, cleaner materials, better glowing visor and leg lights.
- Keep it stylized but premium.

**3. JUMP & ROLL ANIMATIONS**
- Make jump feel snappy and weighty.
- Make roll/slide look low, fast and clear (not broken or floaty).
- Fix any ugly blending.

**4. FLOORS MUST FEEL LIKE SUBWAY SURFERS**
- Remove any feeling of two completely separate worlds.
- Player starts on the lower path.
- Use clear, integrated **RAMPS** to go up (like jumping onto trains).
- Upper path should feel like part of the same track, not a different dimension.
- Holes/gaps to drop back down must feel natural.
- The two levels should visually blend into one continuous world.

**5. OBSTACLES**
- Make obstacles less boring.
- Stronger shapes, better colors, clearer silhouettes.
- They must be easy to read at speed.

---

### RULES
- One focused pass only.
- Do not break controls, scoring, power-ups or modes.
- After changes, the first 20 seconds must feel clearly better.
- Prefer fixing existing systems over rewriting everything.

When finished, write a short summary of what you changed and how to test it into `progress_logs/07_emergency.md`.
