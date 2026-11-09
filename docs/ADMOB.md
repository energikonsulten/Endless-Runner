# AdMob-integration — Endless Runner

Fas 6 steg 3. Autoload: `AdManager` (`res://autoload/AdManager.gd`).

## Snabböversikt

| Annons        | När                                      | Belöning / effekt                          |
|---------------|------------------------------------------|--------------------------------------------|
| Interstitial  | Efter död, **före** DeathScreen          | Ingen — bara paus                          |
| Rewarded      | DeathScreen: **Extra liv**               | Fortsätt samma run med invulnerability     |
| Rewarded      | DeathScreen: **Dubbla mynt**             | +run-mynt igen till banken (en gång/död)   |

**Default:** MOCK-läge + Google **test** Ad Unit IDs. Fungerar i editor utan plugin.

---

## Ad Unit IDs som måste bytas inför release

Öppna `autoload/AdManager.gd` och ersätt **PROD_***:

```gdscript
const PROD_APP_ID := "ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY"
const PROD_INTERSTITIAL_ID := "ca-app-pub-XXXXXXXXXXXXXXXX/INTERSTITIAL"
const PROD_REWARDED_ID := "ca-app-pub-XXXXXXXXXXXXXXXX/REWARDED"
```

| Konstant                 | Var skapas den              | Användning        |
|--------------------------|-----------------------------|-------------------|
| `PROD_APP_ID`            | AdMob → App settings        | App-init (plugin) |
| `PROD_INTERSTITIAL_ID`   | Ad unit → Interstitial      | Efter död         |
| `PROD_REWARDED_ID`       | Ad unit → Rewarded          | Extra liv / mynt  |

### Steg i AdMob-konsolen

1. Gå till [https://apps.admob.com](https://apps.admob.com)
2. Lägg till appen (Android package name måste matcha export)
3. Skapa **Interstitial** + **Rewarded** ad units
4. Klistra in ID:n i `AdManager.gd` (PROD_*)
5. I **production export**: sätt `use_test_ids = false` och `use_mock = false` (när plugin är på plats)

### Test-ID:n (används nu, byt INTE bort under dev)

Google officiella test-ID:n (säkra — ger testannonser, ingen policy-risk):

| Typ           | ID                                              |
|---------------|-------------------------------------------------|
| App (test)    | `ca-app-pub-3940256099942544~3347511713`        |
| Interstitial  | `ca-app-pub-3940256099942544/1033173712`        |
| Rewarded      | `ca-app-pub-3940256099942544/5224354917`        |

`use_test_ids = true` (default) → dessa används.  
`use_test_ids = false` → PROD_* används.

---

## Mock vs riktig AdMob

### Nu (MOCK)

- `use_mock = true`
- Simulerar annons med kort delay (Output: `[AdManager] MOCK …`)
- Rewarded ger **alltid** belöning efter delay (som att man tittade klart)
- Ingen Android-export eller plugin behövs
- `INTERNET` / `ACCESS_NETWORK_STATE` är av i `export_presets.cfg` (mock behöver inte nät); slå på dem igen när live AdMob kopplas

### Inför Play Store

1. Installera **Poing Studios Godot AdMob** (vanligast för Godot 4):  
   https://github.com/poingstudios/godot-admob-plugin  
   (Asset Library / GitHub release → enable plugin → Android export template med AdMob)
2. Sätt i `AdManager`:
   - `use_mock = false`
   - `use_test_ids = true` under intern test på enhet
   - `use_test_ids = false` i release AAB
3. Fyll i `_native_load_*` / `_native_show_*` enligt plugin-API (placeholders finns i `AdManager.gd`)
4. Lägg App ID i Android manifest / plugin-config (Poing docs)

---

## Remove Ads (IAP-förberedelse)

| Lager            | API                                      |
|------------------|------------------------------------------|
| `SaveManager`    | `ads_removed`, `is_ads_removed()`, `set_ads_removed(bool)` |
| Persistens       | `user://endless_runner_save.cfg` → sektion `[iap] ads_removed` |
| `AdManager`      | `are_ads_removed()`, `set_ads_removed(bool)` — skippar all show |

När IAP (Play Billing) läggs till:

```gdscript
# Efter lyckat köp / restore:
SaveManager.set_ads_removed(true)
# eller
AdManager.set_ads_removed(true)
```

Då döljs rewarded-knappar på DeathScreen och interstitial körs inte.

**Debug:** `AdManager.debug_toggle_ads_removed()` i remote debugger / tillfällig Options-knapp.

---

## Flöde i spelet

```
Player dör
  → Game sparar score / analytics
  → AdManager.should_show_interstitial_on_death()
  → show_interstitial (mock ~0.7s)
  → DeathScreen visas
       ├─ ▶ Titta: Extra liv  → rewarded → revive + fortsätt run
       ├─ ▶ Titta: Dubbla mynt → rewarded → +run_coins till bank
       ├─ Spela igen
       └─ Shop / Skins / Meny
```

- Extra liv: `Player.revive_from_ad()`, `LevelManager.resume_run()`, clear obstacles.
- Dubbla mynt: engångs per death screen; knappen disablas efter claim.
- Scoreboard: ad-continue sätter `_run_used_any_extra_life` (Raw ogiltig).

---

## Hur du testar (editor)

1. Öppna projektet i Godot 4.3+.
2. Kör spelet (MainMenu → Spela, eller Game-scenen).
3. Dö med flit (krocka utan sköld/liv).
4. **Förväntat:**
   - Output: `[AdManager] MOCK interstitial …` sedan DeathScreen
   - Knappar: **▶ Titta: Extra liv** och **▶ Titta: Dubbla mynt**
5. Tryck **Dubbla mynt** → delay → bank ökar med run-mynt; knapp blir "Mynt dubblade!"
6. Dö igen → **Extra liv** → delay → "FORTSATT!" och runen kör vidare med blink/invuln.
7. **Remove Ads:** i remote-console eller tillfällig kod:
   ```gdscript
   AdManager.set_ads_removed(true)
   ```
   Nästa död: ingen interstitial, inga rewarded-knappar.

### Analytics

Events (via AnalyticsManager):

- `ad_interstitial_show` / `ad_interstitial_closed`
- `ad_rewarded_show` / `ad_rewarded_earned` / `ad_rewarded_closed`

Loggas under `user://analytics/session_*.jsonl`.

---

## Checklist release

- [ ] PROD_APP_ID, PROD_INTERSTITIAL_ID, PROD_REWARDED_ID ifyllda
- [ ] Poing (eller annat) AdMob-plugin installerat + Android export OK
- [ ] `use_mock = false`
- [ ] Testa med `use_test_ids = true` på fysisk enhet
- [ ] Release-build: `use_test_ids = false`
- [ ] GDPR/UMP consent om du riktar dig mot EES (plugin/docs)
- [ ] Remove Ads IAP kopplat till `SaveManager.set_ads_removed(true)`
- [ ] Verifiera att AdMob App ID matchar package name i Play Console
