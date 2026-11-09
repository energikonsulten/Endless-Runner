# UG-kontrastfix — diff-plan (ingen kod ändrad)

Datum: 2026-10-17. Status: egen fas efter Open testing. **Blockerar inte 0.2.15.**
Källa: `docs/drafts/store_graphics_review.md` §4b — robot mörk/svart mot mörkt magenta-brunt UG-golv i `store/phase59/05_underground.png`; bara svag rim syns. Behåll magenta i väggar/kanter.

Namn nedan är bara de som nämns i `12_full_audit.md`, `13_professional_flow.md`, `17_qa_godmode.md`. Allt annat: **verifiera på PC**.

## Val: primär + optional

| # | Förslag (Art) | Beslut | Motivering |
|---|---|---|---|
| 2 | Mörk skuggblob under robot | **PRIMÄR** | Minsta säkra diff: ingen shader, ingen ändring i robotens material/fysik eller golv. En mörk, mjuk disk under fötterna ger silhuett/grounding mot ljust-mättat golv, nästan noll mobilkostnad. |
| 1 | Cyan rim-light på robot i UG | **OPTIONAL steg 2** — bara om Art underkänner blob på QA-bild | Starkast silhuettlyft, men kräver duplicerat material/shadergrepp på roboten (verifiera på PC) och risk för läckage till meny/andra golv. Görs aldrig genom att mutera delat originalmaterial. |
| 3 | Desaturerad magenta lokalt under robot | **EJ i första diffen** (fallback) | Rör golvets material/segment — störst risk för pop vid portal, fel segment och påverkan utanför UG. Om den ändå behövs: lokal transparent yta som följer roboten, inte omfärgning av golvmaterialet (utformning: verifiera på PC). |

## Filer / funktioner som rörs

| Fil | Ändring (minsta diff) | Säkerhet |
|---|---|---|
| `Player3D.gd` (sökväg: verifiera på PC) | Ny blob-nod under roboten: mörk radial disk, `visible = false` default. Följer robotens fotposition i befintlig rörelse; ingen ändring i `change_lane`, `jump`, `roll`, `enter_underground`/`exit_underground`, `floor_level`, kollision eller fysik. Nodtyp/material för blob: verifiera på PC. | Endast visuell nod |
| `Game3D.gd` (sökväg: verifiera på PC) | Sätt blob `visible` i befintliga `_update_underground_env` (nämnd i `13_…`: driver fog/ambient per golv) — samma ställe som redan växlar UG-miljö. Alternativ krok `enter_underground`/`exit_underground` om `_update_underground_env` inte lämpar sig: verifiera på PC. | Återanvänder UG-krok |
| Robot-mesh/material/shader | **Rörs inte** i primärdiffen. Optional rim: materialägare, meshnoder och ev. shader för roboten är ej namngivna i lästa docs — verifiera på PC. | Ingen delad materialmutation |
| `start_qa.bat`, `ScreenshotCapture` | **Rörs inte.** Används bara för QA (se nedan). Ev. tvångsväg till UG i QA: verifiera på PC. | — |
| Golv/road, `Obstacle3D`, coins, power-ups, `AudioManager`, MainMenu | **Rörs inte.** | — |

Inga nya system, autoloads eller assets krävs för primärdiffen (enkel disk-geometri + transparent mörkt material skapas i kod eller scen: verifiera på PC vilket som stämmer med `Player3D`-scenens befintliga struktur).

## Bara i UG — gating

- Blob synlig **endast** när spelet är i Underground (`floor_level = -1` / `floor_y_underground = -2.8` enligt `12_…`; exakt tillståndsuttryck: verifiera på PC).
- På vid UG-inträde, av vid utträde — växla i samma ögonblick som `_update_underground_env` byter miljö, så blob och fog/ambient aldrig är osynkade.
- Street / Truck (train-top) / Sky: `visible = false`, exakt som i dag. Menyroboten påverkas inte (blob hör till spelarinstansen i Game3D, inte menyn: verifiera på PC att `Player3D` inte delas med MainMenu).
- Orört: golvlogik, LOW/HIGH/FULL, coins, power-ups, Casual/Hardcore, robotfysik/animation, audio.

## QA (Art bedömer)

1. Före-bild: kör `start_qa.bat` (`--qa --screenshots --qa-seconds=…`, `ScreenshotCapture`, `qa_god`) och spara UG-bild före ändring; befintlig `05_underground.png` duger som före-referens.
2. Efter-bild: samma QA-väg, UG-bild med blob aktiv. Tvångsväg till UG i QA om 90 s ej når UG (känt problem i `17_…`): verifiera på PC — hitta/återanvänd befintlig QA-krok, bygg ingen ny utan beslut.
3. Art bedömer paret före/efter, inkl. nedskalning till 160 px (Arts metod i review): robotens silhuett ska läsas direkt mot golvet.
4. Motkontroll i samma pass: Street/Truck/Sky utan blob, portal in/ut utan blink/pop, menyn oförändrad.
5. Godkänd efter-bild → ny `05_underground.png` till butiken tas först därefter.

## Risker

| Risk | Åtgärd |
|---|---|
| Blob/rim läcker till Street/Truck/Sky eller meny | Default `visible = false`; sätts bara i UG-grenen; motkontroll-QA ovan |
| Portalövergång poppar (blob/miljö osynk) | Växla i `_update_underground_env`/samma krok som miljön |
| Delat robotmaterial (meny + spel) vid optional rim | Muterar aldrig originalet; duplicera per instans i UG, återställ vid exit — verifiera på PC |
| Mobilprestanda | Primär: en transparent disk, försumbar. Rim-shader optional: mät FPS på enhet före beslut |
| Blob följer fel vid hopp/rull/floor-byte | Fäst vid fot-/golvhöjd, inte kroppshöjd; kontroll i QA-bild vid hopp (beteende: verifiera på PC) |
| Blob döljer DROPZONE/ hinder-markering på golvet | Håll disken liten/mjuk och svagare än hinderfärgerna (LOW röd/HIGH orange/FULL magenta); Art bedömer |

## START_PROMPT (redo för Jeff, senare fas)

```text
START_PROMPT — UG robotkontrast, skuggblob (en fas, ingen annan ändring)

Läs docs/drafts/ug_contrast_fix_plan.md först. Bryt inte floors, LOW/HIGH/FULL,
coins, power-ups, Casual/Hardcore, robotfysik eller audio. Utgå från
_update_underground_env / enter_underground / exit_underground — verifiera
exakta signaturer och sökvägar i koden innan du rör något.

1. Lägg en mörk, mjuk skuggblob (liten radial disk) under roboten i Player3D.
   visible = false default. Ingen fysik/kollision/animation ändras.
2. Slå på blobben endast i Underground via befintlig UG-miljökrok
   (_update_underground_env) eller enter/exit_underground. Av direkt vid exit.
3. Rör inte robotens material/shader, golv, Obstacle3D, MainMenu eller audio.
   Ingen cyan rim-light och ingen golvtint i denna fas.
4. Normal Play utan --qa: blob bara i UG; Street/Truck/Sky och meny oförändrade.
5. QA: start_qa.bat + ScreenshotCapture i UG (qa_god). Spara före/efter-par.
   Kontrollbilder Street + Sky utan blob och portal in/ut utan pop.
6. Rapportera session-id, ändrade filer och sökvägar till UG-bilderna.
   Stanna — Art bedömer bilderna innan ev. rim-light-steg.
```
