# IAP (Google Play Billing) — Endless Runner

Fas 6 steg 4. Autoload: `IAPManager` (`res://autoload/IAPManager.gd`).

## Produkter

| Katalog-ID (`IAPManager`) | Typ              | Belöning                         | Mock-pris |
|---------------------------|------------------|----------------------------------|-----------|
| `remove_ads`              | Engångsköp       | `SaveManager.set_ads_removed(true)` | 29 kr  |
| `coins_500`               | Consumable       | `SaveManager.add_coins(500)`     | 15 kr     |

Play product ID (måste matcha Console **exakt**):

```gdscript
# autoload/IAPManager.gd — BYT UT INFÖR RELEASE
const PRODUCT_REMOVE_ADS := "remove_ads"   # → t.ex. com.yourstudio.endlessrunner.remove_ads
const PRODUCT_COINS_500 := "coins_500"     # → t.ex. com.yourstudio.endlessrunner.coins_500
```

| Konstant             | Vad du skapar i Play Console              |
|----------------------|-------------------------------------------|
| `PRODUCT_REMOVE_ADS` | Managed product, **Non-consumable**       |
| `PRODUCT_COINS_500`  | Managed product, **Consumable**           |

---

## Vad som behöver bytas inför riktig Google Play-release

### 1. Product IDs
1. [Google Play Console](https://play.google.com/console) → din app  
2. **Monetize with Play** → **Products** → **In-app products**  
3. Skapa:
   - `remove_ads` (eller ditt package-baserade ID) — Non-consumable  
   - `coins_500` — Consumable, 500 mynt  
4. Klistra in **exakta** Product IDs i `IAPManager.gd` (`PRODUCT_*`)  
5. Aktivera produkterna (Active) och koppla till en release-track (internal testing räcker)

### 2. Billing-plugin
Rekommenderat för Godot 4 / Android:

- [GodotGooglePlayBilling](https://github.com/godotengine/godot-google-play-billing)

Steg (översikt):
1. Installera plugin + aktivera i Project Settings  
2. Bygg med Android export som inkluderar Play Billing library  
3. Sätt `IAPManager.use_mock = false`  
4. Implementera `_native_query_products`, `_native_purchase`, `_native_restore` i `IAPManager.gd` (placeholders finns)  
5. **Acknowledge** non-consumable, **consume** consumable enligt Play-regler  

### 3. License testing
- Play Console → Setup → License testing  
- Lägg till Gmail-konton som testare (köp utan riktig debitering)  
- Använd **internal testing** AAB med samma package name  

### 4. Mock av → production
| Inställning   | Dev (nu) | Release        |
|---------------|----------|----------------|
| `use_mock`    | `true`   | `false`        |
| Product IDs   | lokala   | Play Console   |
| Plugin        | nej      | ja + native hooks |

### 5. Koppling till annonser
Efter Remove Ads-köp:
- `SaveManager.ads_removed = true` (persistens `user://endless_runner_save.cfg` → `[iap] ads_removed`)
- `AdManager.are_ads_removed()` → skippar interstitial/rewarded UI

Se även `docs/ADMOB.md`.

---

## UI

| Plats        | Åtgärd                                      |
|--------------|---------------------------------------------|
| MainMenu     | **Butik (IAP)** → `IAPShop.tscn`            |
| Options      | **Butik (IAP)** + **Återställ köp**         |
| IAPShop      | Köp Remove Ads / Mynt-pack / Återställ      |

---

## API (IAPManager)

```gdscript
IAPManager.load_products()
IAPManager.purchase("remove_ads")
IAPManager.purchase("coins_500")
IAPManager.restore_purchases()
IAPManager.can_purchase("remove_ads")
IAPManager.is_owned("remove_ads")
IAPManager.get_products_list()
```

Signaler: `purchase_succeeded`, `purchase_failed`, `purchase_cancelled`, `restore_finished`, `products_loaded`.

---

## Hur du testar (editor / mock)

1. Kör spelet → **Butik (IAP)**  
2. Notera mock-hint: köp simuleras gratis  
3. **+500 mynt** → delay ~0,8 s → bank ökar med 500, Output: `[IAPManager] purchase OK`  
4. **Ta bort annonser** → status "Annonser: borttagna ✓", knappen disabled  
5. Spela → dö → **ingen** interstitial, **inga** rewarded-knappar på DeathScreen  
6. **Återställ köp** (mock): om ads redan sparade → listar `remove_ads`  
7. Options → samma butik / restore  

Debug utan UI:
```gdscript
IAPManager.debug_grant_remove_ads()
IAPManager.debug_grant_coins_500()
```

Analytics: `iap_purchase_started` / `iap_purchase_succeeded` / `iap_purchase_failed` / `iap_restore_*`.

---

## Checklist release

- [ ] Product IDs i Play Console = `PRODUCT_*` i kod  
- [ ] Remove Ads = non-consumable, coins = consumable  
- [ ] GodotGooglePlayBilling (eller motsv.) installerat  
- [ ] `use_mock = false`  
- [ ] Native hooks ifyllda + acknowledge/consume  
- [ ] License testers + internal testing-build  
- [ ] Restore purchases fungerar på ny enhet  
- [ ] Remove Ads stänger av AdManager-annonser  
- [ ] Priser visas från `query_product_details` (inte bara mock-labels)
