# Fas 54 - neon bridge camera + UG coin spawn (0.2.10, code 12)

## Neon bridges / lime pads
- The camera no longer reacts to bridges or pads. Removed the pad sideways nudge, lift and solid push from `Player3D.gd`; the chase pose is lane bias (max 0.16 m) + shake only.
- Bridge and lime-pad parts fade instead: alpha 1.0 at 4 m from the lens down to 0.15 at 1 m, glow dims faster (`fade^2`). One shared shader and cached materials (`SkyPlatform3D.neon_fade_material`), also used by boost/ramp pads in `FloorPortal3D.gd`.
- QA: `ScreenshotCapture` logs `[CamCheck]` (camera x offset vs player, robot in frame). Max |dx| = 0.160 m (the lane bias), residual <= 0.004 m. Max lime-green share of a frame ~11.5% (3 runs, 65-69 shots each, none above 20%).

## UG gold
- Before: `_ug_coin_lead()` decided gold only 8-15 m ahead, so it popped in near the player.
- Now: timed waves are decided at `obstacle_spawn_z` (-84), two entry waves at z -40 / -62 (inside the entry gate zone). Same Z scroll speed as the obstacles; jobs keep their Z while queued (HEAVY_SPAWN_CAP unchanged).
- Wave gap spreads the ~50 coins over the window in which a coin at -84 can still be reached (`timer - 0.45 - 84/speed`). Target 50 and value 2 unchanged.
- No overlap: coins are rejected inside any UG obstacle (or queued FULL hull); obstacle clusters skip lanes where gold was just decided.
- QA logs: `[UGCoin] decided/realized z`, `[UGObs] decided z`, `[UGAudit] coin-in-obstacle hits`, `[UGShot]` coin distance per screenshot.
- Finding (not changed): `_nudge_clear_of_boosts` ignores the floor, so UG obstacles in a lane with a street boost pad are pushed to z -150..-280 instead of -84. Obstacle behaviour was left as is.
