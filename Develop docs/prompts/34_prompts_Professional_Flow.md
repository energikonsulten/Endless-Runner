# Professional Flow + Cyberpunk Feel
**Optimized for stability**

**Goal:** Spelet ska kännas logiskt, belönande och premium.  
Tydliga val, bra rytm, stark läsbarhet och cyberpunk-identitet per lager.

### HARD RULES (must follow every prompt)
- Execute **ONE prompt at a time**. Never start the next before the current is finished and logged.
- After each prompt → append summary to `progress_log_professional_flow.md`.
- **Do not break** existing systems: floors, underground, obstacles, coins, power-ups, modes, scoring, robot, audio.
- Prefer small, safe changes. Reuse existing scripts.
- After changes: game must still launch and a basic run must be possible.
- Keep public methods and signals compatible.

---

## PROMPT 1 – Obstacle Readability (Cyberpunk)

You are a senior Godot 4 developer focused on hybrid-casual quality.

**Task: Make every obstacle instantly readable**

1. LOW  = strong red neon barrier (jump over) – clear silhouette + emission.
2. HIGH = strong orange overhead frame (roll under).
3. FULL = solid purple/magenta truck or train with clear X or warning mark.
4. Warning pulse ~0.6–0.8 s before impact, only on the player’s current floor.
5. Obstacles must never blend into the environment.
6. Do not change spawn logic – only visuals and warning clarity.

When finished, write a clear summary into `progress_log_professional_flow.md` and stop.

---

## PROMPT 2 – Sequence Rhythm & Breathing Room

You are a senior Godot 4 developer focused on hybrid-casual quality.

**Task: Give sequences a professional rhythm**

1. After a “required path” (lanes locked) → short breathing room (fewer obstacles + clear coin line).
2. Optional elevated train sequences stay optional and rewarding.
3. Never place required + optional elevated on the exact same stretch.
4. Max 3–5 obstacles in a tight sequence.
5. Casual = more breathing room. Hardcore = tighter but still fair.
6. Keep existing sequence system – only improve spacing and post-sequence reward.

When finished, write summary to `progress_log_professional_flow.md` and stop.

---

## PROMPT 3 – Floor Personality (Visual + Feel)

You are a senior Godot 4 developer focused on hybrid-casual quality.

**Task: Give each floor a clear cyberpunk personality**

1. Street (0)  – cyan/magenta neon, wet road feel, standard fog.
2. Truck (1)   – metallic + warning lights, slightly warmer.
3. Sky (2)     – glass + cyan glow, more open, cooler fog.
4. Underground – dark red/purple, heavy fog, digital glitch feel.
5. Player must instantly know which floor they are on (color + height + fog).
6. Keep performance mobile-friendly. Do not rewrite the whole world system.

When finished, write summary to `progress_log_professional_flow.md` and stop.

---

## PROMPT 4 – Reward Feedback (Coins + Juice)

You are a senior Godot 4 developer focused on hybrid-casual quality.

**Task: Make rewards feel satisfying**

1. Street coins = normal 1-value, clean collect pop.
2. Truck/Sky trails = feel elevated and worth taking.
3. Underground = clear 2× or high-value (5) coins with stronger feedback.
4. Near-miss and successful ramp should give small positive feedback (text + light juice).
5. Magnet and DoubleCoins must feel powerful when active.
6. Keep existing coin system – improve feedback and value clarity only.

When finished, write summary to `progress_log_professional_flow.md` and stop.

---

## PROMPT 5 – Pacing & Intro Flow

You are a senior Godot 4 developer focused on hybrid-casual quality.

**Task: Professional pacing from start to late game**

1. First 20–30 s: generous, clear first ramp + first truck + easy coin lines.
2. Mid game: introduce first optional elevated and first DROPZONE cleanly.
3. Late game: higher density but still readable (no unfair overlaps).
4. After video revive: dense pack is OK, but return to normal rhythm after 12–15 s.
5. No soft-locks or sudden unfair walls.
6. Small safe tuning only – do not rewrite LevelManager or spawn core.

When finished, write summary to `progress_log_professional_flow.md` and stop.

---

## PROMPT 6 – Final Integration & Polish Check

You are a senior Godot 4 developer focused on hybrid-casual quality.

**Task: Final professional feel pass**

1. Full run test: start → ramp → truck → optional sky → DROPZONE → underground → exit → death → restart.
2. Confirm all four floors feel distinct and fair.
3. Confirm required paths have breathing room after.
4. Confirm coins and near-miss feedback feel good.
5. Fix only real bugs or obvious fairness issues.
6. Write final status (working / partial / broken) + top 3 remaining recommendations in `progress_log_professional_flow.md`.

When finished, write the final summary and stop.
