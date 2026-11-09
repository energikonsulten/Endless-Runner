# Full Project Audit – Check Against Master Plan
**Optimized for stability**

**Goal:** Gå igenom hela spelet och kontrollera att koden följer `../plans/30_Master_Plan_2026.md`.  
Rapportera vad som stämmer, vad som saknas och vad som behöver fixas.  
Gör **inga stora omskrivningar** – bara granska och dokumentera.

### HARD RULES
- Execute **ONE prompt at a time**
- After each prompt → append clear summary to `progress_logs/12_full_audit.md`
- Do **not** break anything
- Prefer observation + small safe fixes only if critical
- Always reference the Master Plan

---

## PROMPT 1 – Core Structure & Autoloads

You are a senior Godot 4 technical director.

**Task: Audit core structure**

1. Check that these Autoloads exist and work: GameManager, SaveManager, AudioManager, AnalyticsManager, AchievementManager.
2. Verify main scenes (Main Menu, Game3D, Player, Obstacles, etc.) load without errors.
3. Check folder structure is reasonably clean.
4. Report any missing or broken core systems.

Write findings to `progress_logs/12_full_audit.md` and stop.

---

## PROMPT 2 – Player, Controls & Floors

You are a senior Godot 4 technical director.

**Task: Audit player and vertical systems**

1. Player starts on lower floor every run.
2. Lane change, jump, roll work correctly.
3. Ramps go up, holes/drops go down.
4. Underground (floor -1) exists, is optional, random lane, every ~4 levels.
5. Camera stays stable during all floor transitions.
6. Report any bugs or deviations from Master Plan.

Write findings to `progress_logs/12_full_audit.md` and stop.

---

## PROMPT 3 – Obstacles & Sequences

You are a senior Godot 4 technical director.

**Task: Audit obstacles**

1. LOW = red neon, HIGH = orange, FULL = purple with X.
2. Clear warning pulse exists.
3. Longer sequences exist (3–5 obstacles).
4. Optional routes and Required (path locked) routes both work.
5. Obstacles respect current floor.
6. Report gaps vs Master Plan.

Write findings to `progress_logs/12_full_audit.md` and stop.

---

## PROMPT 4 – Audio, UI & Feedback

You are a senior Godot 4 technical director.

**Task: Audit audio and feedback**

1. AudioManager controls music + SFX.
2. Sound On/Off is respected.
3. Core SFX exist (jump, roll, coin, death, near-miss, etc.).
4. Pop-up texts are cyberpunk style (NEAR MISS, CREDITS, SYSTEM UPGRADE, DROPZONE…).
5. Main Menu background feels alive/premium.
6. Report missing or weak parts.

Write findings to `progress_logs/12_full_audit.md` and stop.

---

## PROMPT 5 – Modes, Progression & Final Health Check

You are a senior Godot 4 technical director.

**Task: Final audit**

1. Casual vs Hardcore differences exist and feel distinct.
2. Scoring, coins, power-ups, death → restart all work.
3. No obvious soft-locks or crashes in a normal run.
4. Performance feels acceptable (no major red flags).
5. Write a clear overall verdict:
   - What fully matches the Master Plan
   - What is partial / missing
   - Recommended next priority list (max 5 items)

Write final summary to `progress_logs/12_full_audit.md` and stop.
