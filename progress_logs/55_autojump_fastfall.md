# Fas 55 - auto-jump on bridges + fast-fall legs (0.2.11, code 13)

## Auto-jump (root cause)
- `FloorPortal3D._poll_jump_boost_overlap` / `_on_body_entered` / `Player3D._find_claimable_jump_boost` matched RAMP_UP / SKY_RAMP pads by lane + XZ overlap only (Y ignored so a dive still lands on the pad).
- Street pads keep scrolling under the sky glass and over the underground. A player standing on the glass (floor 2, y~3.9) or in the UG (floor -1, y~-8.8) in the same lane was launched when a street pad passed (`RAMP_UP ... floor=2 dy=3.91`, `floor=-1 dy=-8.79`).
- Fix: jump pads only act on a player with `floor_level == 0`. Pads that should launch (street, dy ~ -0.29) still do.
- QA: `[JumpAudit]` logs every jump/launch with its call chain, `UNEXPLAINED_UP` detector, `--qa-bridge-repro` puts a street pad under the glass, `PAD_IGNORED` shows the skipped pad.

## Fast-fall legs
- `CyberRunnerModel.hold_jump_pose` froze the jump clip at 12% (t=0.25 s): feet swapped across the body (sep_foot +0.20 vs -0.20 while running) = crossed legs.
- Now it freezes the crouch tuck of the roll clip (56%, t=1.94 s): feet together, sep_foot -0.12, no cross-over. No new clip.
- QA: `--qa-anim-test` (roll / jump+fast-fall / jump, 0.07 s slow-motion shots), `[Pose]` leg-bone log per shot.

## Seen, not changed
- `_physics_process` reads a stale `is_on_floor()` on the first tick after a jump, clears `is_jumping` and starts the run clip, so a plain jump never shows the jump clip. Left alone (would change every jump visual).
- Jump-chain coins give a small lift on purpose (`CHAIN_BOOST`).
