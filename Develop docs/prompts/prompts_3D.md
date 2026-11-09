# 3D Endless Runner – Sequential Prompts

**Instructions for Grok Build (read carefully):**

- Execute **ONE prompt at a time** in the exact order below.
- Do **not** start the next prompt until the current one is fully finished.
- After each prompt is complete, append a clear summary to the file `progress_logs/01_base_3d.md` (create it if it does not exist).
- The summary must include:
  - What was created/changed
  - How to test it
  - Any known issues
- Keep the same high quality, clean GDScript and structure as previous work.
- Read `EndlessRunner_Project_Brief.md` before every prompt.

---

## PROMPT 1 – Coins + Power-ups in 3D

You are a senior Godot 4 developer. We are building a 3D endless runner in portrait mode.

Read EndlessRunner_Project_Brief.md first.

**Task: Coins + Power-ups in 3D**

1. Create 3D versions of:
   - Coin (Area3D + MeshInstance3D + clear visual)
   - Magnet, Shield, Double Coins, Extra Life (same four power-ups as 2D)
2. Reuse as much existing logic and signals as possible from the 2D versions.
3. Add spawning of coins and power-ups in Game3D (weighted, not too frequent).
4. Effects must work the same way:
   - Magnet pulls coins
   - Shield absorbs one hit
   - Double Coins multiplies coin value
   - Extra Life gives one revive
5. Show clear HUD feedback when a power-up is active.
6. Connect coin collection to score and SaveManager where possible.

When finished, write a clear summary into `progress_logs/01_base_3d.md` and stop.

---

## PROMPT 2 – HUD + Score + Death/Restart in 3D

You are a senior Godot 4 developer. We are building a 3D endless runner in portrait mode.

Read EndlessRunner_Project_Brief.md first.

**Task: Full HUD + Score + Death/Restart in 3D**

1. Create a clean HUD for the 3D game showing:
   - SCORE
   - COINS (run + bank)
   - LEVEL
   - Active power-ups
2. Implement scoring the same way as 2D (distance + coins).
3. Handle player death properly.
4. Show a DeathScreen (reuse or adapt the existing one) with:
   - Final score / coins
   - Play Again
   - Menu
5. Make restart clean (no leftover obstacles, coins or effects).

When finished, write a clear summary into `progress_logs/01_base_3d.md` and stop.

---

## PROMPT 3 – Level System in 3D

You are a senior Godot 4 developer. We are building a 3D endless runner in portrait mode.

Read EndlessRunner_Project_Brief.md first.

**Task: Level System in 3D**

1. Connect or port LevelManager so it works fully with the 3D game.
2. Each level ≈ 1 minute.
3. Speed increases discretely between levels.
4. Max speed from level 15 onwards.
5. At levels 5, 10 and 15:
   - Pause the game
   - Show Level Complete screen
   - After Continue → 10 second speed ramp
6. Show “LEVEL X” banner on normal level changes.
7. Make sure road, obstacles and player respect the speed changes.

When finished, write a clear summary into `progress_logs/01_base_3d.md` and stop.

---

## PROMPT 4 – Connect Meta Systems (Save, Upgrades, Skins, Achievements)

You are a senior Godot 4 developer. We are building a 3D endless runner in portrait mode.

Read EndlessRunner_Project_Brief.md first.

**Task: Connect Meta Systems to 3D**

1. Make SaveManager fully work with 3D runs (total coins, highscores, upgrades, skins).
2. Upgrades must affect the 3D game (start speed, magnet/shield duration, coin value).
3. Skins must change the appearance of the 3D player.
4. Achievements must be unlockable during 3D gameplay.
5. Main Menu must be able to start the 3D game and return from it cleanly.

When finished, write a clear summary into `progress_logs/01_base_3d.md` and stop.

---

## PROMPT 5 – Audio + Ads + IAP + Analytics in 3D

You are a senior Godot 4 developer. We are building a 3D endless runner in portrait mode.

Read EndlessRunner_Project_Brief.md first.

**Task: Audio + Ads + IAP + Analytics in 3D**

1. Make AudioManager work in 3D (music + jump/roll/coin/death/power-up/achievement sounds).
2. Make AdManager (mock) work with 3D:
   - Interstitial after death
   - Rewarded (extra life / double coins)
3. Make IAPManager (mock) work (Remove Ads + coin pack).
4. Make AnalyticsManager log all important 3D events (run start/end, death, power-ups, etc.).
5. Respect “Sound off” and “Ads removed” settings.

When finished, write a clear summary into `progress_logs/01_base_3d.md` and stop.

---

## PROMPT 6 – Visual Polish + Camera + Lighting

You are a senior Godot 4 developer. We are building a 3D endless runner in portrait mode.

Read EndlessRunner_Project_Brief.md first.

**Task: Visual Polish + Camera + Lighting**

1. Improve the 3D camera (better third-person angle, smooth follow, good FOV for portrait).
2. Improve lighting so the player, obstacles and road are clearly visible.
3. Make obstacles and player easier to read at speed.
4. Add simple polish (shadows, slight glow on power-ups, better road details if possible).
5. Keep performance good on mobile.

When finished, write a clear summary into `progress_logs/01_base_3d.md` and stop.

---

## PROMPT 7 – Final Integration + Full Test

You are a senior Godot 4 developer. We are building a 3D endless runner in portrait mode.

Read EndlessRunner_Project_Brief.md first.

**Task: Final Integration + Full Test**

1. Do a complete playthrough of the 3D game from Main Menu.
2. Fix any remaining bugs or missing connections.
3. Make sure the full loop works:
   - Menu → Play → Run → Power-ups → Levels → Death → Play Again / Menu
4. Verify upgrades, skins, achievements, ads, IAP and audio all function.
5. Write a final status report in `progress_logs/01_base_3d.md` listing:
   - What is fully working
   - What is partially working
   - What is still missing or broken

When finished, write the final summary into `progress_logs/01_base_3d.md`.

---

**End of prompts.**  
After all 7 prompts are done, bring `progress_logs/01_base_3d.md` back here for review.
