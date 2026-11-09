# Prompts – Hyperloop readable from chase cam
ONE prompt. Append to progress_logs/17_qa_godmode.md.

## PROMPT 1 – Long FULL must look like a tube, not a crate

QA session 2026-08-30_072039: HYPERLOOP lane=0 mul=5.0 spawned, but screenshots still show pink X boxes. _build_hyperloop_visual exists and is not reading from behind.

### Obstacle3D.gd only (plus log)
When obstacle_type == FULL and length_multiplier >= 3:
- Silhouette from the chase cam (behind player, looking −Z) must be a **long cyan/magenta tube** with neon rings along its length.
- Hide / do not show the short crate + big front-X as the main body. A small front warning X/face is OK.
- Rings must be large enough to read at 15–25 m (chase cam ~7 m behind player).
- Roof/deck stays runnable. Collision Z already follows length — do not shrink hitbox.
- length_multiplier == 1 short FULL may stay a compact pod. Do not restyle LOW/HIGH.

### Hard rules
- No spawn-rate changes. No Casual/Hardcore balance. No audio/UI except if a mesh name must change.
- Small diff. Game must launch.
- After the look change, append the log.
