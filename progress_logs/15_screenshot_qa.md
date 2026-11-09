# Screenshot QA – session_2026-08-09_202220

36 shots, L1→L10, death. Debug short levels were ON (~12 s/level).

## Findings

| Issue | Severity | Notes |
|-------|----------|--------|
| Screenshots upside-down | High (QA only) | `flip_y` inverted HUD + world in PNGs |
| HUD floor never showed UNDER/SKY | Medium | Status only knew STREET/TRAIN |
| UG HIGH obstacles stacked | Medium | Dense orange gates; spacing increased |
| Levels too short for QA feel | Medium | `debug_short_levels` forced L10 in ~2 min |
| Coin readability | Low | Early line still busy; prior 1/3 cut kept |
| Train top + shield work | OK | L3 train roof usable |
| Theme shift city→tunnel | OK | L6+ warmer yellow rails |
| UG no jump LOWs | OK | Only HIGH-style orange |
| Obstacle color code | OK | Red low / orange high / magenta full+X |

## Fixes applied after review

1. ScreenshotCapture: **removed flip_y**
2. HUD: **UNDER / TRAIN / SKY / STREET** labels
3. UG spawn: **sparser HIGH**, wider Z gaps, higher obs cooldown
4. `debug_short_levels = **false**` (real 60 s levels)
5. Screenshot meta refreshed during HUD update

## Follow-ups (not changed)

- Character reads as flat neon silhouette top-down — consider slight cam pitch / better run sil
- Death pose is horizontal (anim) — fine
- Optional: reduce coin particle count for clarity
