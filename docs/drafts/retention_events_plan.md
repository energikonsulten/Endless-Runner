# Retention-events — implementeringsfärdig diff-plan (ingen kod ändrad)

Datum: 2026-10-17 (Europe/Stockholm). Status: **förslag för 0.2.16 före Production,
tillsammans med UG-kontrastfixen. Blockerar INTE Open testing med 0.2.15.**
Källa: `docs/drafts/retention_logging_audit.md` (Auditor: lokal NDJSON-logger,
ingen provider anropas) + `docs/12_full_audit.md`.

**Omfattning: bara loggning.** Allt lokalt i befintlig `AnalyticsManager`.
Ingen nätverkskod, ingen ny permission, ingen provider. Orört spelbeteende:
floors, LOW/HIGH/FULL, coins, power-ups, Casual/Hardcore, robot, audio.

Namn med `fil:rad`/funktion nedan kommer från Auditor-audit. Allt annat är
märkt **verifiera på PC** — projektet finns inte på boxen.

## Befintlig mekanism (ändras inte)

- Autoload `AnalyticsManager="*res://autoload/AnalyticsManager.gd"`,
  `LOG_DIR="user://analytics"`, NDJSON `user://analytics/session_<id>.jsonl`
  + `index.json`; `_append_line()` / `_update_index()`.
- Radformat via `log_event()` (`AnalyticsManager.gd:214`):
  `{v:1, t:unix, iso:datetime UTC, session, event, data:{...}}`.
- `set_provider()`-hook finns men anropas aldrig — rör den inte.

## Fil-för-fil diff-skiss (minsta säkra diff: 3 filer)

| Fil | Diff | Not |
|---|---|---|
| `autoload/SaveManager.gd` | Nytt persistent fält `install_unix` (installationsdatum) i befintlig save + föreslagen `claim_first_open()` (se §1). Exakt save-format/-API: **verifiera på PC**. | Ingen ny fil |
| `autoload/AnalyticsManager.gd` | Nya eventnamn (§1, §4–5), `run_id`-livscykel (§2), extra fält via befintlig `log_event`/`log_run_end`/`log_death`, avstängningsflagga (§Rollback). Befintliga signaturer för `log_run_start/log_run_end/log_death/log_powerup`: **verifiera på PC** och anpassa wrappers, ersätt inte. | Kärnan |
| `Game3D.gd` (sökväg: verifiera på PC) | Anrop/extra argument i befintliga `_analytics_run_start():6286`, `run_end`-väg `:4503`, `_analytics_death():6302`, `_on_upgrade_purchased(_id,_lvl):4571`, `_on_rewarded_coins_earned():4621`, `_continue_after_rewarded():4698`, `_on_extra_life_used` (namn enl. Auditor), `_trigger_battery_empty_death():4841`. | Bara logganrop |
| `DeathScreen.gd`, `UpgradeShop.gd`, `AdManager.gd`, övrigt | **Rörs inte** i mindiffen. Fallback om kostnad/revive-plats inte kan härledas i Game3D: stoppa och rapportera (§4–5) — gissa inte, expandera inte utan Directors beslut. | — |

### 1. `first_open` + persistent installationsdatum (SaveManager)

- `SaveManager` sparar i dag `total_coins`/highscores/upgrades, inget datum (Auditor §2 #1).
- Förslag (nya namn, **verifiera på PC** mot befintlig save-kod):
  - Fält: `install_unix: int = 0` (0 = aldrig satt). ISO härleds vid loggning, lagra inte två sannningar.
  - `claim_first_open() -> bool`: om `install_unix != 0` → `false`. Annars sätt `install_unix = nu`, spara via befintlig save-väg, returnera `true`. Anropas den när flaggan (§Rollback) är av → konsumera **inte** (datum blir då aktiveringsdatum, medvetet val).
- I `AnalyticsManager._start_session()` (efter `session_start`-raden): om
  `SaveManager.claim_first_open()` → `log_event("first_open", {install_unix, install_date:<iso UTC>})`.
  Autoload-ordning SaveManager före AnalyticsManager: **verifiera på PC** i `project.godot`; är ordningen fel, använd befintlig deferred-ready-krok — ingen ny autoload.
- Effekt: avfyras **bara första starten någonsin**, även om `user://analytics` rensas. Rensas hela save/user-dir räknas enheten som ny (känd lokal begränsning, Auditor §4).

### 2. `run_id` — samma id på `run_start` och `run_end`

- Auditor-gap: `Game3D._analytics_run_start()` går via `log_event` direkt och hoppar
  över `log_run_start()`, så `run_id/runs_this_session` saknas på Game3D-raden.
- Förslag i `AnalyticsManager` (namn **verifiera på PC** mot befintlig stil):
  `var _current_run_id := ""`, `var _last_run_id := ""` (för §5-claims efter run_end),
  `func _make_run_id() -> String` — unikt per run, t.ex. session-id + run-räknare + unix; exakt `session_id`-fältnamn i kod: verifiera.
- Livscykel: generera i run-start-vägen (`_analytics_run_start` → gå genom/komplettera
  `log_run_start()` i stället för bar `log_event`), återanvänd på `run_end` + `death`,
  kopiera till `_last_run_id`, sätt `_current_run_id = ""` **efter** att `run_end` skrivits.
  `level_reached {run_id}`/`highscore_update {run_id}` finns redan — peka dem på samma
  aktuella id om de i dag skapar eget (verifiera källan på PC; bara om det är en rad).
  Avslutas run via quit-to-menu (inget `run_end` i dag): inkludera id på befintlig
  quit-rad om trivialt, rensa alltid id — hitta inte på ett nytt `run_end`-tillfälle.

### 3. `run_end`/`death` kompletteras: level, floor, game_mode, riktig cause

Extra fält på befintliga `run_end {score, distance, reason:"death"}` (Game3D:4503)
och `death {score, run_coins, distance, used_any_extra_life, mode:"3d", records}`:

| Fält | Källa | Status |
|---|---|---|
| `run_id` | §2 | Förslag |
| `level` | Samma nivåvärde som `_analytics_level():6294`/`log_level_reached()` använder; getter/källa: verifiera på PC. Läs inte det separata `LevelManager level_manager`-eventet. | Verifiera |
| `floor_level` | Råvärdet (`-1` UG, `0` street, `1` train-top enl. `12_…`; exakt variabel på spelaren/Game3D: verifiera). Logga alltid råvärdet. | Verifiera |
| `floor` | Sträng bara om befintlig mappning/getter finns i kod. Annars utelämna fältet tills PC-kollen namnger den — hitta inte på "sky"-mappning. | Verifiera |
| `game_mode` | Samma källa/sträng som `run_start` redan loggar (`"casual"`/`"hardcore"`, via `GameMode` enl. `12_…`). | Finns på run_start |
| `cause` | Se nedan. Ersätter `log_death()`-defaulten `"obstacle"` som i dag alltid slår till. | Gap (Auditor #5) |
| `coin_balance` | §5 | Förslag |

- **Cause-regel:** okänd orsak loggas `"unknown"`, aldrig tyst `"obstacle"`.
  För in orsaken till `_analytics_death()`/`log_death()` utan att ändra kill-semantik:
  använd ev. befintlig parameter om den finns, annars en Game3D-variabel av typen
  `_pending_death_cause` som sätts före befintligt kill-anrop och nollas efter `death`-raden
  (namn/tillvägagångssätt: **verifiera på PC**).
- **Orsakskällor att verifiera på PC** — greppa alla kill/död-anropsställen; bara dessa är dokumenterade i dag:

  | `cause`-värde (förslag) | Källa | Stöd |
  |---|---|---|
  | `obstacle` | Hinderträff → kill-vägen (`--selftest-hit` spawner LOW och förväntar kill, `Game3D:5645`) | Dokumenterad dödsväg |
  | `battery_empty` | `_trigger_battery_empty_death():4841` — loggar redan `battery_empty {score, distance}` och anropar `kill()` | Dokumenterad, egen väg |
  | `fall` / hål / övrigt | **Ej dokumenterat som dödsorsak** (`fall_to_lower` är golvbyte, inte död). Lägg till värde först om grep på PC visar ett verkligt dödsanrop därifrån. | Verifiera på PC |

### 4. `upgrade_purchased` i `Game3D._on_upgrade_purchased`

Auditor #10: funktionen (`:4571`, signatur `(_id, _lvl)`) gör i dag bara
`_apply_upgrades_from_save()`; köp sker via `SaveManager.try_purchase_upgrade()`
(`UpgradeShop.gd:171`) utan event. Lägg **ett** logganrop i `_on_upgrade_purchased`
(efter lyckat köp — verifiera på PC att callbacken bara körs vid lyckat köp):

`upgrade_purchased {upgrade_id:_id, upgrade_name, level:_lvl, cost, coin_balance}`

- `upgrade_name` + `cost`: härled ur samma upgrade-definition som
  `try_purchase_upgrade()` använder. Vilket level kostnaden avser (`_lvl` vs `_lvl - 1`)
  och tabellens plats/namn: **verifiera på PC**. Kan de inte härledas i funktionen:
  stoppa och rapportera till Director — logga aldrig gissad kostnad.
- `coin_balance`: `SaveManager.get_total_coins()` efter köpet (namn enl. Auditor; verifiera).

### 5. `coin_balance`, `double_coins_claimed`, `revive_used`

- **`coin_balance` på `run_end`:** `SaveManager.get_total_coins()` (bank/total_coins).
  Verifiera på PC att run-coins är bankade före raden vid Game3D:4503; loggas värdet
  före bankning är fältet missvisande — rapportera ordningen, ändra inte banklogiken.
- **`double_coins_claimed`:** eget event i `_on_rewarded_coins_earned():4621`,
  **efter** kreditering (Auditor #9: i dag bara klick `menu_action/reward_double_coins`
  + generell `ad_rewarded_earned`). Schema: `{run_id (last), run_coins, coin_balance}` —
  fältnamn för run_coins/bank i befintlig `mark_double_coins_claimed(run_coins, bank)`:
  verifiera på PC och återanvänd.
- **`revive_used`:** logga på **användningsplatsen**, inte på annons-callback och inte
  på DeathScreen-klick (`menu_action/reward_extra_life` är bara intent, Auditor #8).
  Det gör att eventet även fyrar i release 0.2.15 där revive är direkt/utan video:
  - rewarded continue: i `_continue_after_rewarded():4698` bredvid befintlig
    `ad_continue {video_n}` (behåll den raden; lägg till `revive_used {source:"rewarded_continue", video_n}`).
  - extra-life-powerup som förbrukas: i `_on_extra_life_used` (Auditor), `source:"extra_life_powerup"` — exakt funktions-/typnamn: verifiera på PC.
  - direkt-revive i release: på den plats som faktiskt återupplivar spelaren
    (kandidat `_on_rewarded_life_earned` enl. Auditors QA-matris; exakt namn/väg:
    **verifiera på PC**), `source`-värde efter befintlig namngivning, förslagsvis `"instant_release"`.
  - Gemensamt: `{run_id (current eller last), game_mode}`. Hardcore får **ingen** ny
    revive-väg — eventet fyrar helt enkelt aldrig där, precis som i dag.

### Event-scheman (NDJSON, en rad per event; omslag `{v,t,iso,session,...}` som i dag)

```json
{"v":1,"t":0,"iso":"<UTC>","session":"<id>","event":"first_open","data":{"install_unix":0,"install_date":"<UTC>"}}
{"v":1,"t":0,"iso":"<UTC>","session":"<id>","event":"run_start","data":{"mode":"3d","game_mode":"casual","run_id":"<run>"}}
{"v":1,"t":0,"iso":"<UTC>","session":"<id>","event":"death","data":{"score":0,"run_coins":0,"distance":0.0,"cause":"battery_empty","level":1,"floor_level":-1,"game_mode":"casual","run_id":"<run>"}}
{"v":1,"t":0,"iso":"<UTC>","session":"<id>","event":"run_end","data":{"score":0,"distance":0.0,"reason":"death","cause":"battery_empty","level":1,"floor_level":-1,"game_mode":"casual","run_id":"<run>","coin_balance":0}}
{"v":1,"t":0,"iso":"<UTC>","session":"<id>","event":"upgrade_purchased","data":{"upgrade_id":"<id>","upgrade_name":"<namn>","level":1,"cost":0,"coin_balance":0}}
{"v":1,"t":0,"iso":"<UTC>","session":"<id>","event":"double_coins_claimed","data":{"run_id":"<run>","run_coins":0,"coin_balance":0}}
{"v":1,"t":0,"iso":"<UTC>","session":"<id>","event":"revive_used","data":{"run_id":"<run>","game_mode":"casual","source":"rewarded_continue"}}
```

Värden/fältnamn som inte är belagda i Auditor-audit (`install_*`, `source`-strängar,
ev. `floor`) är förslag tills PC-kollen bekräftar befintliga motsvarigheter.

## START_PROMPT för Jeff / Grok Build (en fas)

```text
START_PROMPT — Retention-events 0.2.16 (EN fas, bara loggning, ingen beteendeändring)

Läs docs/drafts/retention_events_plan.md + retention_logging_audit.md först.
Bryt inte floors, LOW/HIGH/FULL, coins, power-ups, Casual/Hardcore, robot eller
audio. Ingen nätverkskod, ingen ny permission, ingen provider.

1. Verifiera på PC: sökvägar/signaturer för AnalyticsManager (log_event,
   log_run_start/log_run_end/log_death), SaveManager (save-format,
   get_total_coins, try_purchase_upgrade + upgrade-tabell), Game3D-funktionerna
   i planen, GameMode-sträng för casual/hardcore, autoload-ordning, samt greppa
   alla kill-anropsställen för dödsorsaker. Rapportera avvikelser innan kod.
2. SaveManager: persistent install_unix + claim_first_open(). AnalyticsManager:
   logga first_open från _start_session() bara när claim ger true.
3. AnalyticsManager: _current_run_id/_last_run_id enligt planen. run_start går
   genom run-id-vägen; run_end/death bär samma id; rensa efter run_end.
4. run_end/death: lägg till level, floor_level (+floor bara om befintlig
   mappning finns), game_mode, coin_balance (get_total_coins efter bankning —
   verifiera ordningen vid Game3D:4503) och riktig cause. Default cause =
   "unknown". Sätt obstacle vid hinder-kill, battery_empty i
   _trigger_battery_empty_death. Inga andra cause-värden utan kodbevis från steg 1.
5. Game3D._on_upgrade_purchased: logga upgrade_purchased {upgrade_id,
   upgrade_name, level, cost, coin_balance} med namn/kostnad härledda ur
   befintlig upgrade-definition (verifiera level-index). Går det inte: stoppa
   och rapportera, gissa inte. Lägg double_coins_claimed efter kreditering i
   _on_rewarded_coins_earned; lägg revive_used på verklig användningsplats
   (rewarded continue, extra-life-förbrukning, release-direktrevive) — aldrig
   på DeathScreen-klick eller ren annons-callback.
6. Allt bakom ny flagga retention_events_enabled=true i AnalyticsManager
   (förslag, verifiera namnstil). Gamla events/fält orörda.
7. QA: start_qa.bat + jsonl-kontroll enligt planen (ingen Jimmy-playtest):
   first_open exakt en gång över två starter, samma run_id på paret
   run_start/run_end, cause varierar (obstacle via --selftest-hit utan --qa,
   battery_empty via icke-god-körning), coin_balance == bank på DeathScreen-raden.
   Rapportera session_*.jsonl + eventrader som bevis, screenshots bara som stöd.
8. Rapportera session-id, ändrade filer/rader och alla "verifiera"-fynd från
   steg 1. Stanna — en fas, inget mer.
```

## QA (Auditors matris §3, utökad — `start_qa.bat` + `.jsonl`, ingen Jimmy-playtest)

Bevis = rad i rätt `session_*.jsonl` med väntade fält; PNG är bara stöd (Auditor-regeln).

| Kontroll | Väg | Godkänt när |
|---|---|---|
| `first_open` bara en gång | Två process-starter i rad på test-PC (första med rensad user-dir — bara test-enhet) | Start 1: exakt en `first_open`, `install_unix` satt i SaveManager-save. Start 2: **ingen** ny rad, datum oförändrat. |
| Samma `run_id`-par | `start_qa.bat` (Casual) för `run_start`; tvångsdöd `--selftest-hit` **utan** `--qa` för slutparet (QA god-mode dör inte) | `run_start.run_id == death.run_id == run_end.run_id`; nästa run får nytt id. |
| Riktig `cause` varierar | `--selftest-hit` → `obstacle`. Icke-god körning tills banken töms → `battery_empty` (QA god ger bara `battery_empty`-eventet och returnerar före `kill()` vid 4842 — halva vägen, räcker inte) | Två olika `cause`-värden i jsonl; ingen död ger `"obstacle"` utan hinderbevis; okänd väg ger `"unknown"`. |
| Fält kompletta | Samma dödskörningar som ovan | `run_end`+`death` har `level, floor_level, game_mode:"casual", coin_balance`; `coin_balance` == `bank` på DeathScreen-show `menu_action`-raden i samma session. |
| `upgrade_purchased` | Ingen auto-väg till butiksköp finns i QA i dag (Auditor #10/§3) | Rad med korrekt `cost/level/coin_balance` om köp kan triggas via befintlig debug-väg (**verifiera på PC**); annars kodgranskning + radens frånvaro rapporteras som overifierad, inte godkänd. |
| `double_coins_claimed` / `revive_used` | DeathScreen-väg med mock (AdManager på PC, Auditor §3) + release-direktvägen | Egen claim-/revive-rad finns — `menu_action`-klick eller `ad_rewarded_earned` ensamt är **inte** godkänt. Direktrevive fyrar `revive_used` även utan annonsrad. |
| Regression | Vanlig `start_qa.bat --qa-seconds=90` | `session_start` först, `session_end {duration_sec, runs_this_session}` vid auto-quit (saknad rad = bugg, Auditor §3), screenshots som förut, spelet beter sig identiskt. |
| Hardcore-fält | `start_qa.bat` är Casual-låst (Auditor §3) | `game_mode:"hardcore"` på run_end: kodgranskning endast — markera overifierad i QA, ingen playtest. |

## Rollback

- Events/fält är **additiva**: gamla läsare ignorerar nya fält; ingen migrering.
- Ny flagga (förslag, finns ej i dag — verifiera namnstil på PC):
  `retention_events_enabled = false` i `AnalyticsManager` → inga nya events,
  inga extra fält, exakt dagens loggform. En rad, ingen ombyggnad.
- Persistent `install_unix` blir kvar oanvänd om flaggan stängs av (ofarligt,
  lokalt). Hård rollback: reverta `AnalyticsManager.gd`, `SaveManager.gd`,
  `Game3D.gd` — inga andra filer är rörda.

## Risker (korta)

| Risk | Åtgärd i diffen |
|---|---|
| `cause` ser ifylld ut men är fel (dagens bugg) | Default `"unknown"`; bara kodbevisade värden från kill-grep |
| `coin_balance` före bankning | Verifiera ordningen vid :4503 i steg 1; rapportera, ändra inte banklogik |
| Kostnad med fel level-index | Härled ur `try_purchase_upgrade`-tabellen; stopp vid osäkerhet |
| `run_id` tappas till post-run-claims | `_last_run_id` behålls för `double_coins_claimed`/`revive_used` |
| Autoload-ordning Save/Analytics | Verifiera i `project.godot` före kod; deferred-krok om det behövs |
