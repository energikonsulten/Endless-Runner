# Plan – QA God-mode screenshot pass
**Datum:** 2026-08-29
**Spel:** Cyber Runner (Godot 4.7)
**Mål:** Starta spelet från CLI, kör odödlig, spara PNG var 5:e sekund, avsluta efter N sekunder så Jeff/Build kan analysera.

## Finns redan (rör inte)
- `autoload/ScreenshotCapture.gd` — auto PNG var 5 s, F9/F10, `--screenshots`, events (run_start/death/…)
- `docs/SCREENSHOTS.md`
- `Game3D` hookar `_shots_set_run` / `_shots_event` / `_shots_meta_now`
- `Player3D.kill()` respekterar redan `is_invulnerable` (timeout-blink, inte QA)
- `start_game.bat` öppnar Godot mot menyn (ingen runda, ingen god-mode)

## Saknas
1. God-mode som överlever `Game3D`-reset av `is_invulnerable`
2. Hoppa loading→meny och starta Casual-runda från CLI
3. Auto-quit efter N sekunder
4. `start_qa.bat`

## Hårda regler
- Bara debug/CLI. Aldrig på i release-export om inte `--qa` skickats.
- Ändra inte spawn, floors, hinder, coins, power-ups, audio, modes.
- Spelet ska starta efter varje prompt.
- Liten diff.

## Success
- `start_qa.bat` → fönster, Casual-runda, HUD-text `QA GOD`, karaktären dör inte av hinder.
- `screenshots/session_*/shot_*.png` fylls var ~5 s.
- Efter default 90 s avslutas Godot rent.
- Vanlig Play från menyn är oförändrad (ingen god-mode).
