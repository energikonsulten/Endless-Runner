# Progress Log – Sound Design (Cyberpunk)

Follows `Develop docs/start/26_START_PROMPT_Sound_Design.md` + `Develop docs/plans/24_Plan_Sound_Design.md` + `Develop docs/prompts/25_prompts_Sound_Design.md`.

---

## PROMPT 1 – AudioManager Foundation

**Status:** Complete

### Changes
- Expanded `autoload/AudioManager.gd`
- Runtime buses: **Music**, **SFX**, **UI** (under Master)
- Volume API: `set_music_volume` / `set_sfx_volume` (linear) + `*_db` variants
- Sound On/Off via SaveManager still stops/starts music + ambient
- Separate player pools: music, ambient, 8× SFX, 3× UI
- Existing call sites (`play_jump`, `play_coin`, …) kept compatible

### How to test
Boot game → console: `[AudioManager] ready buses Music/SFX/UI enabled=true`

### Known issues
- Buses created at runtime (no `default_bus_layout.tres` required)

---

## PROMPT 2 – Core Movement & Action SFX

**Status:** Complete

### Changes
- Regenerated cyberpunk WAV set (`tools/generate_sfx.py`)
- Core: jump, roll, lane, coin, **coin_high**, death, **near_miss**, powerup
- Pitch variance on movement SFX (less robotic spam)
- Wire-up:
  - Player3D → jump / roll / lane / death
  - Game3D → coin / coin_high / near miss

### How to test
Run → hop, roll, lane change, collect coins, near-miss, die. Toggle Sound Off → silence.

### Known issues
- SFX are short procedural synths (not licensed music library) — clear cyber tone

---

## PROMPT 3 – Music System

**Status:** Complete

### Changes
- Looping `music_loop.wav` on Music bus (quieter base −16 dB)
- `set_music_intensity(0–1)` → slight pitch (1.0→1.08) + volume lift
- Game3D drives intensity from **world speed + level**
- Underground: pitch ×0.88, volume −3.5 dB + dark ambient bed
- `fade_music_out` on death; `fade_music_in` on new run

### How to test
Play long → music brightens slightly at high speed. Drop underground → darker/lower. Die → fade out.

### Known issues
- Single-layer track (intensity is pitch/volume, not multi-stem stems)

---

## PROMPT 4 – Floor, Ramp & Underground

**Status:** Complete

### New SFX
- `ramp.wav` → ramp boost
- `drop_underground.wav` + ambient loop
- `exit_underground.wav`
- `dropzone.wav` when entrance spawns

### Wire-up
- `_on_ramp_used` → ramp
- `_on_underground_entered/exited` → drop/exit + ambient flag
- DROPZONE spawn → dropzone cue

### How to test
Hit cyan ramp; wait level 4 DROPZONE → drop → ambient → exit.

### Known issues
- Ambient is 2D bus loop (not spatial 3D) — intentional for mobile cost

---

## PROMPT 5 – Power-ups, Level & UI

**Status:** Complete

### Changes
- Power-up activation: existing `play_powerup`
- Level-up: `play_level_up` on level change (>1)
- Achievement: existing `play_achievement`
- UI click: MainMenu buttons + Options
- Obstacle warn pulse (rate-limited 0.35s, same-lane only)

### How to test
Menu clicks, level banner, power-up pickup, approach obstacle in lane.

### Known issues
- One shared power-up sound (not unique per type) — plan allowed this

---

## PROMPT 6 – Balance + Final Polish

**Status:** Working

### Balance
| Bus / layer | Level |
|-------------|--------|
| Music base | −16 dB (+0…2.5 intensity) |
| SFX | −7 dB (+offsets) |
| UI | −10 dB |
| Ambient UG | −22 dB |
| Warn pulse | −8 dB extra |

### Verified
- Godot 4.7 headless Game3D loads; AudioManager boots clean
- Sound On/Off path intact via SaveManager
- No script parse errors

### Final status
**working**

### Files
- `autoload/AudioManager.gd`
- `assets/audio/*.wav` (+ new clips)
- `tools/generate_sfx.py`
- `scripts/main/Game3D.gd`
- `scripts/obstacles/Obstacle3D.gd`
- `scripts/menus/MainMenu.gd`
- `scripts/menus/Options.gd`

### Follow-ups (optional)
- Replace synths with licensed cyber stems
- Per-power-up unique stingers
- `default_bus_layout.tres` with compressor on SFX

---

**Date:** 2026-08-04
