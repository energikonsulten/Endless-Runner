# Screenshot capture (visual QA)

Autoload: `ScreenshotCapture` (`autoload/ScreenshotCapture.gd`)

## What it does

While a run is active (`Game3D`), the game saves PNG screenshots:

- **Every 5 seconds** (configurable)
- On **run start**, **level up**, **death**, **continue**, **underground enter/exit**
- Manual **F10**, toggle **F9**

## Where files go

```
Endless_Runner/screenshots/session_YYYY-MM-DD_HHMMSS/
  README.txt
  shot_0001_t12s_run_start_Game3D_L1_street_city.png
  shot_0002_t17s_auto_Game3D_L1_street_city.png
  ...
```

Folder is gitignored (`screenshots/`).

## Enable / disable

| Mode | Behavior |
|------|----------|
| Editor / debug build | **On** by default |
| Release export | **Off** unless `force_enable` or CLI |
| CLI | `--screenshots` / `--no-screenshots` |
| In-game | **F9** toggle · **F10** one shot |

Example:

```bat
godot --path . -- --screenshots
```

## QA auto run

Double-click `start_qa.bat` (next to `start_game.bat`) for a windowed Casual run with god-mode. Do **not** use `--headless` (blank PNGs).

| Flag | Behavior |
|------|----------|
| `--qa` / `--god` | Skip menu, start Casual, `qa_god` (hits do not kill), HUD shows `QA GOD`, shots on |
| `--hardcore` | With `--qa`: same god-mode / wander / shots / auto-quit, but `GameMode` Hardcore (HUD `HC`, existing red/fog). `--qa` alone stays Casual |
| `--qa-seconds=N` | Auto-quit after N seconds of run time (default **90**). `0` = never quit |
| `--screenshots` | Force capture on (already implied by `--qa`) |

```bat
start_qa.bat
godot --path . -- --qa --screenshots --qa-seconds=90
godot --path . -- --qa --hardcore --screenshots --qa-seconds=40
```

Shots land in `Endless_Runner\screenshots\session_*\`. Normal Play from `start_game.bat` is unchanged (still dies).

## Notes for AI / review

- Headless or Dummy renderer often produces **blank** images — use a real windowed play.
- Cap: **120 shots** per session (disk safety).
- Filenames include level, floor (`street`/`train`/`sky`/`ug`), and theme when meta is set.

## Tuning

In the autoload script (or inspector if instanced):

- `interval_seconds` (default `5.0`)
- `max_shots_per_session` (default `120`)
- `only_during_run` (default `true`)
- `capture_on_events` (default `true`)
