# Progress Log – QA God-mode screenshot pass

Package: `38_Plan` + `39_prompts`  
Date: 2026-08-29

---

## PROMPT 1 – God-mode flag (Player3D + Game3D reset)

**Status:** Complete

### Changes
- `Player3D.qa_god` (default false). `kill()` returns false immediately when set — no shield consume, extra life, death, or invuln blink.
- `reset_for_new_run()` still clears `is_invulnerable` but does **not** clear `qa_god`.
- `Game3D` reads `--qa` / `--god` from `OS.get_cmdline_user_args()`. After `_reset_player()` on run start, sets `_player.qa_god = true`.
- Status label appends ` | QA GOD` when CLI flag is on (screenshot proof).
- Normal Play (no CLI flag) unchanged: hits still kill.

### Not this prompt
No auto-start, no `start_qa.bat`, no quit timer.

### Test
Play from editor / `start_game.bat`: still dies.  
`godot --path . -- --qa` then start a run: hits do nothing, HUD shows `QA GOD`.

---

## PROMPT 2 – Auto-start Casual run from CLI

**Status:** Complete

### Changes
- `LoadingScreen._go_menu()`: if `--qa` / `--god`, set `GameMode` to casual then `change_scene_to_file("res://scenes/main/Game3D.tscn")` (skips MainMenu). Normal boot still opens the menu.
- `MainMenu._ready()`: QA safety net after buttons exist — `_start_game(false)` (Casual, skip mode-select).
- `ScreenshotCapture`: `--qa` / `--god` forces `enabled = true`. Parses `--qa-seconds=N` (default `90`). After that many seconds of `_run_active` time, prints shot count + session dir and `get_tree().quit()`. `--qa-seconds=0` never auto-quits.

### Not this prompt
No `start_qa.bat`, no spawn/floor/obstacle/coin/mode/robot/audio changes.

### Test
`godot --path . -- --qa` → loading → Game3D Casual, god-mode, shots every 5 s, quit ~90 s.  
`--qa-seconds=0` stays open. Play without `--qa` still goes to the menu and still dies.

---

## PROMPT 3 – start_qa.bat + docs

**Status:** Complete

### Changes
- New `start_qa.bat` next to `start_game.bat`. Same Godot 4.7 path lookup. Launches **windowed** (no `--headless`): `"%GODOT%" --path "%PROJ%" -- --qa --screenshots --qa-seconds=90`. Echoes that PNGs land in `Endless_Runner\screenshots\`.
- `docs/SCREENSHOTS.md`: short **QA auto run** section (`start_qa.bat`, `--qa` / `--god`, `--qa-seconds=N`, god-mode, 90 s default).
- `Develop docs/README.md`: package **15** row → `40_START` / `39_prompts` / `38_Plan` / `progress_logs/17_qa_godmode.md`.

### Not this prompt
No gameplay, spawn, floor, obstacle, coin, power-up, mode, robot, or audio changes.

### Test
Double-click `start_qa.bat` → window, Casual run, PNGs under `screenshots\`, auto-exit ~90 s.  
Play from `start_game.bat` still dies normally.

---

## QA session 2026-08-29_225124 (Jeff, unattended)

19 PNGs, Casual, ~90 s, L1→L2 street. HUD showed \QA GOD\. No death. Godot windowed.

### What worked
- \start_qa.bat\ quoting bug (trailing backslash ate args) was fixed; GUI Godot detaches from console but still runs.
- Auto shots every 5 s, portrait, not flipped.
- Color code readable: red LOW, orange HIGH, magenta FULL + X.
- Coins / combo / SCORE work. One TRAIN shot at t19s. Level 2 at t68s.

### Problems (visual)
1. **Hyperloop still not reading as long segmented tubes.** Across 19 shots: short X-cubes, a bus-like box, a train-car FULL. No cyan rings / multi-pod 10–30 m shutdown. Same miss as 2026-08-09 screenshot QA.
2. **QA runner never leaves Center lane.** Camera clips inside FULL (white bloom, character lost). Next QA pass needs lane wander while \qa_god\.
3. **SYNC xN overlay sits on the robot** and hides the silhouette (premium-feel).
4. **Coin/particle clutter** on TRAIN (t19) — yellow cubes fill the frame.
5. **90 s only reached L2 street** — no underground, no sky.
6. Character reads **cyan at t9 then gold** later — check shield/skin vs intended cyber-cyan.

### Next (one thing)
QA-only auto lane wander + force one long hyperloop in QA intro so a 90 s pass actually shows floors and shutdowns. Do not change normal Play spawn.

---

## PROMPT 1 – QA auto lane wander + one forced long FULL

**Status:** Complete  
**Package:** `41_prompts`  
**Date:** 2026-08-29

### Changes
- `Game3D._qa_update_wander()`: while `_qa_god` and run active (not dying / game over / level break / timestop), every **2.8 s** call `Player3D.change_lane` ping-pong **0 → 1 → 2 → 1 → 0**. First step ~0.35 s after boot hold so the AFK runner leaves Center before the intro FULL. Skips the tick while jumping / rolling / changing floor (retries next frame).
- HUD status appends ` | QA WANDER` next to `QA GOD` while the run is live.
- QA intro only: `_spawn_intro_pack()` calls `_spawn_long_full_shutdown(5.0, shut, -48.0)` with `shut` a **side lane** (not player start, default Left). Roof coins included. Hyperloop visual reused (`length_mul = 5`).
- `_spawn_long_full_shutdown(force_mul, force_lane, force_z)` optional args; defaults keep live spawn random. Forced-Z intro skips random 3rd-lane pressure.
- `Player3D.change_lane`: `qa_god` ignores lane-block buffer. `_resolve_side_lane_block` does not bounce back under `qa_god` (otherwise wander would snap to Center).

### Not this prompt
No spawn-weight / Casual / Hardcore changes when `--qa` is absent. No HUD/layout/audio/mode work beyond the wander label.

### Test
- Headless `-- --qa`: `[Game3D] QA GOD mode`, intro `HYPERLOOP lane=0 mul=5.0` (start lane 1), FULL at z=-48 with roof coins. Scene instantiates.
- Normal Play intro unchanged (no extra side FULL, no wander). Hits still kill.

### Next
Unattended `start_qa.bat` 90 s pass should now show Left/Right lanes and one long shutdown tube. Remaining visual misses (hyperloop rings, SYNC overlay, coin clutter) are later prompts.

---

## QA session 2026-08-30_072039 (Jeff)

19 PNGs after wander + forced intro hyperloop. Log: HYPERLOOP lane=0 mul=5.0.

### Worked
- QA GOD | QA WANDER on HUD.
- Lane wander: Center (t11) → Left (t16) → Right (t21) → Left (t26).
- TRAIN at t36 and t91. L2 at t69. Cyan runner more consistent.

### Still broken
- Forced mul=5 FULL does **not** read as a long segmented tube in shots. Looks like pink X crates / a blue slab.
- SYNC xN overlay still covers the robot.
- No underground/sky in 90 s.

### Next
Hyperloop **look** from chase cam only. Do not change spawn rates.

---

## PROMPT 1 – Long FULL must look like a tube, not a crate

**Status:** Complete  
**Package:** `42_prompts`  
**Date:** 2026-08-30

### Changes
- `Obstacle3D._build_hyperloop_visual`: when `length_multiplier >= 3`, build a **Z-aligned cylinder** + oversized cyan torus rings + mouth rim (not the magenta box + giant front-X).
- Rings ~2.3 m diameter, spaced along the body so they read from the chase cam (~7 m behind, 15–25 m ahead). Small yellow X stays inside the rim.
- Climb platform keeps the roof collision; skips the cyan slab / magenta bands that read as a crate roof. Stock crate meshes / WarnBeacon / FrontX stay hidden.
- `length_multiplier == 1` still uses the compact pod. LOW/HIGH untouched.

### Not this prompt
No spawn-rate / Casual / Hardcore / audio / UI changes.

### Test
Headless `ObstacleFull3D` `setup(..., mul=5)`: stock mesh hidden, hit box `(1.55, 1.61, 17.5)` (Z not shrunk), `HyperloopVisual` = CylinderMesh 17.1 m + 7 rings + mouth rim, no front crate box. Short mul=1 still builds the compact pod.

### Next
Unattended `start_qa.bat` should now show a ringed magenta/cyan tube on the forced intro FULL. SYNC overlay / floors are later prompts.

QA intro force_z -48 → -84 (`obstacle_spawn_z`). Session 2026-08-30_074932 t12s run_start: long FULL already gone / unread as a tube.

---

## PROMPT 1 – QA intro must hit TRAIN + UG or SKY within 40 s

**Status:** Complete  
**Date:** 2026-08-30

### Problem
40 s `--qa` sessions (083517, 084630) stayed STREET. TRAIN only late if at all. Underground / Sky almost never appeared.

### Changes (`Game3D.gd`, `--qa` / `qa_god` only)
- `_qa_script_intro_floors()` from existing `_spawn_intro_pack` QA branch: all 3 lanes get a TRAIN ramp + mul=8 truck (existing RAMP_UP + FULL package) at ~9 s, then all 3 lanes get UNDERGROUND_DROP (existing hole setup kind 3) at ~20 s.
- Wander still runs on STREET; skipped while on TRAIN / UG / SKY so the chase-cam stays on the floor for a shot.
- Existing QA wander + forced long FULL kept.
- Backup at 12 s / 26 s if those floors were missed (current-lane TRAIN pack, then UG or SKY).
- `floor_changed` fires a `train` / `sky` screenshot event so a short visit still lands a PNG. Regular Play intro and floor timing unchanged.

### Not this prompt
No live spawn-weight / HUD / obstacle / coin / mode / robot / audio rewrites. `start_game.bat` untouched.

### Verify
`godot --path . -- --qa --screenshots --qa-seconds=40`  
Shots/HUD: at least one TRAIN and at least one UG or SKY inside 40 s.

---

## PROMPT – Underground obstacles read LOW/HIGH/FULL

**Status:** Complete  
**Date:** 2026-08-30

### Problem
QA `session_2026-08-30_092546` shot_0009 (HUD UNDER): orange HIGH with X was OK, but unlit black platforms in the tunnel did not read in 0.3 s. Master Plan / Flow: LOW red, HIGH orange, FULL purple even in UG.

### Changes
- `Obstacle3D`: `_make_type_mat` (LOW red / HIGH orange / FULL purple). UG `setup` paints body meshes with those colors. UG FULL uses the existing simple purple box + X (street hyperloop tube unchanged).
- `ScrollingRoad3D`: lane-overlapping unlit ducts removed from the playable lanes; UG ribs use emitting structure mat. Fog/ambient untouched.
- `Game3D`: `--qa` only cycles existing LOW/HIGH/FULL scenes underground. Play UG spawn still HIGH-only.

### Not this prompt
Robot emission, UG fog/ambient, hyperloop look, SYNC HUD, Play spawn weights, coins, power-ups, modes, audio, STREET/TRAIN obstacles.

### Verify
`godot --path . -- --qa --screenshots --qa-seconds=40`  
session_2026-08-30_094421: UNDER shot_0011 shows red LOW, orange HIGH, purple FULL. No black crates. Robot cyan. TRAIN hyperloop unchanged. Exit 0.
