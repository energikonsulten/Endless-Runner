# Retention-loggningsaudit — Cyber Runner / Endless Runner

**Datum:** 2026-10-17 (Europe/Stockholm)  
**Uppdrag:** Underlag till Directors retention-QA-plan D1/D7 efter lansering. Ingen kod ändrad.  
**Källor:** PC-kod `C:\Users\jimpa\Documents\Endless_Runner\` (maskin ZYGOT1) — boxen `/home/box/CyberRunner/` har bara docs/assets, inget Godot-projekt. Planer lästa på boxen: `docs/30_Master_Plan_2026.md`, `docs/33_Plan_Professional_Flow.md`, `docs/12_full_audit.md`, `docs/38_Plan_QA_Godmode.md` / `17_qa_godmode.md`.  
**Metod:** Läsning av `autoload/AnalyticsManager.gd` i sin helhet + grep över `scripts/**, autoload/**` på `AnalyticsManager.|_analytics_event|log_event|log_run_|log_death|log_powerup|revive|upgrade|first_open|Firebase`. Varje "finns" nedan har fil/funktion-evidens. Ingen evidens = saknas/delvis.

---

## 1. Inventering — vad loggas i dag

### 1.1 Mekanism (lokal, ingen backend)

| Del | Evidens | Fakta |
|---|---|---|
| Autoload | `project.godot:28` `AnalyticsManager="*res://autoload/AnalyticsManager.gd"` | Aktiv i alla scener. |
| Lagring | `AnalyticsManager.gd` `LOG_DIR="user://analytics"`, `_append_line()` / `_update_index()` | NDJSON: `user://analytics/session_<id>.jsonl` + `index.json` (schema, last_session, lista sessionsfiler). Append per event. |
| Radformat | `log_event()` `AnalyticsManager.gd:214` | `{v:1, t:unix, iso:datetime UTC, session:session_id, event, data:{...}}`. Tidsstämpel + session-id finns alltså på **varje** rad — grunden för sessionslängd och återkomst samma enhet. |
| Session-id | `_make_session_id()` datum/tid + `randi()%10000` | Ny per process-start (`_ready()->_start_session()`). Ingen persistent install-/spelare-id. |
| Remote/provider | `set_provider(provider)` + kommentar "Firebase / GameAnalytics senare" (`AnalyticsManager.gd:61-64`) | Hook finns, **ingen provider sätts någonstans** (grep: inga anrop till `set_provider`, ingen Firebase/GameAnalytics/backend/HTTP i kod). Allt stannar lokalt på enheten. |
| Övrig lokal logg | `Log.p(...)` konsol/debug genom `Game3D.gd` m.fl.; `PerfLogger` autoload; `ScreenshotCapture` (`--screenshots`, PNG var 5 s) | Konsol/Screenshot är QA-stöd, inte strukturerad retention-data. Ingen annan event-fil hittad (`*.jsonl` bara via AnalyticsManager-mönstret). |

### 1.2 Befintliga events (konstanter i AnalyticsManager)

Konstanter `AnalyticsManager.gd:22-36`: `session_start, session_end, run_start, run_end, death, powerup_used, level_reached, level_complete, coin_collected, highscore_update, menu_action, drop_off, play_again, quit_to_menu`.

| Event | Parametrar (payload) | Sätts var (fil:funkt.) |
|---|---|---|
| `session_start` | `schema, platform, engine` (+ radens `t/iso/session`) | `AnalyticsManager._start_session()` |
| `session_end` | `reason, duration_sec, runs_this_session, event_count` | `AnalyticsManager.end_session()` via `_on_tree_exiting` / `NOTIFICATION_WM_CLOSE_REQUEST` |
| `drop_off` | `reason, last_screen, runs_this_session, run_active` (även `quit_to_menu_mid_run`) | `AnalyticsManager.end_session()`, `log_quit_to_menu()` |
| `run_start` | Se gap-tabell — två vägar, olika payload | `Game3D._analytics_run_start():6286` (`log_event` direkt), fallback `AnalyticsManager.log_run_start()` |
| `run_end` | Se gap-tabell | `Game3D:4503` vid död; `AnalyticsManager.log_run_end()` (anropas ej från Game3D-dödsvägen med full meta) |
| `death` | `score, run_coins, distance, used_any_extra_life, mode:"3d", records` + `cause` (default, se §2) | `Game3D._analytics_death():6302` → `AnalyticsManager.log_death()` |
| `powerup_used` | `type, type_name` (+ `run_id` via `log_powerup`) | `Game3D._on_powerup_collected():4353` (`_analytics_event`); API även `AnalyticsManager.log_powerup():151` |
| `level_reached` | `level, speed, run_id` | `Game3D._analytics_level():6294` → `log_level_reached()` |
| `level_complete` | `level` | `Game3D._on_level_completed():994`; även `LevelManager:242` som `level_complete_internal` |
| `coin_collected` | `amount, run_total, kind:"coin"` | `Game3D:4286` |
| `battery_collected` | `amount, battery, recharge` | `Game3D:4313` |
| `highscore_update` | `board, score, is_new, run_id` | `AnalyticsManager.log_highscore()` (via `Game.gd:1088`, 2D/legacy-väg) |
| `menu_action` | `screen, action` (+ DeathScreen-show: `score, run_coins, bank, is_new_record`) | `set_screen()`, `MainMenu.gd:283/355`, `DeathScreen.gd:193/320/330/342/354/364/374`, `IAPShop.gd:52` |
| `play_again` / `quit_to_menu` | `run_id/runs_this_session` resp. `from` | `Game3D:4545/4550`, `AnalyticsManager.log_play_again/log_quit_to_menu` |

### 1.3 Extra events utanför AnalyticsManager-konstanterna (samma `log_event`-rör)

| Event | Parametrar | Sätts var |
|---|---|---|
| `underground_enter` / `underground_exit` | `{}` (tom) | `Game3D:2818 / 2838` |
| `ramp_up` / `hole_down` | `{}` | `Game3D:4379 / 4386` |
| `battery_empty` | `score, distance` | `Game3D:4841` `_trigger_battery_empty_death()` |
| `ad_continue` | `video_n` (antal video-continues denna run) | `Game3D:4698` i `_continue_after_rewarded()` |
| `level_manager` | `action:"run_start", level, speed` | `LevelManager.gd:90` |
| `player_kill_final` | `lane, had_shield, extra_lives` | `Player.gd:370` (2D-spelaren; Game3D använder Player3D) |
| `ad_interstitial_show/closed`, `ad_rewarded_show/earned/closed` | `mock`, `reward_type` m.m. | `AdManager.gd:219/242/292/326/344` |
| `iap_purchase_started/succeeded/failed/cancelled`, `iap_restore_*` | `product_id, mock` m.m. | `IAPManager.gd:165/186/197/208/270/278` |
| `menu_action` DeathScreen-val | `action: reward_extra_life / reward_double_coins / shop / skins / to_menu / play_again` | `DeathScreen.gd:320-374` — **klick/intent**, inte bekräftad belöning |

---

## 2. Gap-analys mot Directors minimiset (D1/D7 dag 1)

**Summering: Finns 3 · Delvis 6 · Saknas 2 (av 11).**

| # | Minikrav | Status | Evidens / vad som saknas |
|---|---|---|---|
| 1 | `first_open` | **Saknas** | Ingen `first_open/install_date/first_launch` i kod (grep 0 träffar utom Firebase-kommentar). `SaveManager.gd` sparar `total_coins`/highscores/upgrades men **inget installationsdatum**. Första `session_start` i äldsta `.jsonl` är enda proxy — opålitlig om loggar rensas. |
| 2 | `session_start` | **Finns** | `AnalyticsManager._start_session()` → `session_start {schema, platform, engine}` + `t/iso/session` per rad. |
| 3 | `session_end` + sessionslängd | **Finns** | `end_session()` → `session_end {reason, duration_sec, runs_this_session, event_count}`; även `get_session_duration_sec()`. Triggas vid `tree_exiting`/`app_close`. Verifiera att QA:s `get_tree().quit()` ger raden (se §3). |
| 4 | `run_start` | **Delvis** | `Game3D._analytics_run_start():6286` loggar `run_start {mode:"3d", game_mode:"casual"/"hardcore"}` — bra mode-tagg. Men den går via `log_event` direkt och **hoppar över `log_run_start()`**, så `run_id/runs_this_session` saknas på Game3D-raden. Startnivå finns bara separat i `LevelManager level_manager/run_start {level, speed}`. |
| 5 | `run_end` (level, score/distans, coins, dödsorsak, floor/mode) | **Delvis** | Dödsväg `Game3D:4503`: `run_end {score, distance, reason:"death"}`. `death`-eventet har `score, run_coins, distance, used_any_extra_life, mode:"3d", records`. **Saknas i båda:** `level`, `floor` (street/train/sky/UG -1), riktig dödsorsak, `game_mode` (casual/hardcore). `cause` i `log_death()` blir alltid default `"obstacle"` — Game3D-anroparen skickar aldrig `cause`, trots att batteridöd har egen väg (`battery_empty:4841` → `kill()`). Mode finns på `run_start`, inte på `run_end/death`. |
| 6 | `level_up` | **Delvis** | Semantiskt finns: `level_reached {level, speed, run_id}` (`Game3D._analytics_level`) + `level_complete {level}`. Eventnamnet `level_up` används inte. Räcker för analys om Director accepterar namnmappning. |
| 7 | `powerup_taken` (typ) | **Finns** | `powerup_used {type, type_name}` vid pickup, `Game3D._on_powerup_collected():4353`; typnamn mappas även i `AnalyticsManager._powerup_name()` (magnet/shield/double_coins/extra_life/speedboost). Namn skiljer (`_used` vs `_taken`), innehållet är rätt. |
| 8 | `revive_used` | **Delvis** | Video-revive: `ad_continue {video_n}` efter lyckad rewarded (`Game3D:4698`) + `AdManager ad_rewarded_earned`. Men: inget enhetligt `revive_used`; DeathScreen `menu_action/reward_extra_life` är bara klick; ExtraLife-**powerup** som förbrukas (`_on_extra_life_used`, Game3D) loggar **inget** event (syns bara som flaggan `used_any_extra_life` på nästa `death`). Hardcore har avsiktligt ingen video-revive. |
| 9 | `double_coins_claimed` | **Delvis** | Klick loggas (`DeathScreen menu_action/reward_double_coins`). Lyckad claim i `Game3D._on_rewarded_coins_earned():4621` loggar **inget eget event** — bara generisk `ad_rewarded_earned` från AdManager + UI-anrop `mark_double_coins_claimed(run_coins, bank)`. Claim går att härleda, inte läsa direkt. |
| 10 | `upgrade_purchased` | **Saknas** | `Game3D._on_upgrade_purchased(_id,_lvl):4571` gör bara `_apply_upgrades_from_save()` — **inget analytics-anrop**. `UpgradeShop.gd:171` köper via `SaveManager.try_purchase_upgrade()` utan event. (IAP-events `iap_purchase_*` gäller riktiga pengar, inte coin-upgrades.) |
| 11 | `coin_balance` | **Delvis** | Banken finns (`SaveManager.total_coins / get_total_coins()`) och syns i DeathScreen-show `menu_action {bank}` + härledbart ur `coin_collected.run_total`. Men Game3D:s `coin_collected {amount, run_total, kind}` saknar `bank_total` (2D-vägen `Game.gd log_coins(amount, current, _bank_total())` har det — Game3D är live-vägen). Inget event heter `coin_balance`, ingen balans vid run_end/upgrade. |

### Mot Master Plan / Flow Plan

- **Matches plan:** `30_Master_Plan_2026.md` kräver ingen retention-/analytics-spec — den nämner bara QA via `start_qa.bat` + ScreenshotCapture + QA god-mode (rad 34) och "Live-annonser (mock finns / planerad)" som Senare (C3). `12_full_audit.md:23` bekräftar bara att AnalyticsManager-autoloaden finns (OK). `33_Plan_Professional_Flow.md` (flow/våningar/rytm) har inga analytics-krav. Nuvarande lokala NDJSON-logger är alltså **inte ett planbrott** — den är mer än planen kräver för balans/Grok Build (filens egen docstring).
- **Missing (mot Directors nya minimiset, inte mot Master Plan):** `first_open` + persistent installationsdatum, `upgrade_purchased`, samt fälten `level/floor/cause/game_mode` på `run_end/death`. Utan dessa går D1/D7-cohort och run-kvalitet inte att räkna ens lokalt per enhet.
- **Bugs / cheap feel:** Inget spelkänslo-fel. Enda "billiga" risken är datakvalitet: `death.cause` ser ifylld ut men är alltid `"obstacle"` — lätt att misstolka som riktig orsaksfördelning i en dashboard. Dödsorsak måste märkas opålitlig tills #5 fixas.

---

## 3. QA-verifiering utan Jimmy-playtest

Princip: Jimmy gör **inga** playtests. Allt körs via `start_qa.bat` (`Godot --path . -- --qa --screenshots --qa-seconds=90`, Casual god-mode, auto-quit) + maskinell granskning av `user://analytics/session_*.jsonl` (på PC: Godot user-dir för projektet) och `screenshots/session_*/`. Ett event är verifierat först när raden finns i rätt sessions-`.jsonl` med väntade fält — screenshot är stöd, inte bevis.

| Event | QA-väg (ingen människa vid tangentbordet) | Förväntad loggrad / kontroll |
|---|---|---|
| `session_start` | Varje `start_qa.bat`-körning startar ny process. | Första raden i ny `session_*.jsonl`: `session_start` + `index.json` pekar på filen. |
| `session_end` + längd | Auto-quit efter `--qa-seconds=90` (`ScreenshotCapture` → `get_tree().quit()`). | Sista rader: `drop_off` + `session_end` med `duration_sec` ≈ sessionstid, `runs_this_session>=1`. **Om raden saknas vid QA-quit är det en bugg att rapportera** (stängningsvägen skiljer sig från app_close). |
| `run_start` | QA auto-startar Casual-runda (LoadingScreen hoppar menyn vid `--qa`). | `run_start {game_mode:"casual"}` tidigt i filen. Hardcore-variant kan inte verifieras av `start_qa.bat` (Casual-låst) — markera som manuell kodgranskning, inte playtest. |
| `run_end` / `death` | God-mode dör inte av hinder. Tvångsdöd: debug-flagg `--selftest-hit` (spawner LOW på spelaren, förväntar kill, `Game3D:5645`, skriver `SELFTEST_HIT_OK/FAIL`) — kör **utan** `--qa`. Batteridöd: QA god ger `battery_empty`-event men returnerar före `kill()` (`Game3D:4842`) — bevisar halva vägen; full batteridöd kräver icke-god debug-körning tills banken töms. | `death` + `run_end {reason:"death"}` i jsonl; kontrollera samtidigt de saknade fälten (level/floor/cause) för gap-bekräftelse. Screenshots: DeathScreen-shot är stöd. |
| `level_reached/complete` | 90 s QA når normalt L2 (känt från tidigare QA-sessioner). Längre/högre: `--qa-seconds=180` resp. `--qa-level=N` (LevelManager debug). | `level_reached {level:2,...}` + `level_complete` i jsonl i tidsordning. |
| `powerup_used` | `--qa-hud-demo` (QA-only: scriptad pickup var 2,2 s inkl. varje power-up, `Game3D:5508`) under `--qa`. | En `powerup_used {type_name}` per typ i jsonl; HUD-toast på PNG som stöd. |
| `revive_used` (`ad_continue`) | Death-väg utan god-mode (`--selftest-hit` för död) → DeathScreen rewarded är **mock** i AdManager på PC, så extra-life kan beviljas utan riktig annons. Automatisering av knappklick saknas i dag — verifiera tills vidare: (a) kodväg DeathScreen→`_on_rewarded_life_earned`→`_continue_after_rewarded`, (b) jsonl ska visa `ad_rewarded_earned` + `ad_continue {video_n:1}` om vägen körs. Ny QA-flagga för auto-klick är en Build-uppgift, inte Jimmy. | `ad_continue` i jsonl = bevis. Frånvaro efter mock-revive = bugg/gap, rapportera. |
| `double_coins_claimed` | Samma DeathScreen/mock-väg som ovan, double-coins-knappen. | I dag förväntas bara `menu_action/reward_double_coins` + `ad_rewarded_earned` — **avsaknad av eget claim-event bekräftar gap #9**. |
| `upgrade_purchased` | Kan inte verifieras — eventet finns inte. Butiksköp i QA saknar auto-väg. | Förväntat resultat i dag: **ingen rad**. Det är själva gap-beviset (#10). |
| `coin_balance` (delvis) | Vanlig QA-runda samlar coins. | `coin_collected {run_total}` finns; kontrollera att `bank_total` saknas på Game3D-rader (gap #11). DeathScreen-show-raden med `bank` är enda bank-beviset. |
| `first_open` | Radera/flytta test-enhetens user-dir och starta om skulle vara testet — men eventet finns inte, så testet i dag bara bekräftar avsaknad. | Ingen rad i dag. Efter ev. fix: exakt en `first_open` vid första start, ingen vid andra. |

Regel för QA-rapport: citera `session_<id>.jsonl` + eventnamn + fält, inte bara PNG-nummer. PNG utan jsonl-rad = overifierat (samma princip som tidigare audits: screenshots ensamma bevisar inte kodvägar under QA GOD).

---

## 4. D1/D7-retention — definition med vår data, och vad som inte går lokalt

### Definition (cohort per enhet/installation)

- **Installationsdag (dag 0):** datum för installationens första session. I dag: saknas som fält — proxy = datum i äldsta lokala `session_*.jsonl` (`session_start`-radens `iso`). Efter ev. `first_open`-fix: `first_open`-datumet, sparat persistent (t.ex. SaveManager), är dag 0.
- **D1-retention:** andel av dag-0-cohorten som har minst en `session_start` på kalenderdag +1 (i enhetens lokala tid).
- **D7-retention:** samma, minst en `session_start` på kalenderdag +7. (Om Director menar "senast dag 7" i stället för exakt dag 7 måste det beslutas före lansering — räkna exakt-dag som default, det är branschstandard.)
- **Stödmått som går att räkna lokalt per enhet:** sessions/dag, `session_end.duration_sec`, runs/session (`runs_this_session`), `level_reached`, dödsfördelning (utom `cause`, se ovan), revive/double-coins-härledning.

### Vad som INTE går att mäta lokalt utan backend/Firebase

1. **Cohort över spelare:** D1/D7 är en andel av många installationer. Lokala jsonl-filer lämnar aldrig enheten (ingen provider, ingen uppladdning) — på Directors dator syns bara test-enheternas filer. Riktig D1/D7 kräver backend/Firebase (eller Play Console-mått) som samlar `first_open` + `session_start` med persistent anonym spelar-/installations-id.
2. **Avinstallation / nyinstallation:** Lokal logg försvinner med appdata; ominstallation ser ut som ny spelare. Installations-id överlever inte utan konto/backend.
3. **Tidszon/kalenderdag konsekvent:** `iso` är UTC i raden, sessions-idet lokalt — dag-gränser blir fel om man blandar dem. Backend bör räkna cohort-dag i spelarens lokala tid eller enhetlig UTC, ett val som måste låsas i planen.
4. **Flera enheter per spelare, plattformsjämförelse, A/B:** Kräver id + uppladdning. Finns inte i dag.
5. **Play Console-retention som ersättning:** Google Play rapporterar egen retention för publicerade appar, men den kan inte kopplas till våra events (level, dödsorsak, revive) — den ersätter inte event-loggningen, den kompletterar dag-1-kollen.

Slutsats: Med dagens kod kan vi **QA-verifiera att events avfyras** lokalt (§3), men vi kan **inte mäta D1/D7 på riktiga spelare** förrän en provider (Firebase/GameAnalytics/egen backend) kopplas till den befintliga `set_provider()`-hooken och `first_open` + installationsdatum finns.

---

## Single next fix (EN)

**Lägg till `first_open` + persistent installationsdatum och skicka med `level, floor, game_mode, cause` på `run_end/death` (Director/Build beslutar kodändringen — denna audit ändrar ingen kod).** Det är det minsta som gör §3:s QA-matris fullt verifierbar och §4:s cohort-definition möjlig att räkna den dag en provider kopplas på. `upgrade_purchased` + `coin_balance` är nästa steg efter det, inte samtidigt.

