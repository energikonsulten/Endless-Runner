# Fas 60 - 0.2.16 (versionCode 18): retention events + UG shadow blob

Date: 2026-10-24 (Europe/Stockholm). grok CLI not signed in -> START_PROMPTs implemented directly.

## Commits
- 6a7b9ad retention events (AnalyticsManager, SaveManager, LoadingScreen, Game3D) + `--selftest-retention` (debug only)
- 9418219 UG contrast step 1: soft shadow blob (Player3D + 3 lines in Game3D._update_underground_env)

## Retention events (local NDJSON only, no network, no new permissions)
- `first_open {install_unix, install_date}` once per save (`meta/install_unix` in save; survives reset_all_progress).
- `run_id` = "<session>_r<n>" string on run_start/death/run_end/level_*/coins/highscore/quit_to_menu.
- `run_end` + `death`: cause (obstacle/battery_empty/unknown), level, floor_level, floor, game_mode, coin_balance.
- New: `upgrade_purchased` (logged in SaveManager.try_purchase_upgrade -> covers MainMenu + in-game shop),
  `double_coins_claimed {run_id(last), run_coins, bonus_credited, coin_balance}`,
  `revive_used {source: rewarded_continue|instant_release|extra_life_powerup}`; continue -> new run_start with `continue_of`.
- Debug flag `--retention-events-off` = old behaviour (no first_open, legacy int run_id, no install_unix written).

## QA (scratch APPDATA under %TEMP%\w59\appdata_*)
| Check | Result | Evidence |
|---|---|---|
| T1 first_open once over 2 starts | PASS | sr1: session_..._093218_4295 first_open=1, _093339_8502 first_open=0 |
| T2 QA run run_id + session_end | PASS | god60_1..3: run_start run_id "..._r1", drop_off run_active=true + session_end present |
| T3 obstacle cause, same run_id start/death/end | PASS (via --selftest-retention) | r1 cause obstacle. `--selftest-hit` quits at hit before death row (existing selftest) |
| T4 battery_empty | PASS | r2 death/run_end cause battery_empty |
| T5 coin_balance == death_screen bank | PASS | 7==7, 12==12 |
| T6 upgrade_purchased, failed buy no row | PASS | 1 row per session, failed buy logged only to console |
| T7 double_coins_claimed last run_id | PASS | run_id ..._r2, bonus 5, balance 17 |
| T8 revive rewarded_continue + new run_start | PASS | revive r1 -> run_start r2 continue_of r1 |
| T9 instant_release | PARTIAL | source instant_release fires; existing AdManager mock still logs ad_rewarded_earned in release UI (unchanged) |
| T10 extra_life_powerup | PASS | powerup_used type_name "Extra Life" then revive_used extra_life_powerup |
| K1 same-day restart | PASS | = T1 |
| K2 midnight | UNVERIFIED | system clock not changed |
| K3 delete save -> new first_open | PASS | _093813_1321 new install_unix |
| K4 delete jsonl only -> no first_open | PASS | _093741_1783 first_open=0 |
| K5 flag off then on | PASS | off: legacy run_id 0, no first_open, no install_unix in save; on: first_open |
| K6 hardcore | PASS | srh game_mode hardcore, cause obstacle |
| K7 quit mid-run | PASS | quit_to_menu carries run_id, no run_end invented; app quit -> drop_off run_active only |
| K8 regression | PASS (additive) | same event set vs 0.2.15 run; run_id type int->string |

God runs (90 s, --qa --god): 3/3 SCRIPT ERROR 0, ERROR lines 0, UG entered each run.

## UG blob
Before/after 1080x1920, `--god --store-shots --force-release-ui --shot-interval=1`, 60 s, fullscreen screen 1.
Before session_2026-10-24_092055, after session_2026-10-24_094134. Box: /home/box/CyberRunner/store/phase60/.
Street control shots have no blob (alpha 0 outside UG). No Sky in this run -> Sky control by code only.

## AAB
builds\EndlessRunner-release-0.2.16-code18.aab, 131,803,422 B,
SHA256 20ECE2A00BC9DE34138E0C6EC682477951FF5D142F162A71635D3ECF4158436F,
manifest 0.2.16 / 18, only VIBRATE, jarsigner: jar verified. export_presets.cfg bumped (not committed).
osv-scanner: not installed, not downloaded.
## T9 note (Director, 2026-10-24)
In the 0.2.15/0.2.16 release (instant path, `is_release_ui()`), `ad_rewarded_earned` is NOT an ad view:
no video is shown, the mock reward is granted after one frame. Treat `revive_used {source:"instant_release"}`
as the revive signal and ignore that `ad_rewarded_earned` row for ad metrics. The duplicate row is cleaned up
in 0.3.0 when AdManager is rewritten.