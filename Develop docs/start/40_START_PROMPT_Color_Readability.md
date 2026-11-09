You are a senior Godot 4 developer and game artist.

**Task: Fix color readability. Do not add features.**

The game is currently too neon-same. Player, sky path, boosts and some obstacles all look cyan. Boost/jump pads are hard to separate from coins and obstacles.

### Hard color rules (must follow)

| Thing | Color | Notes |
|-------|--------|------|
| Player | White / light silver + cyan visor only | Body must NOT be full cyan glow |
| Street / road | Dark asphalt, low saturation | Lane lines thin white/yellow, not glowing cyan slabs |
| Sky / train-top path | Cool steel blue-grey + thin cyan edge | NOT a solid glowing cyan runway |
| Underground | Dark purple-black walls | Keep magenta accents only on edges |
| LOW obstacle | Red + yellow hazard stripes | Jump over |
| HIGH obstacle | Orange hang-bar | Roll under |
| FULL / train / wall | Deep purple + yellow X | Change lane. No cyan body |
| Coins | Gold / yellow | Small, round, sparkle |
| Boost / jump pad | **Bright lime green** + upward chevrons | Must be unique. Never cyan, never gold |
| Shield | Thin cyan rim only | Transparent, not a big cyan blob |
| Magnet / other PU | Distinct icon colors, not path-cyan |

### Must change now
1. Reduce player body emission. Keep visor + small accent lights only.
2. Recolor FULL / capsule-train obstacles away from cyan. Use deep purple.
3. Recolor boost/jump pads to lime green with clear UP arrows.
4. Darken the road and sky-path surface so obstacles pop.
5. Keep coins gold and smaller in visual weight than boosts.
6. Do not vibrate or pulse obstacle meshes. Glow on materials only.

### Do not break
Controls, floors, ramps, underground, scoring, power-ups, modes.

When finished, write a short summary to `progress_log_color.md`: what colors changed, how to test.
