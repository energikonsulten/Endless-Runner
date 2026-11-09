# Two Floors – Ramp System Progress Log

Follows `Develop docs/start/14_START_PROMPT_TwoFloors.md` + `Develop docs/prompts/13_prompts_TwoFloors_Ramp.md`.  
Style: **Subway Surfers** — ramps up, holes down. No free floor teleport.

---

## PROMPT 1 – Remove Free Switching + Core Ramp Logic

**Status:** Complete

### Changes
- Removed free floor switch from **W/S / swipe up-down**
- Controls now:
  - **A/D / swipe L-R** → lanes
  - **W / swipe up / Space** → **jump only**
  - **S / swipe down** → **roll only** (both floors)
- New `FloorPortal3D` + `FloorRamp3D.tscn` (cyan pad + slope + arrow)
- Player API: `take_ramp_up()` — smooth tween lower → upper
- Always starts / resets / ad-revive on **lower floor**
- Collision mask off during tween (no floor soft-lock)

### How to test
Run → you cannot W to upper. Wait for cyan ramp on a lane → walk into it → rise to upper track.

### Known issues
- None

---

## PROMPT 2 – Upper Floor Drops & Holes

**Status:** Complete

### Changes
- `FloorHole3D.tscn` — orange well + ring + down arrow
- Player `fall_to_lower()` with faster fall ease + landing shake/particles
- Holes spawn on upper deck; lane-biased toward player when on upper
- Fair landing: tween to `floor_y_lower`, re-enable floor mask

### How to test
Take a ramp up → find orange hole → fall cleanly to street.

### Known issues
- Hole is trigger Area (not true geometry gap in StaticBody) — readable and fair

---

## PROMPT 3 – Obstacles + Ramp Integration

**Status:** Complete

### Changes
- Portals root + scroll with world speed / pause / clear
- Obstacle spawn prefers **current player floor**
- HIGH (roll) allowed on both floors (S always rolls)
- Ramp patterns: often block other lanes with FULL/LOW so ramp is escape
- Hardcore: fewer ramps, slightly more holes, obstacle after hole

### How to test
Casual: ramps frequent. Hardcore: scarcer ramps, tighter timing.

### Known issues
- None major

---

## PROMPT 4 – Camera, Feel & Visual Clarity

**Status:** Complete

### Changes
- FOV kick on ramp / fall (`ramp_fov_kick`)
- Floor camera follow retained
- Ramp: cyan glow + warn pulse; Hole: orange warn pulse
- Particles + SFX on ramp/fall; banners `UPPER TRACK!` / `DROP!` / `RAMP AHEAD!`
- Near-miss still works both floors

### How to test
Hit ramp → FOV pop + cyan particles; fall hole → shake + orange FX.

### Known issues
- None

---

## PROMPT 5 – Spawner Balance + Final Integration

**Status:** Complete

### Changes
- Casual: `ramp_interval ≈ 0.9× base`, first ramp ~3.5s
- Hardcore: ramps ~1.45× rarer, holes a bit tighter
- Post-15 density also stretches ramp interval slightly
- Coins/power-ups still dual-floor; power-ups/score/modes/themes intact
- Hint text updated for ramp system

### Final status

| Feature | Status |
|---------|--------|
| No free floor switch | OK |
| Ramp up | OK |
| Hole down | OK |
| Both floors obstacles | OK |
| Casual / Hardcore cadence | OK |
| Camera + juice | OK |

### Controls (final)
| Input | Action |
|-------|--------|
| A/D / swipe L-R | Lane |
| W / swipe up | Jump |
| S / swipe down | Roll |
| Walk onto cyan ramp | Upper floor |
| Walk into orange hole | Lower floor |

---

### Smoke test (2026-08-03)
- Game3D: `ramps=on`, casual mode, no SCRIPT ERROR (err empty)
- Death/ads path still OK

**Two-floors ramp system finished.**
