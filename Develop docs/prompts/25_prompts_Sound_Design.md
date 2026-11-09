# Sound Design – Cyberpunk Endless Runner
**Optimized for stability**

**Goal:** Professionell ljuddesign som känns premium och matchar cyberpunk-temat.

### HARD RULES (must follow every prompt)
- Execute **ONE prompt at a time**. Never start the next before the current is finished and logged.
- After each prompt → append summary to `progress_logs/09_sound_design.md`.
- **Do not break** existing systems: obstacles, floors, underground, power-ups, scoring, modes, robot, ads.
- Prefer small, safe changes. Reuse existing AudioManager if it exists.
- After code changes: make sure the game still launches and a basic run is possible.
- Always respect the existing Sound On/Off setting.

---

## PROMPT 1 – AudioManager Foundation

You are a senior Godot 4 developer + sound designer. Optimize for stability.

**Task: Solid AudioManager foundation**

1. Ensure AudioManager is an Autoload and works in 3D scenes.
2. Create clear audio buses if needed (Music, SFX, UI).
3. Add simple volume control methods (set_music_volume, set_sfx_volume).
4. Make sure Sound On/Off from settings is respected everywhere.
5. No placeholder beeps – prepare clean structure for real sounds.
6. Do not break any existing calls to AudioManager.

When finished, write a clear summary into `progress_logs/09_sound_design.md` and stop.

---

## PROMPT 2 – Core Movement & Action SFX

You are a senior Godot 4 developer + sound designer. Optimize for stability.

**Task: Core gameplay sounds**

Implement clear, cyberpunk-feeling SFX for:
1. Jump (snappy, mechanical)
2. Roll / slide (low whoosh + metal)
3. Lane change (short whoosh)
4. Coin collect (crisp pop)
5. High-value / underground coin (more premium)
6. Death (heavy impact + short glitch)
7. Near Miss (tension sound)

All sounds must play only when Sound is On. Keep volumes balanced.

When finished, write summary to `progress_logs/09_sound_design.md` and stop.

---

## PROMPT 3 – Music System

You are a senior Godot 4 developer + sound designer. Optimize for stability.

**Task: Cyberpunk music that reacts to the run**

1. Add looping cyberpunk music track.
2. Music intensity increases with speed / level (simple filter, volume layer or pitch approach – keep it stable).
3. Slightly darker / lower version when player is in Underground.
4. Smooth fade on death and when returning to menu.
5. Music never overpowers important SFX.

When finished, write summary to `progress_logs/09_sound_design.md` and stop.

---

## PROMPT 4 – Floor, Ramp & Underground Sounds

You are a senior Godot 4 developer + sound designer. Optimize for stability.

**Task: Sounds for vertical movement and Underground**

1. Ramp up → satisfying boost / whoosh
2. Drop into Underground → deep fall sound + ambient change
3. Exit from Underground → rising / exit sound
4. Subtle ambient difference while inside Underground (darker, more reverb if possible)
5. Optional short cue when DROPZONE appears

Keep performance light. Do not break existing floor logic.

When finished, write summary to `progress_logs/09_sound_design.md` and stop.

---

## PROMPT 5 – Power-ups, Level & UI Sounds

You are a senior Godot 4 developer + sound designer. Optimize for stability.

**Task: Feedback and UI audio**

1. Distinct activation sound for each power-up (or at least one clear power-up sound).
2. SYSTEM UPGRADE / level-up sound.
3. Clean UI button click / confirm sounds.
4. Optional subtle warning pulse sound before obstacles (very short, not annoying).
5. All UI sounds respect Sound On/Off.

When finished, write summary to `progress_logs/09_sound_design.md` and stop.

---

## PROMPT 6 – Balance + Final Polish

You are a senior Godot 4 developer + sound designer. Optimize for stability.

**Task: Final audio balance and safety check**

1. Adjust relative volumes so music sits under SFX.
2. No clipping, no sudden loud pops.
3. Test full run: start → jump/roll → coins → ramp → DROPZONE → underground → death → restart.
4. Confirm Sound On/Off works in menu and during run.
5. Fix only real audio bugs. No large refactors.
6. Write final status (working / partial / broken) in `progress_logs/09_sound_design.md`.

When finished, write the final summary and stop.
