# Retention-events — detaljerad spec 0.2.16

Datum: 2026-10-17 (Europe/Stockholm). Status: spec ovanpå `retention_events_plan.md`, källa `retention_logging_audit.md`. **Bara loggning.** Ingen nätverkskod, ingen ny permission, ingen provider. Orört: floors, LOW/HIGH/FULL, coins/power-ups som spelbeteende, Casual/Hardcore, robot, audio. Föreslagen i 0.2.16 före Production med UG-kontrastfixen; blockerar INTE Open testing 0.2.15.

Regel: namn/filer/funktioner från audit/plan är belagda. Allt annat markeras **verifiera på PC** — Godot-projektet finns inte på boxen.

## 1. Gemensamt radformat (befintligt, ändras inte)

Varje NDJSON-rad i `user://analytics/session_<id>.jsonl` skrivs av `AnalyticsManager.log_event()` (`autoload/AnalyticsManager.gd:214`, **verifiera på PC** exakt rad):

```json
{"v":1,"t":1760611200,"iso":"2026-10-17T06:00:00Z","session":"<session_id>","event":"<namn>","data":{}}
```

| Fält | Typ | Betydelse |
|---|---|---|
| `v` | int | Schemaversion, i dag `1`. Nya events höjer inte `v` utan Directors beslut. |
| `t` | int (unix s, UTC) | Sekundprecision. Sortering: filordning primärt, `t` sekundärt (samma sekund är vanlig i QA). |
| `iso` | String (UTC) | Läsbar spegel av `t`. Använd `t` i beräkningar, aldrig lokal parsing av `iso`. |
| `session` | String | Process-session, ny per start (`_make_session_id()`, audit §1.1). Inte installations-id. |
| `event` | String | Eventnamn enligt §2. |
| `data` | Dictionary | Eventparametrar enligt §2; saknat värde = utelämna fältet, aldrig `null`-gissning. Se undantag `cause="unknown"` i §2.4. |

Lokal dag/gränser räknas enligt §3.1, inte från rå `iso`-sträng.

## 2. Exakt event-schema

### 2.1 Översikt

| Event | Nytt/ändrat | Avfyras när | Fil/funktion (belagt = audit/plan) |
|---|---|---|---|
| `first_open` | Nytt | Första process-starten någonsin på bevarad save, exakt en gång | `AnalyticsManager._start_session()` efter `session_start`; gate i SaveManager. Båda: namn verifierade i plan, exakt kodplats **verifiera på PC** |
| installationsdatum | Ny persistent save-nyckel, inget eget event | Sätts i samma ögonblick som `first_open` tillåts | `autoload/SaveManager.gd`, nyckel §2.2 |
| `run_start` | Kompletteras med `run_id` | Varje run-start, före spel | `Game3D._analytics_run_start():6286` → ska gå via/kompletteras av `AnalyticsManager.log_run_start()`. Signaturer **verifiera på PC** |
| `run_end` | Kompletteras | När run avslutas med död enligt befintlig väg | `Game3D:4503` / `AnalyticsManager.log_run_end()`. Exakt anrop **verifiera på PC** |
| `death` | Kompletteras | Vid död, i befintlig ordning mot `run_end` | `Game3D._analytics_death():6302` → `AnalyticsManager.log_death()` |
| `upgrade_purchased` | Nytt | Efter lyckat coin-köp, efter att save/apply är klar | `Game3D._on_upgrade_purchased(_id,_lvl):4571`; definition/kostnad från samma tabell som `SaveManager.try_purchase_upgrade()` (`UpgradeShop.gd:171`). Indexregler **verifiera på PC** |
| `double_coins_claimed` | Nytt | Efter att dubbla run-coins faktiskt krediterats banken | `Game3D._on_rewarded_coins_earned():4621` |
| `revive_used` | Nytt | I ögonblicket spelaren faktiskt återupplivas/fortsätter | Se §2.8: `_continue_after_rewarded():4698`, extra-life-förbrukning, direkt-revive release. Funktionsnamn delvis **verifiera på PC** |

### 2.2 `first_open` + persistent installationsdatum

SaveManager-nyckel (förslag i plan, **verifiera på PC** mot befintligt save-format/API):

| Nyckel | Typ | Regel |
|---|---|---|
| `install_unix` | int, unix s UTC, default `0` | `0` = aldrig satt. Skrivs exakt en gång till aktuell unix-tid första gången claim tillåts, via befintlig save-väg, innan/atomiskt med att `true` returneras så långt plattformen tillåter (**verifiera på PC**: save-API/flush). Aldrig överwrite när `!= 0`. Enda sanningen; datumsträngar härleds. |

Föreslagen gate (namn från plan, **verifiera på PC**): `claim_first_open() -> bool` — `install_unix != 0` → `false` utan write; `== 0` → sätt + spara + `true`. Om retention-flaggan (plan: `retention_events_enabled`, **verifiera på PC** namnstil) är av: konsumera inte (`false` utan write), så datumet blir aktiveringsdatum vid senare påslag — medvetet val i plan.

`first_open.data`:

| Param | Typ | Regel |
|---|---|---|
| `install_unix` | int | Samma värde som nyss persistats; `> 0`. |
| `install_date` | String, ISO-8601 UTC härledd ur `install_unix` | Exempel `"2026-10-17T06:00:00Z"`. Aldrig fristående källa. |

När: i `AnalyticsManager._start_session()` efter `session_start`-raden, bara när claim ger `true`. Autoload-ordning SaveManager före AnalyticsManager **verifiera på PC** i `project.godot`; annars befintlig deferred-ready-krok, ingen ny autoload.

Exempelrad (exempelvärden):

```json
{"v":1,"t":1760611200,"iso":"2026-10-17T06:00:00Z","session":"s_exempel","event":"first_open","data":{"install_unix":1760611200,"install_date":"2026-10-17T06:00:00Z"}}
```

### 2.3 Delat `run_id` på `run_start`/`run_end` (och `death`)

| Param | Typ | Regel |
|---|---|---|
| `run_id` | String, icke-tom | Genereras vid run-start i AnalyticsManager (plan: `_current_run_id`, format session-id + run-räknare + unix är förslag — exakt `session_id`-fält/format **verifiera på PC**, följ befintlig stil). Samma värde på `run_start`, `death`, `run_end` för samma run. Nytt värde nästa run. |

Livscykel: sätt vid run-start-vägen (plan: sluta hoppa över `log_run_start()` med bar `log_event`); kopiera till `_last_run_id` och nollställ `_current_run_id` först efter att `run_end` skrivits, så post-run-claims (§2.7–2.8) kan använda `last`. Befintliga `level_reached {run_id}`/`highscore_update {run_id}` pekas mot samma aktuella id bara om PC-kollen visar att det är en en-rads ändring (plan §2). Quit-to-menu utan `run_end` i dag: lägg inte till nytt `run_end`-tillfälle; inkludera id på befintlig quit-rad bara om trivialt, rensa alltid id.

`run_start.data` — befintligt + nytt (befintliga fält belagda i audit: `mode:"3d"`, `game_mode`):

| Param | Typ | Värden/källa |
|---|---|---|
| `mode` | String | Befintligt `"3d"` (Game3D-vägen). Ändra inte. |
| `game_mode` | String | `"casual"` / `"hardcore"` — samma källa/sträng som i dag på `run_start` (via `GameMode` enl. `12_full_audit.md`/plan). |
| `run_id` | String | Nytt, enligt ovan. |
| `runs_this_session` | int | Finns i `log_run_start()`-vägen men saknas på Game3D-raden i dag (audit gap #4). Ta med **bara** om det följer av att gå via `log_run_start()`; annars utelämna — **verifiera på PC**. |

```json
{"v":1,"t":1760611205,"iso":"2026-10-17T06:00:05Z","session":"s_exempel","event":"run_start","data":{"mode":"3d","game_mode":"casual","run_id":"s_exempel_r1"}}
```

### 2.4 `run_end` kompletterad + `death` kompletterad

Befintligt i dag: `run_end {score, distance, reason:"death"}` (Game3D:4503), `death {score, run_coins, distance, used_any_extra_life, mode:"3d", records}` (audit §1.2). Nya fält är additiva; gamla fält/namn/typer ändras inte.

`run_end.data` (samma fältuppsättning ska speglas på `death` där det står "även death"):

| Param | Typ | När/källa | Status |
|---|---|---|---|
| `score` | int | Befintligt, slutscore | Finns |
| `distance` | float (m) | Befintligt | Finns |
| `reason` | String | Befintligt `"death"` på dödsvägen; andra befintliga värden orörda | Finns |
| `run_id` | String | §2.3, identisk med parets `run_start` | Nytt |
| `level` | int, `>= 1` | Samma nivåvärde som `_analytics_level():6294`/`log_level_reached()` använder; getter **verifiera på PC**. Läs inte `LevelManager level_manager`-eventet | Nytt |
| `floor_level` | int | Råvärde alltid: `-1` UG, `0` street, `1` train-top (enl. `12_full_audit.md`/plan). Exakt spelar/Game3D-variabel **verifiera på PC** | Nytt |
| `floor` | String | **Bara** om befintlig mappning/getter finns i kod; annars utelämna helt. Hitta inte på `"sky"`-mappning | Villkorat, **verifiera på PC** |
| `game_mode` | String | `"casual"`/`"hardcore"`, samma källa som `run_start` (§2.3) — även på `death` | Nytt på dessa events |
| `cause` | String | Riktig dödsorsak, se tabell nedan — även på `death`, ersätter `log_death()`-defaulten `"obstacle"` | Nytt/korrigerat |
| `coin_balance` | int, `>= 0` | Bank/total efter bankning, §2.5 — på `run_end`; på `death` bara om samma bankade värde finns vid den tidpunkten, annars utelämna på `death` (**verifiera på PC** ordningen) | Nytt |

`death.data` behåller dessutom befintliga `run_coins` (int), `used_any_extra_life` (bool), `mode:"3d"`, `records` (befintlig typ, **verifiera på PC**) och får `run_id`, `level`, `floor_level`, villkorat `floor`, `game_mode`, `cause` enligt ovan.

`cause`-värden — bara kodbevisade vägar, default `"unknown"`:

| Värde | Villkor | Källa | Status |
|---|---|---|---|
| `"obstacle"` | Endast hinderträff som faktiskt dödar | Kill-vägen; `--selftest-hit` spawnar LOW och förväntar kill (`Game3D:5645`) | Dokumenterad dödsväg |
| `"battery_empty"` | Bank/batteri tomt som dödar | `Game3D._trigger_battery_empty_death():4841`, loggar redan `battery_empty {score,distance}` och anropar `kill()` | Dokumenterad, egen väg |
| `"unknown"` | All död där ingen kodbevisad orsak kan sättas | Default i ny loggväg; sätts explicit | Ny regel (plan): okänd får aldrig tyst bli `"obstacle"` |
| `fall`/hål/övrigt | **Inget värde definieras nu** | `fall_to_lower` är golvbyte, inte död. Lägg till värde först om grep på PC visar verkligt dödsanrop därifrån | **Verifiera på PC**, förbjudet att gissa |

Mekanik (förslag i plan, **verifiera på PC**): för in orsaken till `_analytics_death()`/`log_death()` utan att ändra kill-semantik — befintlig parameter om den finns, annars Game3D-variabel typ `_pending_death_cause`, satt före befintligt kill-anrop och nollställd efter `death`-raden.

Exempelrader (exempelvärden, UG-batteridöd):

```json
{"v":1,"t":1760611320,"iso":"2026-10-17T06:02:00Z","session":"s_exempel","event":"death","data":{"score":1200,"run_coins":45,"distance":812.5,"used_any_extra_life":false,"mode":"3d","records":{},"run_id":"s_exempel_r1","level":3,"floor_level":-1,"game_mode":"casual","cause":"battery_empty"}}
{"v":1,"t":1760611320,"iso":"2026-10-17T06:02:00Z","session":"s_exempel","event":"run_end","data":{"score":1200,"distance":812.5,"reason":"death","run_id":"s_exempel_r1","level":3,"floor_level":-1,"game_mode":"casual","cause":"battery_empty","coin_balance":345}}
```

`records` exakta innehåll/typ i exemplet är platshållare — **verifiera på PC**, kopiera befintlig payload oförändrad.

### 2.5 `coin_balance` (bank) — fält, inget eget event

Inget nytt eventnamn `coin_balance` införs (jfr audit gap #11: namnet saknas i dag; planen lägger det som fält). Källa: `SaveManager.get_total_coins()` (namn enl. audit, **verifiera på PC**), d.v.s. persistent `total_coins`/bank — inte `run_coins`, inte `coin_collected.run_total`. Fältet förekommer på `run_end` (§2.4), `upgrade_purchased` efter köp (§2.6) och `double_coins_claimed` efter kreditering (§2.7). Kritisk ordning: verifiera på PC att run-coins bankats före `run_end`-raden vid Game3D:4503; annars rapportera, ändra inte banklogik.

### 2.6 `upgrade_purchased`

Avfyras: exakt en gång per lyckat coin-köp, i `Game3D._on_upgrade_purchased(_id,_lvl):4571` efter att köpet gäller (callback körs bara vid lyckat köp — **verifiera på PC**). Misslyckat köp (råd saknas/avvisat i `try_purchase_upgrade()`) ger ingen rad. IAP-köp (`iap_purchase_*`) är separata och orörda.

| Param | Typ | Källa/regel |
|---|---|---|
| `upgrade_id` | String (befintlig id-typ **verifiera på PC**; är `_id` int i kod behålls den typen, konvertera inte tyst) | `_id` från callbacken |
| `upgrade_name` | String | Samma upgrade-definition som `try_purchase_upgrade()` använder; tabellens plats/namn **verifiera på PC** |
| `level` | int | `_lvl` från callbacken = nivå efter köp (tolkning **verifiera på PC** mot callback-semantik) |
| `cost` | int (coins) | Ur samma definition, för rätt nivå — om `cost` avser `_lvl` eller `_lvl - 1` avgörs av tabellen på PC. Kan namn/kostnad inte härledas i funktionen: logga inte eventet, stoppa och rapportera till Director (plan §4). Aldrig gissad kostnad |
| `coin_balance` | int | `get_total_coins()` efter köpet |

```json
{"v":1,"t":1760611400,"iso":"2026-10-17T06:03:20Z","session":"s_exempel","event":"upgrade_purchased","data":{"upgrade_id":"exempel_id","upgrade_name":"Exempelnamn","level":2,"cost":150,"coin_balance":195}}
```

Upgrade-id/namn/kostnad i exemplet är exempelvärden, inte verklig tabelldata.

### 2.7 `double_coins_claimed`

Avfyras: exakt en gång när dubblering faktiskt krediterats, i `Game3D._on_rewarded_coins_earned():4621` **efter** kreditering — inte vid DeathScreen-klick (`menu_action/reward_double_coins` är intent, audit #9) och inte av generisk `ad_rewarded_earned` ensam. Ingen rad om kreditering uteblir.

| Param | Typ | Källa/regel |
|---|---|---|
| `run_id` | String | `_last_run_id` (§2.3) — claim sker efter `run_end`. Tomt/bortfall om ingen run finns: utelämna fältet, hitta inte på id |
| `run_coins` | int | Krediterat run-coin-belopp enligt befintlig `mark_double_coins_claimed(run_coins, bank)`-semantik; exakt fält-/argumentbetydelse **verifiera på PC** och återanvänd |
| `coin_balance` | int | `get_total_coins()` efter kreditering |

```json
{"v":1,"t":1760611360,"iso":"2026-10-17T06:02:40Z","session":"s_exempel","event":"double_coins_claimed","data":{"run_id":"s_exempel_r1","run_coins":45,"coin_balance":390}}
```

### 2.8 `revive_used`

Avfyras: exakt en gång per faktisk återupplivning/fortsättning, på användningsplatsen — aldrig på DeathScreen-klick (`menu_action/reward_extra_life` = intent) och aldrig på ren annons-callback (`ad_rewarded_earned`). Befintlig `ad_continue {video_n}` i `_continue_after_rewarded()` behålls orörd; `revive_used` läggs bredvid.

| Väg | Plats | `source`-värde | Status |
|---|---|---|---|
| Rewarded continue | `Game3D._continue_after_rewarded():4698` | `"rewarded_continue"` | Plats belagd; `source`-strängen är förslag (plan) |
| Extra-life-powerup förbrukas | `Game3D._on_extra_life_used` (namn enl. audit) | `"extra_life_powerup"` | Funktions-/typnamn **verifiera på PC**; loggar inget i dag (audit #8) |
| Direkt-revive i release 0.2.15 (ingen video) | Platsen som faktiskt återupplivar; kandidat `_on_rewarded_life_earned` enl. Auditors QA-matris | `"instant_release"` (förslag) | Exakt namn/väg **verifiera på PC**. Krav: eventet fyrar även utan någon `ad_*`-rad |

| Param | Typ | Regel |
|---|---|---|
| `run_id` | String | `_current_run_id` om run lever (powerup), annars `_last_run_id`; utelämna om inget finns |
| `game_mode` | String | `"casual"`/`"hardcore"` samma källa som §2.3. Hardcore får ingen ny revive-väg — eventet fyrar helt enkelt aldrig där |
| `source` | String | Enligt tabellen ovan; nya värden bara efter PC-bevis på fler verkliga revive-vägar |
| `video_n` | — | Loggas **inte** här; finns kvar på befintlig `ad_continue`-rad. Lägg bara till om PC-kollen visar att det är trivielt och Director vill det |

```json
{"v":1,"t":1760611330,"iso":"2026-10-17T06:02:10Z","session":"s_exempel","event":"revive_used","data":{"run_id":"s_exempel_r1","game_mode":"casual","source":"instant_release"}}
```

## 3. D1/D7 lokalt ur NDJSON — exakt beräkning

### 3.1 Definitioner (låsta för denna spec)

- **Lokal dag:** kalenderdatum i enhetens lokala tidszon vid händelsen. Loggraden har bara UTC (`t`/`iso`), så lokal dag måste härledas som `local_date(t, enhetens_utc_offset_vid_t)`. Offset per rad är inte lagrad i dag — se kantregel nedan.
- **Installationsdag = dag 0:** lokalt datum för `first_open`-raden, korskontrollerat mot persisterade `install_unix` (samma ögonblick). Saknas `first_open` (logg rensad men save kvar): dag 0 = lokalt datum ur `install_unix` från SaveManager-save, inte ur äldsta jsonl.
- **Session-dag för spelare/enhet:** varje `session_start`-rad ger en sessionsdag (dess lokala datum). Flera sessioner samma lokala dag = en aktiv dag.
- **Återkomstsession dag N (N=1,7):** minst en `session_start` vars lokala datum är exakt dag 0 + N kalenderdagar. Exakt dag är default (audit §4, branschstandard); "senast dag N" används inte.
- **Cohort:** alla installationer med samma dag 0 (per enhet/installation lokalt; över spelare bara om filer samlas manuellt eller provider kopplas senare).

### 3.2 Formel

För cohort-datum `C` och `N ∈ {1, 7}`:

```text
cohort(C)        = antal installationer med dag 0 = C
returned_N(C)    = antal av dessa med >= 1 session_start på lokalt datum C + N
D_N(C)           = returned_N(C) / cohort(C)        (odefinierat om cohort(C) = 0)
```

Aggregerad D_N över flera cohort-dagar = `sum(returned_N) / sum(cohort)`, aldrig medel av procentsatser. En installation räknas högst en gång per (C, N) oavsett sessionsantal. Beräkningspipeline lokalt: läs alla `session_*.jsonl` + `index.json` per enhet → ta `first_open`/`install_unix` → bygg mängden sessionsdagar per installation → tillämpa formeln. Verktyg/script för detta är utanför denna spec (ingen kod här).

Kantregler:

| Fall | Regel |
|---|---|
| Flera sessioner samma dag | Räknas som en aktiv dag (§3.1). Extra `session_start` samma dag ändrar varken cohort eller return. |
| Omstart samma dag | Ny `session`, ingen ny `first_open` (save kvar), ingen ny cohort. |
| `first_open` saknas men `install_unix > 0` i save | Dag 0 ur `install_unix` (§3.1); jsonl-rensning flyttar aldrig cohort. |
| Save/user-dir rensad eller avinstallation | Ny `install_unix` + ny `first_open` = ny installation/cohort. Känd lokal begränsning (audit §4): samma människa kan se ut som ny spelare. |
| Ominstallation med bevarad save (om plattformen bevarar den) | `install_unix != 0` → ingen ny `first_open`, samma cohort. "Reinstall = ny cohort endast om save är borta." |
| Tidszonsbyte/resa efter installation | Dag 0 låses till det lokala datumet då `first_open` skedde. Senare dagar räknas i enhetens då aktuella lokala datum ur `t` + offset vid respektive rad. Eftersom offset inte lagras per rad blir historisk omräkning på annan enhet oprecis runt resor/DST — acceptera per-enhetsberäkning samma enhet, flagga resfall som osäkra. Att lägga offset-fält på nya rader är **inte** i denna spec; kräv Directors beslut om det önskas |
| Midnattsgräns | Session som passerar midnatt tillhör startdagens datum för återkomst (regeln nycklar på `session_start`, inte aktivitet efter midnatt). En session startad 23:59 dag +1 räknas som återkomst dag +1 även om den slutar dag +2. |
| Clock-skew/bakställd klocka | `t` är enhetens klocka. Bakställning kan lägga session på fel lokalt datum; ingen korrektion i denna spec. Avvikande `t` (före `install_unix`, uppenbart framtida) flaggas vid analys, räknas inte tyst om. |
| Cohort-dag ännu inte mogen | D1 för cohort `C` får bara rapporteras när `C+1` är helt passerad lokalt; D7 analogt. Omogen cohort exkluderas, räknas inte som 0. |

### 3.3 Räkneexempel — EXEMPELDATA (3 fiktiva spelare, påhittade, inte verklig data)

**Exempeldata (fiktivt):** Alla dagar är lokala datum i oktober 2026.

| Fiktiv spelare | Dag 0 (`first_open`) | Sessionsdagar (lokala) | Dag +1 aktiv? | Dag +7 aktiv? |
|---|---|---|---|---|
| Exempel-A | 2026-10-05 | 05, 06, 06 (två sessioner), 12 | Ja (06) | Ja (12) |
| Exempel-B | 2026-10-05 | 05, 07 | Nej (07 är dag +2) | Nej |
| Exempel-C | 2026-10-05 | 05, 06 | Ja (06) | Nej |

Beräkning för cohort `C = 2026-10-05`:

```text
cohort(C)     = 3
returned_1(C) = 2   (Exempel-A 10-06, Exempel-C 10-06; A:s dubbla 06-sessioner räknas en gång; B:s 10-07 är dag +2)
D1(C)         = 2 / 3 = 0,667 (66,7 %)
returned_7(C) = 1   (Exempel-A 10-12)
D7(C)         = 1 / 3 = 0,333 (33,3 %)
```

Detta exempel är enbart en formelillustration med exempeldata; det säger ingenting om verkliga spelare.

### 3.4 Vad som INTE går utan provider — och Play Console som komplement

Kan inte lösas med lokal NDJSON, oavsett hur exakt specen är (audit §4):

| Omöjligt lokalt | Varför |
|---|---|
| Cohort-andelar över spelarkåren automatiskt | Filerna lämnar aldrig enheten; ingen `set_provider()` anropas, ingen uppladdning. D1/D7 över spelare kräver manuell filinsamling (bara test-enheter) eller framtida provider mot befintlig `set_provider()`-hook (**verifiera på PC** att hooken är orörd) |
| Persistent spelar-/installations-id över enheter, cross-device | Session-id är per process; installationsdatum överlever inte save-rensning/avinstallation; inget konto/backend |
| Avinstallationsspårning / sann nyinstallation vs. rensad save | Lokal logg och save försvinner tillsammans; båda fallen ser identiska ut (ny cohort) |
| Aggregerade dashboards, plattforms-/versionsjämförelser, A/B | Kräver id + insamling centralt |
| Exakt historisk tidszonsrekonstruktion | Offset per rad lagras inte (§3.2) |

Play Console kompletterar (ersätter inte eventen): publicerad apps egna retention-/användarrapporter och acquisition (installationer per kanal/land) ger en oberoende dag-1-kontroll och installationsvolymer som lokala filer aldrig ser. Konsolen kan däremot inte kopplas till våra events (level, floor, dödsorsak, revive, upgrades per run) och har egna definitioner/aggregeringsfönster — avvikelser mot lokalt räknad D1/D7 på test-enheter är förväntade och ska rapporteras, inte "rättas" genom att blanda definitionerna. Beslut om provider och om Play Console-siffror tas före Production av Director; denna spec väljer ingen provider.

## 4. Testplan — `start_qa.bat` + jsonl (ingen Jimmy-playtest)

Princip (audit §3 + plan): bevis = rad i rätt `session_*.jsonl` med väntade fält; screenshot är stöd, aldrig bevis. QA-flaggor nedan är befintliga enligt audit (`--qa`, `--screenshots`, `--qa-seconds=N`, `--qa-hud-demo`, `--selftest-hit`); auto-klick i DeathScreen/butik saknas i dag — scenarion som kräver det markeras overifierade, inte godkända. Exakt user-dir-sökväg på PC, QA-flaggsstöd och mock-beteende: **verifiera på PC**.

### 4.1 Scenarion per event

| # | Scenario (`start_qa.bat`-väg) | Förväntade jsonl-rader (i ordning) | Godkänt när |
|---|---|---|---|
| T1 | Första start med rensad user-dir (bara test-enhet), därefter omedelbar andra process-start, user-dir kvar | Start 1: `session_start` → `first_open {install_unix>0, install_date}` → senare `session_end`. Start 2: `session_start`, **ingen** `first_open` | `first_open` exakt 1 gång totalt; `install_unix` i SaveManager-save oförändrad mellan starter; `install_date` härledbar ur `install_unix` |
| T2 | Vanlig QA-run: `start_qa.bat --qa-seconds=90` (Casual god-mode) | `session_start`, `first_open` bara om T1-färsk enhet, `run_start {mode:"3d", game_mode:"casual", run_id}`, ev. `level_reached`, `drop_off`/`session_end {duration_sec, runs_this_session}` vid auto-quit | `run_start.run_id` icke-tom; saknad `session_end` vid QA-quit rapporteras som bugg (audit §3), inte godkänt |
| T3 | Twångsdöd hinder: `--selftest-hit` **utan** `--qa` (QA god dör inte) | `run_start` … `death {cause:"obstacle", run_id}` + `run_end {cause:"obstacle", run_id, level, floor_level, game_mode:"casual", coin_balance}` | Samma `run_id` på `run_start`/`death`/`run_end`; nästa run får nytt id; `SELFTEST_HIT_OK` i konsol som stöd |
| T4 | Batteridöd: icke-god debug-körning tills banken töms (**verifiera på PC** exakt väg; QA god returnerar före `kill()` vid Game3D:4842 och räcker inte) | `battery_empty {score, distance}` … `death`/`run_end` med `cause:"battery_empty"`, full fältuppsättning som T3 | Två olika `cause` i materialet (T3 vs T4); ingen död ger `"obstacle"` utan hinderbevis; okänd/testad felväg ger `"unknown"`, aldrig tyst `"obstacle"` |
| T5 | Fältkomplett död (återanvänd T3/T4) | Som ovan | `coin_balance` på `run_end` == `bank` på DeathScreen-show `menu_action`-raden i samma session; `floor_level` stämmer med känd QA-våning; olika `floor_level` vid UG-scenario bara om befintlig QA-väg dit finns, annars kodgranskning + overifierad-not |
| T6 | `upgrade_purchased` | Ingen auto-väg till butiksköp i QA i dag (audit #10/§3) — befintlig debug-väg om PC-koll hittar en, annars kodgranskning | Om köp kan triggas: exakt en rad per lyckat köp med korrekt `upgrade_name/level/cost` mot tabellen och `coin_balance` = bank efter köp; misslyckat köp = ingen rad. Annars rapporteras raden som overifierad — frånvaro förklaras, godkänns inte |
| T7 | `double_coins_claimed` via DeathScreen + mock-ads (AdManager mock på PC, audit §3) | `menu_action/reward_double_coins` (intent) … `double_coins_claimed {run_id = avslutade runets id, run_coins, coin_balance efter kreditering}` | Eget claim-event finns; intent-klick eller `ad_rewarded_earned` ensamt är inte godkänt; belopp/bank stämmer mot DeathScreen-siffror |
| T8 | `revive_used` rewarded continue via DeathScreen + mock | `ad_rewarded_earned` … `ad_continue {video_n:1}` (behålls) + `revive_used {source:"rewarded_continue", game_mode:"casual"}` och ny `run_start` med **nytt** `run_id` för fortsatta runet | `revive_used` på användningsplatsen, exakt en gång; Hardcore: eventet frånvarande och ingen ny revive-väg (kodgranskning, `start_qa.bat` är Casual-låst) |
| T9 | `revive_used` direkt-revive release-väg (0.2.15-beteende, ingen video) | `revive_used {source:"instant_release", game_mode:"casual"}` **utan** föregående `ad_rewarded_earned` för reviven | Eventet fyrar även i release-flödet; DeathScreen-klick ensamt (`menu_action/reward_extra_life`) räcker aldrig som bevis |
| T10 | Extra-life-powerup förbrukas (t.ex. `--qa-hud-demo` för pickup + dödsväg, exakt automation **verifiera på PC**) | `powerup_used {type_name:"extra_life"}` (befintligt) vid pickup … vid död: `revive_used {source:"extra_life_powerup"}` i stället för slutgiltig död, nästa `death.used_any_extra_life` konsekvent | Exakt en `revive_used` per förbrukad extra-life; kan förbrukningen inte automatiseras i QA markeras den overifierad med kodgranskning, inte godkänd |

### 4.2 Kantfall

| # | Kantfall | Upplägg | Förväntat |
|---|---|---|---|
| K1 | Omstart samma dag | T1 start 2 + ytterligare start samma lokala dag | Ingen andra `first_open`; ingen ny cohort (analysnivå §3); sessionsdagar = 1 aktiv dag |
| K2 | Datumväxling vid midnatt | Test-enhet: sätt/simulera start före midnatt och nästa process-start efter midnatt lokal tid (metod **verifiera på PC** — OS-klocka på test-enhet, aldrig ändrad systemtid på Jimmy-dator utan godkännande) | Start 2 räknas som sessionsdag dag +1 men ger **ingen** `first_open`; dag 0 oförändrad; analys: återkomst dag +1 sann för denna installation |
| K3 | Rensad/avinstallerad save | Radera hela user-dir/save på test-enhet, starta om | Ny `install_unix` (senare än gamla), exakt en ny `first_open`; tolkas som ny installation/cohort (§3.2) — förväntat beteende, inte bugg |
| K4 | Logg rensad, save kvar | Radera bara `user://analytics/*.jsonl` på test-enhet, starta om | **Ingen** `first_open` (save styr); ny sessionsfil skapas; cohort-dag ur `install_unix` bevarad |
| K5 | Retention-flagga av → på | Flagga av vid allra första start, sedan på och omstart (**verifiera på PC** flaggans namn/plats) | Av: inga nya events/fält, ingen konsumtion; på: `first_open` fyrar då och `install_unix` = aktiveringstillfället (planens medvetna val) |
| K6 | Dödsorsaker & lägen, matris | T3 (`obstacle`, Casual), T4 (`battery_empty`, Casual), Hardcore-död kodgranskning/`game_mode`-källa | `cause` varierar korrekt; Hardcore `run_end.game_mode:"hardcore"` markeras overifierad i QA om ingen hardcore-QA-väg finns (`start_qa.bat` Casual-låst, audit §3) — ingen Jimmy-playtest som ersättning |
| K7 | Quit-to-menu mitt i run | Om befintlig QA/debug-väg finns, annars kodgranskning (**verifiera på PC**) | Inget påhittat `run_end`; befintlig quit-rad bär `run_id` bara om trivielt; internt aktuellt id rensat så nästa `run_start` får fräscht id och post-run-claims inte pekar på levande run |
| K8 | Regression hela paketet | `start_qa.bat --qa-seconds=90` + screenshots som förut | Samma spelbeteende/screenshot-serie som före ändringen; gamla events/fält orörda; skillnad endast additiva rader/fält i jsonl. Avvikelse i floors/hinder/coins/power-ups/lägen/robot/audio = stopp och rapport, utanför denna specs mandat att fixa |

### 4.3 Rapportformat för QA (per körning)

Session-id, jsonl-filnamn, och för varje T/K-rad: eventnamn + nyckelfält citerade (minst `run_id`-par, `cause`, `coin_balance`, `first_open`-räkning). PNG-nummer bara som stödreferens. Varje overifierad rad (T6/T10/Hardcore/K7 vid saknad automation) listas explicit med orsak — tyst utelämnande är underkänt.

## 5. Avgränsning

Additiva events/fält bakom retention-flagga (plan §Rollback): av flagga = dagens loggform, `install_unix` blir kvar ofarligt. Hård rollback = reverta `AnalyticsManager.gd`, `SaveManager.gd`, `Game3D.gd` (plan). Inget i denna spec ändrar spelbeteende, balans (coin-drain/bank), annonsflöden eller revive-regler — den observerar dem bara. START_PROMPT för implementation finns i `retention_events_plan.md`; denna spec är dess schema- och testunderlag, inte en andra prompt.
