# Complete Plan – Finish 3D Endless Runner

**Goal:** Make a fully playable 3D version with the same features as the 2D version.

---

## Current Status (already done)
- Player3D (3 lanes, jump, roll, swipe/keyboard)
- Scrolling road
- All 3 obstacle types (Low / High / Full)
- Basic 3D test scene (Game3D.tscn)

---

## Full Plan – Remaining Work

### Phase A – Core Gameplay (must have)
1. **Coins + Power-ups in 3D**
   - Coin, Magnet, Shield, Double Coins, Extra Life
   - Spawning + effects + HUD feedback

2. **HUD + Score + Death/Restart**
   - Full HUD (SCORE, COINS, BANK, LEVEL, power-ups)
   - Distance + coin scoring
   - DeathScreen with Play Again + Menu

3. **Level System**
   - LevelManager connected to 3D
   - ~1 min per level, discrete speed increase
   - Pauses at level 5 / 10 / 15 + 10s ramp
   - Max speed from level 15

### Phase B – Meta Systems
4. **Connect existing systems to 3D**
   - SaveManager (coins, highscores, upgrades, skins)
   - Upgrades affect 3D gameplay
   - Skins on 3D player
   - Achievements unlock during 3D runs
   - Main Menu starts 3D game and can return

### Phase C – Polish & Systems
5. **Audio**
   - Music + SFX working in 3D (jump, roll, coin, death, etc.)

6. **Ads + IAP**
   - Mock interstitial + rewarded working with 3D death/continue
   - Remove Ads + coin pack working

7. **Analytics**
   - All events logged correctly from 3D runs

8. **Visual & Feel Polish**
   - Better camera
   - Lighting
   - Clearer obstacles & player
   - Smooth feel

9. **Final Integration & Testing**
   - Full playthrough
   - Fix bugs
   - Make 3D the main playable version (or clear choice from menu)

---

## Recommended Execution Order (for Grok Build)

Use the sequential prompts in `prompts_3D.md` as base, then continue with these extra steps:

**Prompt 1** → Coins + Power-ups  
**Prompt 2** → HUD + Score + Death/Restart  
**Prompt 3** → Level System  
**Prompt 4** → Connect Meta (Save, Upgrades, Skins, Achievements)  
**Prompt 5** → Audio + Ads/IAP + Analytics in 3D  
**Prompt 6** → Visual polish + camera + lighting  
**Prompt 7** → Final full test + bugfix + make 3D ready for play

---

## Definition of Done (3D version is complete when)
- You can start from Main Menu → play a full 3D run
- All obstacles, coins, power-ups work
- Levels, pauses and speed increases work
- Death → Play Again / Menu works
- Upgrades, skins, achievements, save work
- Ads (mock) and IAP (mock) work
- Audio works
- Feels playable and clear

---

## After this plan
When the above is done we can:
- Improve 3D graphics further
- Add more content
- Prepare for Google Play release
