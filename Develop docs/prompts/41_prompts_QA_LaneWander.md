# Prompts – QA lane wander + forced hyperloop
Execute ONE prompt. Append to progress_logs/17_qa_godmode.md. Debug/CLI only.

## PROMPT 1 – QA auto lane wander + one forced long FULL

Only when qa_god / --qa is on. Normal Play must be unchanged.

### Game3D.gd
While _qa_god and run active (not dying/game over):
- Every ~2.8 s, call player change_lane cycling 0 → 1 → 2 → 1 → 0 ...
- Skip the change if player is jumping/rolling/changing floor (wait until run).
- Do not touch spawn weights for normal play.

### Forced hyperloop in QA intro
When _qa_god is true, the existing intro pack must include one long FULL (length_mul >= 4) in a side lane (not whatever lane the player starts on), with roof coins, so a 90 s AFK pass actually photographs a shutdown tube.
Reuse _spawn_long_full_shutdown() / hyperloop visual if it exists. Do not replace all FULL with cubes.

### HUD
Status may show QA WANDER when the wander timer is running.

### Hard rules
- No changes to Casual/Hardcore spawn when --qa is absent.
- Game must launch.
- Small diff.
