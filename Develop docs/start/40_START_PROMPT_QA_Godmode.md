# START PROMPT – QA God-mode screenshot pass

You are a senior Godot 4 developer. Prioritize stability and small safe changes.

Read these files first:
1. Develop docs/plans/38_Plan_QA_Godmode.md
2. Develop docs/prompts/39_prompts_QA_Godmode.md
3. Develop docs/plans/30_Master_Plan_2026.md
4. autoload/ScreenshotCapture.gd
5. docs/SCREENSHOTS.md
6. scripts/player/Player3D.gd (kill())
7. scripts/menus/LoadingScreen.gd
8. start_game.bat

Hard rules:
- Follow the prompts file strictly.
- Execute ONE prompt at a time.
- After each prompt, append a summary to progress_logs/17_qa_godmode.md.
- Never break existing systems (floors, underground, obstacles, coins, power-ups, modes, robot, audio).
- Prefer small diffs. Game must launch after every prompt.
- QA god-mode is CLI/debug only (`--qa` / `--god`). Normal Play must still die.
- Do not use headless capture.

Start now with PROMPT 1 from Develop docs/prompts/39_prompts_QA_Godmode.md.
