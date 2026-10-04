# Fas 58 - HUD + pickup feedback (+ Time Freeze removed)

Date 2026-10-04. Base: 0.2.13 / code 15 (cc5a471). Target: 0.2.14 / code 16.

## Item 1 - Time Freeze removed (commit 1ea54b9)
Removed: `TimeStop3D.tscn`, spawn every 10th level (`new_level % 10 == 0` hook in Game3D), pickup branch in
`_on_powerup_collected`, the inventory/active state, the HUD button, the 4.5 s world pause, all `_timestop_active`
guards (battery drain, QA wander/floor script), analytics name.
`PowerUp.Type` keeps the id gap (`REMOVED_4`) so SPEEDBOOST stays 5; `PowerUp3D` export_enum keeps "Unused" at 4.
Other power-ups use their own spawn table (weights), untouched. No save/shop key existed for it.
Now unused (not deleted): nothing in `assets/` was TimeStop-specific (the sphere was a primitive mesh); `LevelManager.set_progression_paused()` has no caller any more.

## Item 3 - pickup feedback (scripts/ui/HudKit.gd)
* Pool of 3 toast rows built once (coin / battery / power-up event). A row shows icon + text, alpha 0.85, lives 0.8 s (events 1.0 s) and fades over the last 0.45 s.
  Pickups of the same kind while the row is alive are SUMMED (`+3 coins`, `+2.5% battery`).
* Left column under the top panel, x 12-204, y = inset + 82 .. +166 (inside the upper third, away from the lanes).
* Power-up slot row (right, under the panel): icon in `powerup_slot_frame`, radial `powerup_timer_ring` (tint per type), seconds below, blinks the last 2 s, ExtraLife shows `xN`.
* No allocation at runtime: only text/visible/modulate/Range value changes. Glyphs for the two toast font sizes are rasterised in the first 4 frames (under the loading overlay).
* QA: `--qa-hud-demo` (scripted pickups), `--qa-hud-audit` (projects obstacle front faces and counts overlaps with the HUD zones), `--qa-inset=54` (fake punch-hole inset on desktop).

## Item 2 - top HUD (Art's hud_new) - how it is built and how to swap
Before: SCORE / BATTERY label / ProgressBar (StyleBoxFlat) / COINS / LEVEL (text bar) / PowerUpLabel (bottom) / double-coins icon (bottom-left, `assets/ui/icon_double.png`) /
TimeStop button, ~100 px tall at the left, each node padded by `SafeAreaHelper.pad_controls`.
Now: ONE row, 48 px below the safe-area top inset (panel starts 24 px above the inset so the punch-hole sits in the panel's dead strip).
* `$UI/HudPanel` (NinePatchRect, `hud_top_panel` 24/8/24/16), full width, y = inset - 24, 72 px high.
* Left: `BatIcon` (32), `BatFrame` NinePatch 170x30 (12/12/12/12), `BatFill` TextureProgressBar (nine-patch 8/8/8/8, 162x22, textures fill / _mid (<=50 %) / _low (<=25 %)), `BatNub`, existing `BatteryLabel` ("87%").
* Centre: existing `ScoreLabel` (number + ` xCombo`).
* Right: `CoinIcon` + `CoinsLabel`, `Divider`, `LevelIcon` + `LevelLabel` ("L7 CAS") + 3 px `LevelProgress` sliver (replaces the 10-block text bar).
* `SyncLabel` (SYNC/BOOST/DROPZONE messages) sits directly under the panel on the left; BankLabel/PowerUpLabel hidden.
* Safe area: `Game3D._apply_safe_area_hud()` -> `_build_hud_kit(inset_top)`; OnePlus 12 punch-hole ~ 54 px at 720 wide (tested with `--qa-inset=54`). Bottom hint/status still use `pad_controls`.
Swap when Art delivers new graphics:
1. Replace the PNGs in `assets/ui/hud_new/` keeping the names (or edit the `TEX` / `PU_ICON` dictionaries at the top of `HudKit.gd`, one line per texture).
2. If a size/margin changes: the 9-slice margins are set in `HudKit.setup()` (panel 24/8/24/16, frame 12, fill 8), the geometry in `HudKit.layout()` (bar 170x30, slot 56, row pitch 28).
3. Nothing else references the textures. Unused after this phase: `assets/ui/icon_double.png`.