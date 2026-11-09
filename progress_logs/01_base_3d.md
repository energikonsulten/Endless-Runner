# 3D Endless Runner – Progress Log

Follows `Develop docs/prompts/prompts_3D.md` (one prompt at a time).

---

## PROMPT 1 – Coins + Power-ups in 3D

**Status:** Complete (implemented prior to this log; verified)

### Created / changed
- `scripts/powerups/Coin3D.gd` + `scenes/powerups/Coin3D.tscn` — gold sphere, scroll +Z, magnet pull
- `scripts/powerups/PowerUp3D.gd` + scenes:
  - `Magnet3D.tscn`, `Shield3D.tscn`, `DoubleCoins3D.tscn`, `ExtraLife3D.tscn`
- `scripts/systems/PowerUpController3D.gd` — magnet / shield / 2× / extra life (same type IDs as 2D `PowerUp.Type`)
- `Game3D.gd` / `Game3D.tscn` — spawn coins + power-ups, SCORE/RUN/BANK HUD, SaveManager `add_coins`

### Effects
| Power-up | Effect |
|----------|--------|
| Magnet | Pulls active coins to player |
| Shield | Absorbs one hit via `Player3D.set_shield_active` |
| Double Coins | ×2 coin value on collect |
| Extra Life | `Player3D.add_extra_life` |

### How to test
1. Run main scene `Game3D.tscn`
2. Collect gold coins → RUN + BANK increase
3. Pick up glowing power-ups → center HUD shows e.g. `MAGNET 7s`
4. Magnet should pull nearby coins; shield survives one hit

### Known issues
- Level system not yet in 3D (no LEVEL pauses) — Prompt 3
- Shop/skins from death route to MainMenu (no in-run shop yet)

---

## PROMPT 2 – HUD + Score + Death/Restart in 3D

**Status:** Complete

### Created / changed
- Expanded HUD in `Game3D.tscn`:
  - **SCORE**, **LEVEL**, **RUN** coins, **BANK**, active power-ups, status line
- Reused existing **`DeathScreen.tscn`** under `$UI/DeathScreen`
- On death:
  - Pause road + all obstacles/coins/power-ups
  - Submit score via `SaveManager.submit_run_score`
  - Show DeathScreen with score / run coins / bank / highscore
- **Play Again** → soft restart (`_start_run`):
  - Clears obstacles, coins, power-ups
  - `PowerUpController3D.clear_all`
  - Resets player (position, flags, shield, lives)
  - Resets score/distance/spawn timers
  - Hides DeathScreen, unpauses world
- **Menu** (and Shop/Skins buttons) → `MainMenu.tscn`
- Scoring: `score = distance_m * score_per_meter + run_coins * score_per_coin` (same idea as 2D)

### How to test
1. Run `Game3D` (project main scene)
2. HUD shows SCORE / LEVEL 1 / RUN / BANK
3. Collect coins → SCORE + RUN + BANK update
4. Die → DeathScreen with Play Again / Menu
5. **Play Again** → clean new run (no leftover obstacles/power-ups)
6. **Menu** → Main Menu (note: menu still launches 2D Game until Prompt 4)

### Known issues
- (Resolved in later prompts)

---

## PROMPT 3 – Level System in 3D

**Status:** Complete

### Created / changed
- `LevelManager` node in `Game3D.tscn` with **3D speeds**: base 12 m/s, +1.2 per level, max from L15
- Breaks at **5 / 10 / 15** → `LevelCompleteScreen` (reuse 2D UI)
- **Continue** → `advance_after_break` + **10 s smooth speed ramp**
- `LevelBanner` for LEVEL X and power-up toasts
- HUD shows `LEVEL n (progress%)` / RAMP / PAUSE
- `debug_short_levels = true`, `debug_level_duration = 12` for faster testing (set false for 60 s levels)

### How to test
1. Play Game3D ~12 s → level advances / banner
2. Reach L5 break → Continue → ramp message
3. Speed increases each level

### Known issues
- None critical; enable 60 s levels by setting `debug_short_levels = false` on LevelManager

---

## PROMPT 4 – Meta systems (Save, Upgrades, Skins, Achievements)

**Status:** Complete

### Created / changed
- **MainMenu Play → `Game3D.tscn`** (3D is primary)
- Upgrades apply in 3D:
  - `run_speed` → LevelManager base_speed (+0.8 m/s/level)
  - magnet/shield duration on PowerUpController3D
  - `coin_value` → extra coins per pickup
- Skins via `Player3D.apply_skin` + SkinSelect on death/break
- UpgradeShop + SkinSelect embedded in Game3D UI
- Achievements: coins, death, level, power-ups, run end
- Highscores via `submit_run_score` on death

### How to test
1. Main Menu → Play → 3D run
2. Buy upgrade on break/death shop → next run faster/longer magnet
3. Equip skin → player color changes
4. Menu return works from DeathScreen

### Known issues
- 2D Game still available at `scenes/main/Game.tscn` if needed manually

---

## PROMPT 5 – Audio + Ads + IAP + Analytics

**Status:** Complete

### Created / changed
- Audio: jump/roll/lane/coin/death (Player3D + Game3D) respect sound setting
- **AdManager mock**: interstitial before DeathScreen after death
- **Rewarded**: Extra life continue + double run coins on DeathScreen
- IAP still via MainMenu → Shop (Remove Ads / coins) — affects ads globally
- Analytics: run_start, death, level_reached, powerup, play_again, quit_to_menu, coin_collected

### How to test
1. Die → short mock interstitial → DeathScreen
2. Watch Extra Life → continue same run
3. Watch Double Coins → bank + run coins increase
4. Options sound off → no SFX
5. Buy Remove Ads in IAP shop → no interstitial

### Known issues
- Real AdMob/Billing still mock (as designed)

---

## PROMPT 6 – Visual polish + camera + lighting

**Status:** Complete

### Created / changed
- Camera: FOV 52°, elevated third-person (y=3.6, z=6.8), pitch -26°
- **WorldEnvironment**: cool ambient, light fog, mild glow
- Sun + fill + rim lights; shadows enabled on key light
- Road/obstacles/power-ups already color-coded for readability

### How to test
1. Play — clear player silhouette, lit road, depth fog
2. Power-ups glow; obstacles red/orange/purple distinct

### Known issues
- Placeholder meshes (not production art)

---

## PROMPT 7 – Final integration + status report

**Status:** Complete (smoke-tested)

### Verified in engine log
- LevelManager start L1 speed 12
- Run, death, SaveManager submit, AdManager interstitial, DeathScreen show
- No script parse errors

### Fully working
| Feature | Status |
|---------|--------|
| Main Menu → 3D Play | ✅ |
| Player lanes / jump / roll | ✅ |
| Scrolling road | ✅ |
| Obstacles Low/High/Full | ✅ |
| Coins + all 4 power-ups | ✅ |
| HUD score/coins/bank/level/power-ups | ✅ |
| DeathScreen Play Again / Menu | ✅ |
| Soft restart clean | ✅ |
| Level progression + breaks + ramp | ✅ (short debug timers) |
| Save coins + highscores | ✅ |
| Upgrades / skins in 3D | ✅ |
| Achievements hooks | ✅ |
| Mock ads interstitial + rewarded | ✅ |
| Audio SFX | ✅ |
| Analytics events | ✅ |
| IAP from menu | ✅ |

### Partially working
| Feature | Notes |
|---------|--------|
| Level duration | Debug 12 s; production should set `debug_short_levels=false` (60 s) |
| Shop/Skins mid-run | Work on break/death overlays; not separate 3D shop scene |
| Graphics | Clear placeholders, not final art |

### Still missing / future
- Production AdMob / Play Billing native hooks
- Polish 3D models/animations
- Optional: keep 2D as alternate mode in menu
- AI player / automated tests (brief Fas 6)

### How to play the full loop
1. Launch project → **Main Menu**
2. **Play** → Game3D
3. Collect coins/power-ups, survive obstacles
4. Levels advance (~12 s debug); L5/10/15 pause → Continue → ramp
5. Die → interstitial → DeathScreen → Play Again or Menu
6. Meta: Upgrades / Skins / IAP / Options from menu or death shop

---

**All 7 prompts from `prompts_3D.md` are done.**
