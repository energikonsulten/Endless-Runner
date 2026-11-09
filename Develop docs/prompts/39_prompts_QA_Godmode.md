# Prompts – QA God-mode screenshot pass
Execute ONE prompt at a time. After each, append to `progress_logs/17_qa_godmode.md`. Game must launch.

---

## PROMPT 1 – God-mode flag (Player3D + Game3D reset)

Add debug-only QA god-mode. Do not change spawn or combat feel.

### Player3D.gd (`scripts/player/Player3D.gd`)
- Add `var qa_god: bool = false`
- At the top of `kill()`: if `qa_god`, return `false` immediately (before shield / extra life / death).
- Do **not** use timed `is_invulnerable` for this (blink looks like a hit).

### Game3D.gd
- Where a run start/reset currently sets `is_invulnerable = false` (around the restart block near line 576), do **not** clear `qa_god`.
- After player is ready on run start, if QA is on, set `_player.qa_god = true`.
- Detect QA from cmdline user args: `--qa` or `--god` (see `OS.get_cmdline_user_args()`, same style as `ScreenshotCapture.gd`).
- Tiny HUD cue: if QA on, prefix or append `QA GOD` on the existing status label (`$UI/StatusLabel`) so a screenshot proves it.

### Not this prompt
No auto-start, no bat file, no quit timer.

### Test
Play from editor as usual: still dies. Run with `-- --qa`: hits do nothing, status shows QA GOD.

---

## PROMPT 2 – Auto-start Casual run from CLI

When `--qa` / `--god` is present:

### LoadingScreen.gd
- In `_go_menu()`, if QA: set `GameMode` to casual (`set_mode("casual")`) then `change_scene_to_file("res://scenes/main/Game3D.tscn")` instead of MainMenu.
- Keep the existing preload path (Game3D is already in PRELOAD_PATHS).

### MainMenu.gd (safety net)
- In `_ready()`, if QA: call `_start_game(false)` after buttons exist, skip mode-select UI.
- Normal Play path unchanged.

### ScreenshotCapture.gd
- If QA: `enabled = true` even without `--screenshots`.
- Parse `--qa-seconds=N` (default `90`). Store as `qa_seconds`.
- After `qa_seconds` of `_run_active` time, print shot count + session dir, then `get_tree().quit()`.
- If `--qa-seconds=0`, never auto-quit (manual F9/F10 still work).

### Not this prompt
No bat file yet.

### Test
`godot --path . -- --qa` → loading → Game3D Casual, god-mode, shots every 5 s, quit ~90 s.

---

## PROMPT 3 – start_qa.bat + docs

### New `start_qa.bat` (next to `start_game.bat`)
- Reuse the same Godot 4.7 path lookup as `start_game.bat`.
- Launch **windowed** (not headless): `"%GODOT%" --path "%PROJ%" -- --qa --screenshots --qa-seconds=90`
- Echo session folder: `Endless_Runner\screenshots\`
- Do not use `--headless` (blank PNGs).

### `docs/SCREENSHOTS.md`
Add a short "QA auto run" section: `start_qa.bat`, `--qa`, `--qa-seconds=N`, god-mode, 90 s default.

### `Develop docs/README.md`
Add package 15 row: this plan/prompts/start + `progress_logs/17_qa_godmode.md`.

### progress_logs/17_qa_godmode.md
Create if missing; append prompt 3 summary.

### Test
Double-click `start_qa.bat` → window, run, PNGs, auto-exit. Then Play from `start_game.bat` still dies normally.
