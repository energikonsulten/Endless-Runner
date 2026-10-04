# Fas 56 - magnet scaling, UG preload, layout review (0.2.12, code 14)

Base: f8990b3 (0.2.11, code 13). Commits: be839fb (magnet), 63d926f (UG preload), 61563c7 + 8dbe669 (layout audit tool),
4fc001f (layout fixes), 0598533 (holes/pads + RobotVis probe), d9a6283 (QA src tag).

## 1. Magnet scales with level (be839fb)
- `PowerUpController3D.magnet_scale()` = min(1 + 0.08 * (level - 1), 2.0). Coin3D radius and pull are multiplied by it, duration unchanged.
- Pickups behind the player: the world scroll is cancelled while the magnet holds them, so a pickup 2-7 m behind is no longer outrun at speed.
- Range beyond the base 8 m only counts when |dy| <= 3.5 m (floor safety: no pulls through the glass / UG floor).
- QA (debug only): `--qa-level=N`, `--qa-magnet-test` (pickups 2-7.5 m behind, reached within 3 s), `--qa-magnet-legacy` (0.2.11 behaviour).
- Reached / placed: L1 scale 1.0 (r 8.0, pull 18.0) 6/8, 7/8 (old 6/8, 8/9); L5 scale 1.32 (r 10.6) 12/12, 12/12 (old 0/12, 0/10);
  L10 scale 1.72 (r 13.8, pull 31.0) 11/11, 10/10 (old 0/12, 2/10, 0/12). The L1 shortfall is pooled recycling, nothing is left behind.

## 2. UG preload (63d926f)
- Game3D builds and HOLDS the UG gates + gold (paused, not scrolling) while the UG_DROP hole approaches; plan steps are spread 1 per frame
  (share HEAVY_SPAWN_CAP) and released in `_on_underground_entered`. Cancel path if the hole passes without a drop. Old build-at-drop path is the fallback.
- Fixed: `_spawn_obstacle_at` skipped the street boost-pad nudge for floor -1 (a street pad used to push UG gates to z -150..-280 = empty start).
- Entry -> first obstacle / first coin: L1 2.49 / 2.51 s (old 1.17 / 2.97), L5 2.33 / 2.36 s (old 0.80 / 2.00), L10 2.58 / 2.58 s (old 0.61 / 1.55).
  ~50 coins per visit as before. Logs `[UGPreload] ...`, flag `--qa-ug-nopreload` for the old path.

## 3. Layout review (4fc001f, 0598533)
Tool: `scripts/qa/LayoutAudit.gd` (`--qa-layout-audit`, debug only). AABB overlap test (obstacles, pickups, power-ups, pads, glass, all floors),
reward share per gate, beatability DP (lane change 0.22 s, recovery 0.45 s, FULL blocked unless a pad precedes it), `[RobotVis]` probe
(projected robot position, on-screen, camera->robot segment vs obstacle boxes). Spawn-source tags (`_spawn_src`) on pickups, obstacles, pads.

Overlap pairs, 120 s per level (L1 / L5 / L10):
- before: 190 / 232 / 275 (total 697)
- after 4fc001f: 4 / 4 / 4 (final code of that commit: L1 5, L5 0)
- after 0598533: 1 / 1 / 3 (total 5). Beat fails 0 at every level.

Causes found and fixed (all in the spawn code):
- `_estimate_obstacle_half_z(FULL)` used 1.55*mul; real hull half is 1.75*mul+0.1 -> pads and gap checks went inside the front of the hull.
- Three ramp coin spawners stacked on the same truck roof (111-186 pick_pick per run). One trail now; the arc stays above the hull (deck 2.5) and clears the pad box.
- Pickups were only checked against obstacles when spawned: later obstacles swallowed queued pickups / power-ups. Gap search now also tests pickups; exact-placed ramp trains re-check.
- Pickups vs LOW gates, pads/ramps, power-ups; pads vs live/queued pickups and power-ups (all new checks).
- Sequences: blockers followed the wanted Z, not the pod's pushed Z (up to z -277); optional ramp sat inside the first pod. Both follow the real Z; obstacles pushed > 45 m back are skipped.
- Roof coin lines floated without a hull when the hull was nudged. They follow the hull Z.
- Pads / gates on UG drop holes and pad-on-pad (L10): `_boost_slot_ok` and `_nudge_clear_of_boosts` now respect holes (3 m / 2+2.5 m margin); the hole picks a free street lane when unforced.
- Intro pack arc started inside the pad (ramp trail arg -58 -> -57).

Reward share: 70% reward group per LOW (jump arc over it) and HIGH (3 run-height pickups under it) gate, also on sky glass. Street gates 67-100% in the last runs
(small samples). UG gates only 6-50% (LOW_UG / HIGH_UG): UG gold comes from the preload plan, not from the gate spawner.
Pickup supply is unchanged: batteries spawned by ~30 s: 153 / 166 / 149 before, 143 / 142 / 146 after.

## 4. Screenshots + robot visibility (QA, 720x1280, `--qa --qa-scan --screenshots --shot-interval=1`, 40 s)
- 171 shots (L1 54, L5 61, L10 56). Floors visited per level: street, neon bridge (floor 1), sky (floor 2), UG.
- Robot (chest) projected at x 330-390, y 664-782 of 720x1280, offscreen 0, hidden 0 in 164 samples per level.
- Occluded samples: L1 1, L5 2, L10 0 -- always a gate in the robot's own lane that the (god-mode) QA bot drives through; not reachable in a normal run.
- Image checks: 0 blank shots, robot ROI contrast OK in all but the bright UG tunnel frames (robot is a dark silhouette on a bright magenta floor), green fraction mean 0.3-0.5%, max 5.8%.

Perf sanity (4fc001f vs final, 2+2 interleaved, 90 s qa-scan): avg fps 122.8 / 123.3 vs 121.8 / 125.1, 1% low 77.0 / 68.8 vs 73.0 / 73.4, longest frames 35-43 ms at UG entry in both (accepted level). No SCRIPT/SHADER errors.

## Residuals
- Magnet-pulled pickups left inside a hull when the magnet ends (audit ignores pulled pickups within 16 m).
- 1 pick_pu left (jump-chain battery vs power-up, deterministic QA jump chain).
- QA intro train pack (`_qa_place_train_pack`) is placed at a fixed Z and can meet shutdown free-lane coins (debug-only).
- UG reward share (see above), hole vs LOW/HIGH gates in the UG stretch not rebalanced.
- Camera sees a HIGH bar or UG gate pass between camera and robot for ~0.3 s right after the robot rolls/slides through it (normal chase-cam behaviour).

## Art list
- Pad/ramp visual vs hull front (the pad is now clear of the hull, check the art overlap with the curved nose).
- Hyperloop pods vs ramp transition (roof deck at y 2.5 vs the arc coins).
- Arc / reward pickup visibility near LOW and HIGH gates (small, dark on the street at distance).
- UG gate and gold readability (purple X gates against the magenta floor hide the dark robot when the camera is behind a gate).
- Sky-glass gate rewards.
