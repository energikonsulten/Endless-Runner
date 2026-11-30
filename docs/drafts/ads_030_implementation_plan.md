# AdMob 0.3.0 — implementeringsplan (INGEN spelkod ändrad ännu)

Status: plan, redo för Grok Build i 0.3.0. Bygger på `ads_admob_design.md` (godkänd).
Projekt: Godot 4.7 (exakt patch ej bekräftad på box), Android arm64, `com.jimpa.endlessrunner`.
Plugin: poingstudios `godot-admob-plugin` **v5.1.0**. Ingen banner. `AdManager.use_mock` kvar som kill-switch.

> **BLOCKERANDE BESLUT FÖRE IMPLEMENTATION (Privacy-gate):** `ad_revenue` loggas **endast lokalt** till `user://ads_revenue.log` som default. Den får **inte** skickas off-device via `AnalyticsManager` förrän (1) Auditors inventering visar vart `AnalyticsManager` faktiskt skickar data **och** (2) Privacy godkänt Data safety-raderna för det. Ingen implementation av off-device-loggning innan båda är klara.

## 0. Tre överifierade punkter — status

| # | Punkt | Status | Källa |
|---|---|---|---|
| a | Google test-app-ID | **Löst (dok):** `ca-app-pub-3940256099942544~3347511713`. Test-units: rewarded `…/5224354917`, interstitial `…/1033173712` | https://developers.google.com/admob/android/test-ads , https://developers.google.com/admob/android/quick-start |
| b | Paid-event i v5.1.0 | **Löst (dok):** ingen signal — callback-property `on_ad_paid: Callable(AdValue)` på `RewardedAd`/`InterstitialAd` (C# `OnAdPaid`). Sätt direkt efter load, före `show()`. `AdValue`: `value_micros:int`, `currency_code:String`, `precision:PrecisionType{UNKNOWN,ESTIMATED,PUBLISHER_PROVIDED,PRECISE}`, `response_info` | https://poingstudios.github.io/godot-admob-plugin/5.1/advanced_topics/impression_level_ad_revenue/ , https://poingstudios.github.io/godot-admob-plugin/5.1/reference/classes/RewardedAd/ |
| c | Medföljande SDK | **Löst (dok):** Android Next-Gen `ads-mobile-sdk:1.4.0` (ej legacy `play-services-ads`), UMP Android `com.google.android.ump:user-messaging-platform:4.0.0` (transitiv via ads-mobile-sdk 1.4.0 enligt dess POM — inte 3.1.0; lås explicit, se §8), compileSdk 35, min Godot 4.4+ testat t.o.m. 4.7.2 | https://github.com/poingstudios/godot-admob-plugin/releases/tag/v5.1.0 , https://poingstudios.github.io/godot-admob-plugin/5.1/ |

Kräver AdMob-konsol: slå på impression-level ad revenue, annars `value_micros=0/UNKNOWN`.

**Kvar att verifiera på PC (Godot, före kod):**
- [ ] Exakt Godot-patch (4.7.x) → matcha `android-template-v4.7.x.zip` för v5.1.0.
- [ ] Plugin installeras/aktiveras, `Project → Tools → AdMob Manager → Android → Download & Install` ger binärer i `addons/admob/android/bin/`.
- [ ] Runtime: klasserna `MobileAds, RewardedAdLoader, InterstitialAdLoader, UserMessagingPlatform, ConsentInformation` finns; `on_ad_paid` fyrar på test-annons.
- [ ] Befintliga namn i vår kod: `AdManager` (autoload + `use_mock`), `AnalyticsManager.log_event(...)`-signatur, `GameMode`-API för Hardcore, revive-funktion i `Game3D`, run-pickups/add i `SaveManager`, game-over-flöde i `DeathScreen`. Allt nedan är vår API-design tills detta är kollat.
- [ ] Pluginets ProjectSettings-nyckel för App ID (docs: Admob → General → Android → App Id) och merged manifest efter Gradle-export.

## 1. Vår API (AdManager) — skild från plugin-API

Plugin-API (verifierad, rörs ej): `MobileAds.initialize()`, `RewardedAdLoader.new().load(unit, AdRequest.new(), RewardedAdLoadCallback)`, `InterstitialAdLoader…(InterstitialAdLoadCallback)`, `FullScreenContentCallback{on_ad_showed_full_screen_content, on_ad_dismissed_full_screen_content, on_ad_failed_to_show_full_screen_content, on_ad_impression}`, `OnUserEarnedRewardListener.on_user_earned_reward`, `ad.on_ad_paid`, `ad.destroy()`, UMP nedan.

Vår API (skrivs i 0.3.0, GDScript):

```gdscript
# AdManager (utökad autoload, use_mock kvar)
signal rewarded_finished(placement: StringName, granted: bool)
signal interstitial_finished(shown: bool)
signal fullscreen_started(format: StringName)   # Game3D: pausa + AudioManager mute
signal fullscreen_finished(format: StringName)  # återställ
signal ads_ready_changed()

const PLACEMENT_CONTINUE := &"continue"
const PLACEMENT_DOUBLE   := &"double_coins"
const IV_EVERY_N_RUNS := 3
const IV_MIN_GAP_S := 180

@export var use_mock := true  # true = dagens beteende, inga plugin-anrop alls
@export var ads_revenue_offdevice_enabled := false  # BLOCKERAD: sätts true först efter Privacy-gate (§4)

func is_ads_ready() -> bool            # consent OK + init klar + ej use_mock
func is_rewarded_ready(placement: StringName) -> bool
func show_rewarded(placement: StringName) -> void   # async, svar via rewarded_finished
func on_run_finished(run_id: int) -> void           # exakt 1×/run, persisterar räknare
func maybe_show_interstitial() -> bool # true = visas, svar via interstitial_finished; false = kör vidare direkt
func is_privacy_options_required() -> bool
func show_privacy_options() -> void
func reset_consent_for_qa() -> void    # endast debug/--qa: ConsentInformation.reset()
```

Persistens: `user://ads_state.cfg` (AdManager äger den, ingen SaveManager-schemaändring):
`total_runs_ever`, `runs_since_interstitial`, `last_fullscreen_unix` (UTC-sekunder), `double_claimed_run_id`.

Regler (hårda):
- Rewarded `continue`: blockerad om Hardcore (`GameMode`-koll i både UI och `show_rewarded`, försvar på djupet) → `rewarded_finished(continue,false)`. Belöning bara vid `on_user_earned_reward`; dismissed/failed utan reward → `false`. Max 1 continue/run (befintligt revive-flöde äger det).
- Rewarded `double_coins`: max 1/run (`double_claimed_run_id == run_id` → avvisa). Vid granted: anroparen krediterar exakt run-pickups en gång (se §2).
- Interstitial: visas **endast om alla tre**: `runs_since_interstitial >= 3` **OCH** `now - last_fullscreen_unix >= 180` **OCH** `total_runs_ever > 1` (aldrig första run någonsin). `last_fullscreen_unix` sätts vid `on_ad_showed…` för **båda** formaten → rewarded räknas in i 180 s. Vid visad interstitial: `runs_since_interstitial = 0`. Ej laddad/villkor saknas → returnera `false` direkt, blockera aldrig scenbyte.
- Förladda rewarded+interstitial efter init och efter varje dismiss. `destroy()` gamla objekt före ny load. Timeout/ej laddad → dölj knappar, ingen spinner.

## 2. Fil-för-fil diff-plan

| Fil | Ändring |
|---|---|
| `addons/admob/` (ny) | Plugin v5.1.0, aktivera i Project Settings → Plugins. Ingen handredigering. |
| `project.godot` | Aktivera plugin; AdMob Android Enabled + App ID (test-ID i QA-export, riktigt via release-config, §3). Inga riktiga ad-unit-ID:n här. |
| `export_presets.cfg` (Android) | `Use Gradle Build = on`, arm64-v8a. Permissions §5. Riktiga unit-ID:n injiceras vid release-export (§3), committas ej. |
| `autoload/AdManager.gd` | Huvuddiff: state-maskin `mock → consent → init → preload → ready`, plugin-wrappers, räknare/persistens, `on_ad_paid`-loggning **endast lokalt** (§4). Analytics-anrop endast bakom `ads_revenue_offdevice_enabled=false` (default av; utelämnas tills Privacy-gate passerat). `use_mock=true` → returnera tidigt, identiskt med i dag (mock-grant för rewarded behålls för QA utan ads). |
| `autoload/AnalyticsManager.gd` | **Ingen `ad_revenue`-ändring i default.** Ingen off-device-sändning förrän Privacy-gate (§4) passerat; därefter ev. tunn wrapper bakom flaggan. Ingen Firebase-kod nu. |
| DeathScreen (game over) | Continue-knapp: synlig bara om Casual **och** `is_rewarded_ready(continue)`; tryck → `show_rewarded(continue)`; på `rewarded_finished(…,true)` → befintlig revive i `Game3D` (funktionsnamn verifieras på PC). Hardcore: dold som i dag. Vid game over: `AdManager.on_run_finished(run_id)` en gång. |
| Run-summary (i DeathScreen/Game3D, verifiera var) | "2×"-knapp: synlig bara i Casual och om `is_rewarded_ready(double_coins)` och ej claimed; vid granted → kreditera run-pickups ×1 extra via befintlig SaveManager-väg (dubblering = lägg till samma mängd en gång till, aldrig multiplikation av banken i efterhand). |
| `Game3D.gd` | Retry/Meny: `if AdManager.maybe_show_interstitial(): await AdManager.interstitial_finished` → byt scen. Koppla `fullscreen_started/finished` → `get_tree().paused` + AudioManager mute/unmute. Inga ändringar i floors/LOW/HIGH/FULL/coins-läge. |
| `MainMenu.gd` / Settings | "Privacy options"-knapp synlig bara om `is_privacy_options_required()` → `show_privacy_options()`. I övrigt inga ads i meny. |
| `GameMode`, `SaveManager` | Ingen ändring (endast läs/befintliga anrop). Verifiera namn på PC. |
| AndroidManifest/Gradle (genererade) | Ingen handredigering: Install Android Build Template + pluginets EditorExportPlugin skriver `APPLICATION_ID`-meta-data och slår ihop permissions. Verifiera merged manifest i export. |

## 3. Consent (UMP) → init → första request

Plugin-UMP (v5.1, annan API än Googles `loadAndShowConsentFormIfRequired` — använd pluginets):
`UserMessagingPlatform.consent_information.update(ConsentRequestParameters, ok, err)` → om `get_is_consent_form_available()` och `get_consent_status() == ConsentStatus.REQUIRED`: `UserMessagingPlatform.load_consent_form(ok, err)` → `ConsentForm.show(dismissed)` → efter dismissed: om `get_consent_status() == ConsentStatus.OBTAINED` (eller NOT_REQUIRED) → `MobileAds.initialize()` → första preload. Ingen ad-request före detta. `OBTAINED` = information insamlad (även nekad → non-personalized), inte "ja till personaliserat".
Googles motsvarighet `canRequestAds()` finns ej i plugin-API:t ovan — **PC-verifiera**; använd status-kollen tills dess.
Källor: https://poingstudios.github.io/godot-admob-plugin/5.1/reference/classes/ConsentInformation/ , https://poingstudios.github.io/godot-admob-plugin/5.1/reference/classes/UserMessagingPlatform/ , https://developers.google.com/admob/android/privacy

- Varje start: kör `update()` igen (TC-sträng kan gå ut efter 13 mån).
- Debug/--qa: `ConsentDebugSettings` (`debug_geography`, `test_device_hashed_ids`) för EEA-tvingande. Återkallelse: Settings → Privacy options (`get_privacy_options_requirement_status() == REQUIRED` → `show_privacy_options_form(...)`); QA-reset: `consent_information.reset()` endast debug.
- ID-regel: test-unit-ID:n (Googles publika, §0a) bara om `OS.is_debug_build()` eller `--qa` i `OS.get_cmdline_user_args()`. Riktiga unit-ID:n läses från ProjectSettings satta av release-export-config/miljö på bygg-PC:n (gitignore:ad injektionsfil), **aldrig hårdkodade i repo**. Saknas i release → ads av (fail-safe), spelet kör normalt.
- Test-app-ID bara i QA-exportens App ID-fält; release använder eget App ID från AdMob-konsolen via samma config-väg.

## 4. Intäktsloggning — BLOCKERANDE Privacy-gate

**Default (0.3.0): endast lokal logg.** `ad_revenue` får **inte** skickas off-device via `AnalyticsManager` förrän (1) Auditors inventering (pågår) visar vart `AnalyticsManager` faktiskt skickar data **och** (2) Privacy godkänt Data safety-raderna för det. Detta är ett blockerande beslut före implementation, ingen detalj.

Vid load: `ad.on_ad_paid = func(v: AdValue): _on_ad_paid(format, placement, ad_unit, v)` (före `show()`).

```gdscript
# AdManager._on_ad_paid → ENDAST lokal JSONL-rad till user://ads_revenue.log (append):
# {"t":<unix>,"format":"rewarded","placement":"continue","value_micros":5000,"currency":"USD","precision":"ESTIMATED","ad_unit":"…"}
if ads_revenue_offdevice_enabled:  # default false; true först efter Privacy-gate ovan
    AnalyticsManager.log_event("ad_revenue", {
      "value_micros": v.value_micros, "currency": v.currency_code,
      "precision": str(v.precision), "format": format, "placement": placement, "ad_unit": ad_unit})
```
Logga lokalt omedelbart i callbacken (tappa inga events). Ingen känslig data, ingen device-ID.

Firebase-option (senare, ej i 0.3.0-koden, omfattas av samma off-device-spärr): event `ad_impression` med `ad_platform="admob"`, `ad_format`, `ad_unit_name`, `value = value_micros/1e6`, `currency`. **Dubbellogg-varning:** är AdMob länkat till Firebase loggar Firebase SDK `ad_impression` automatiskt — logga då **inte** manuellt. Källa: https://firebase.google.com/docs/analytics/measure-ad-revenue , https://developers.google.com/admob/android/impression-level-ad-revenue

## 5. Permissions + AAB

**Rättat 2026-11-30 (Auditor):** SDK:n mergar behörigheterna så fort pluginet är aktiverat, oavsett `use_mock`. Varje export med pluginet får alltså AD_ID → Data safety/"Contains ads"/Advertising ID måste vara uppdaterade före varje sådan export. Behörigheter: `INTERNET`, `ACCESS_NETWORK_STATE`, `com.google.android.gms.permission.AD_ID` (mergeas av SDK för targetSdk 33+; Play Console "Advertising ID" = Ja). Källa: https://developers.google.com/admob/android/quick-start
AAB: **uppskattning** +1–4 MB download size (Next-Gen SDK + UMP + play-services, efter R8) — ej mätt. Mät `bundletool get-size total` före/efter på PC. Play Data safety + "Contains ads" uppdateras av Privacy-bot före release, ej i denna fas.

## 6. START_PROMPT (klistra in hos Jeff när 0.3.0 startar)

```text
START_PROMPT — Cyber Runner 0.3.0 AdMob (EN fas, Godot 4.7, Android arm64)
Läs först docs/drafts/ads_030_implementation_plan.md. Ändra inget utanför listan. Bryt inte floors, underground, LOW/HIGH/FULL, coins, power-ups, Casual/Hardcore, robot eller audio.
1. PRIVACY-GATE (blockerande): bekräfta att Auditors inventering av AnalyticsManager är klar OCH att Privacy godkänt Data safety för off-device ad_revenue. Om inte: implementera endast lokal logg till user://ads_revenue.log, lämna ads_revenue_offdevice_enabled=false och skicka inget via AnalyticsManager.
2. Verifiera på PC: exakt Godot 4.7.x, befintliga AdManager/AnalyticsManager/GameMode/DeathScreen/Game3D/SaveManager-signaturer. Installera poingstudios godot-admob-plugin v5.1.0 (addons/admob) ENDAST från de verifierade zipparna i plan §8 (kontrollera sha256 före uppackning), Install Android Build Template, Gradle Build på. OBLIGATORISKT: från android-template-v4.7.2.zip kopieras BARA `ads/` och `package.gd` till addons/admob/android/bin/ — inga mediation-mappar, ingen nedladdning via AdMob Manager. Rapportera avvikelser innan kod.
3. OBLIGATORISKT (regel 9): lägg Gradle-constraints i android/build/build.gradle enligt plan §8: protobuf-javalite >=3.25.5, okio och okio-jvm >=3.4.0, user-messaging-platform 4.0.0 (explicit lås). Kör `gradle dependencies` och bekräfta att versionerna slår igenom.
4. OBLIGATORISKT: granska exportpluginets build.gradle-patch (exclude play-services-ads/-lite, force androidx.browser 1.8.0, ev. R8-buildscript). minifyEnabled/R8 får INTE vara på (enable_r8_optimization=false) om inte QA uttryckligen verifierat det. Bekräfta att constraints från steg 3 finns kvar efter export. Rapportera diffen.
5. Utöka AdManager (behåll use_mock som kill-switch, default true under utveckling): implementera API:t i plan §1 med user://ads_state.cfg-persistens.
6. Consent-flöde enligt plan §3 med plugin-UMP (update → form om REQUIRED → status OBTAINED/NOT_REQUIRED → MobileAds.initialize → preload). Test-ID:n bara i debug/--qa; riktiga ID:n bara via export-config, aldrig i repo.
7. Rewarded: Casual continue (Hardcore blockerad i UI + AdManager) och double_coins 1×/run enligt plan §1–2. Interstitial endast om runs>=3 OCH >=180 s sedan senaste fullscreen OCH ej första run någonsin. Ingen banner.
8. Koppla DeathScreen/run-summary/Game3D (retry/meny, pause+mute vid fullscreen) och Settings Privacy options-knapp enligt plan §2.
9. on_ad_paid → endast user://ads_revenue.log enligt plan §4; AnalyticsManager-anrop endast bakom ads_revenue_offdevice_enabled (default false) efter Privacy-gate. Ingen Firebase-kod.
10. Exportera test-AAB med test-ID:n, verifiera merged manifest (APPLICATION_ID, INTERNET, ACCESS_NETWORK_STATE, AD_ID) och mät AAB-storlek före/efter.
11. Kör QA enligt plan §7 (börja med osv-scanner-steget; STOPP vid HIGH), rapportera session + ändrade filer. Vid fel: sätt use_mock=true och rapportera — bygg inte om consent-flödet.
```

## 7. QA-plan + rollback

QA (på PC/enhet, `start_qa.bat` + `--qa`):
- [ ] **FÖRSTA STEG (regel 9):** kör osv-scanner (v2.7.0, sha256 enligt §8) mot riktig `gradle dependencies`-utskrift för release-konfigurationen på PC:n. **STOPP vid någon HIGH** — rapportera till Director, ingen vidare QA/export.
- [ ] Test-ads synliga med "Test Ad"-label (rewarded + interstitial), inga riktiga ID:n i QA-bygget (loggkontroll).
- [ ] Consent: EEA-debug → formulär visas; godkänn/neka → ads laddas först efteråt; starta om → inget onödigt formulär; Settings → Privacy options kan återkalla/ändra; QA-reset (`reset()`) → formulär igen.
- [ ] Hardcore: ingen Continue-rewarded och ingen 2×-knapp; `show_rewarded(continue)` ger `granted=false`.
- [ ] Casual continue: reward vid full visning, ingen reward vid avbruten.
- [ ] Interstitial-räknare: ej run 1, ej run 2, tidigast run 3 **och** ≥180 s efter senaste fullscreen (testa med rewarded emellan).
- [ ] Offline: starta i flygplansläge → ingen krasch/häng, knappar dolda, spelet kör; online igen → preload återupptas.
- [ ] Rad i `user://ads_revenue.log` (test-impression kan ge `0/UNKNOWN` — ok) **och verifiera att defaultbygget inte skickar `ad_revenue` off-device** (ingen AnalyticsManager-trafik för ad_revenue, `ads_revenue_offdevice_enabled=false`).
- [ ] Spelet startar och QA-screenshots passerar som före ads.

Risk/blockerare: off-device `ad_revenue` är blockerad tills Privacy-gate (§4) passerat — kontrollera i QA att defaultbygget saknar sådan trafik.

Rollback: `use_mock = true` (en rad, ProjectSettings/export) → ingen plugin-init, ingen consent, dagens mock-beteende. Ingen ombyggnad av consent krävs. Värre fall: avaktivera plugin + sätt tillbaka export-preset utan Gradle-ads — spelet ska fortfarande exportera (PC-verifiera en gång i fasen).

## 8. Låst versionstabell (regel 9)
Underlag: `/home/box/CyberRunner/vendor_check/REPORT.md` (2026-10-24). Inget från pluginet är kört; inget uppladdat; VT bara hashsökning via webb.

| namn | version | källa | sha256 | VT-resultat | osv-resultat |
|---|---|---|---|---|---|
| poing-godot-admob-v5.1.0.zip (plugin) | 5.1.0 | https://github.com/poingstudios/godot-admob-plugin/releases/download/v5.1.0/poing-godot-admob-v5.1.0.zip | `8c53ff52719edf6a81cc7d32a9cdaad2d9e11693c85faca25008a1c19355726f` (= GitHub digest) | VT: not found, ej uppladdat enligt regel 9 | n/a (deps nedan) |
| android-template-v4.7.2.zip | 5.1.0 / Godot 4.7.2 | https://github.com/poingstudios/godot-admob-plugin/releases/download/v5.1.0/android-template-v4.7.2.zip | `f7fdf644d50c0e231d8f02ae044057e489d0bcafcf50e908a4858477e7ee05ee` (= GitHub digest; identisk för alla templates 4.5.0–4.7.2) | VT: not found, ej uppladdat enligt regel 9 | n/a (deps nedan) |
| osv-scanner (verktyg, linux_amd64) | 2.7.0 | https://github.com/google/osv-scanner/releases/tag/v2.7.0 | `160c6253e2922e9e0a6a9771c5c4c40a4b3c6090b34a3cdd5e80c96cc2e4218b` (= SHA256SUMS + GitHub digest) | ej sökt | n/a |
| osv-scanner (verktyg, windows_amd64, PC ZYGOT1) | 2.7.0 | https://github.com/google/osv-scanner/releases/tag/v2.7.0 | `9964ed64ec9a387391eb4cc006ad5c531154821aef29b793e02c448de4686438` (= osv-scanner_SHA256SUMS, kontr. 2026-11-30) | VT: känd, 0 flaggningar (hashsökning, ej uppladdat) | n/a |
| com.google.android.libraries.ads.mobile.sdk:ads-mobile-sdk | 1.4.0 | Google Maven (dl.google.com/android/maven2) | - (POM: `40943be80f764280afeb052a57b7ef42131a31fc505691e4a29f9c3ba89beca1`) | - | inga träffar |
| com.google.android.ump:user-messaging-platform (transitiv) | 4.0.0 | Google Maven | - (POM: `cfacd698724de2c514c654b24c09d921af0f199523c7328290ec0ccaf807baa2`) | - | inga träffar |
| androidx.constraintlayout:constraintlayout | 2.2.0 | Google Maven | - (POM: `a5e523a9a7996b892610b9a940dbc8df98f4943a8642d6c07d5b2f0420fde611`) | - | inga träffar |
| com.google.protobuf:protobuf-javalite (transitiv via cronet-shared 143.7445.0) | 3.22.3 → **lås ≥3.25.5** | Maven Central | - | - | GHSA-735f-pc8j-v9w8 / CVE-2024-7254 (HIGH, DoS) |
| com.squareup.okio:okio + okio-jvm (transitiv via okhttp 4.11.0) | 3.2.0 → **lås ≥3.4.0** | Maven Central | - | - | GHSA-w33c-445m-f8w7 / CVE-2023-3635 (MODERATE, DoS) |
| com.google.guava:guava (direkt via ads-mobile-sdk 1.4.0) | 32.0.0-android → **lås 33.7.2-android** (Director 2026-11-30) | Maven Central | jar `b949fe975a32421c1a2633c07a4f1578b462f2f467668aa0a4023c5ff7c4a808` (Maven Central .sha256) | - | GHSA-xxph-c9ww-hj94 / CVE-2026-102554 (HIGH, DoS vid deserialisering), publ. 2026-10-27 |
| ios-template-v4.7.1.zip (pluginets iOS-binärer, auto-hämtad av editor_menu.gd; körs ALDRIG, lokal + gitignored, Director 2026-11-30 beslut A) | v5.1.0 | https://github.com/poingstudios/godot-admob-plugin/releases/download/v5.1.0/ios-template-v4.7.1.zip | `56f9fc4c669b0387ded1385bb04e8175009216dccfb65ed81d464472ee22ecf1` (3 102 021 byte, = GitHub digest, PC + box) | VT: not found, ej uppladdat enligt regel 9 | n/a |

Övriga transitiva träffar (basement 18.0.0, guava 28.0-jre, kotlin-stdlib 1.5.x) lyfts av Gradle till 18.9.0 / 32.0.0-android / 2.0.0 och är då rena. Mediation-moduler i templaten används inte.

Gradle-constraint-skiss (läggs i `android/build/build.gradle` vid integration — inte nu):
```gradle
dependencies {
    constraints {
        implementation("com.google.protobuf:protobuf-javalite:3.25.5") { because "CVE-2024-7254 (regel 9)" }
        implementation("com.squareup.okio:okio:3.4.0") { because "CVE-2023-3635 (regel 9)" }
        implementation("com.squareup.okio:okio-jvm:3.4.0") { because "CVE-2023-3635 (regel 9)" }
        implementation("com.google.android.ump:user-messaging-platform:4.0.0") { because "lås UMP explicit (regel 9)" }
        implementation("com.google.guava:guava:33.7.2-android") { because "GHSA-xxph-c9ww-hj94 (regel 9)" }
    }
}
```
OBS: pluginets exportplugin patchar själv `build.gradle` (exclude play-services-ads/-lite, force androidx.browser 1.8.0, ev. R8 8.8.27) — constraints måste överleva den patchen.

**Plugin-verifiering: KLAR (officiell release, digest matchar, verifierad tag-commit 615974e9; VT hashsökt not found, ingen upload). Integration väntar på lanseringsgrinden.**
Kvarstående punkter (obligatoriska i START_PROMPT §6 resp. QA §7):
- (b) Lås protobuf-javalite ≥3.25.5, okio/okio-jvm ≥3.4.0 och UMP 4.0.0 (constraint ovan) — §6 steg 3.
- (c) Kör osv-scanner igen på PC:n mot riktig `gradle dependencies`-utskrift; STOPP vid HIGH — §7 första QA-steg.
- (d) Granska exportpluginets build.gradle-patch; minifyEnabled/R8 får INTE slås på om inte QA verifierat det — §6 steg 4.
- (e) Ta bara `ads/` + `package.gd` från android-templaten — §6 steg 2.

## Källor (kontrollerade 2026-10-17)
Plugin v5.1.0: https://github.com/poingstudios/godot-admob-plugin/releases/tag/v5.1.0 · Docs 5.1: https://poingstudios.github.io/godot-admob-plugin/5.1/ · ILAR: https://poingstudios.github.io/godot-admob-plugin/5.1/advanced_topics/impression_level_ad_revenue/ · Test-ads: https://developers.google.com/admob/android/test-ads · UMP: https://developers.google.com/admob/android/privacy · Firebase: https://firebase.google.com/docs/analytics/measure-ad-revenue
