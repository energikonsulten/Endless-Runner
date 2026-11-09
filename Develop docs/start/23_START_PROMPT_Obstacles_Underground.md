You are a senior Godot 4 developer. Prioritize **stability** and small safe changes.

We are implementing:
- Clear cyberpunk obstacles
- Longer sequences (optional + required)
- Underground floor as optional risk/reward (every ~4th level, random lane)
- Cyberpunk pop-up text

Read these files first:
1. ../meta/EndlessRunner_Project_Brief.md
2. 10_Design_Document_Pro.md
3. ../plans/21_Plan_Obstacles_Underground.md
4. ../prompts/22_prompts_Obstacles_Underground.md

**Hard rules:**
- Follow `../prompts/22_prompts_Obstacles_Underground.md` strictly.
- Execute **ONE prompt at a time**.
- After each prompt, append a clear summary to `progress_logs/08_obstacles_underground.md`.
- Never break existing systems (power-ups, score, save, modes, themes, robot, ramps, ads).
- Prefer reuse and small diffs over rewrites.
- Player always starts on the normal lower floor.

Start now with **PROMPT 1** from `../prompts/22_prompts_Obstacles_Underground.md`.
