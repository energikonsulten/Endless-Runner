# Progress Log – Main Menu Living Background

Follows `Develop docs/start/27_START_PROMPT_MainMenu_BG.md`.

---

## Result

**Status:** Complete

### What was created
- New `scripts/menus/MainMenuBG.gd` — lightweight **living cyber night city**:
  - Vertical night gradient
  - Parallax building skyline (2 depth bands)
  - Cyan/magenta roof neon + window twinkle
  - Scrolling neon signs
  - Soft “light rain” streaks
  - Road strip with moving dashes (subtle speed feel)
  - Soft vignette so UI stays readable
- `MainMenu.tscn` uses the script on `Background` (full rect, mouse ignore)
- Premium glass panel + neon button styles on Main Menu (bonus cohesion)

### Performance
- Pure `_draw()` + ~60 simple rain particles — mobile friendly, no 3D scene

### How to test
1. Open Main Menu
2. Confirm city scrolls slowly, neon flickers, rain falls
3. Buttons/title remain clear and clickable

### Known issues
- 2D illustration (not a 3D viewport) — intentional for menu cost
