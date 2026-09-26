# Fas 46 — 3× batteries on neon bridges

Jimmy, each lime neon step now places 6 batteries instead of 2. A full 4-step bridge goes from 8 batteries to 24. Street, truck, and sky battery density, the +1% cell, drain, underground (coins only), coins, obstacles, power-ups, modes, the robot, and audio were not changed. Nothing was pushed.

The spawn still uses the Fas 45 heavy queue (`HEAVY_SPAWN_CAP` 2). Extra cells are spread along that step's random lane, clear of the chain-peak battery, the gold coin on the pad, other pickups, and obstacle hulls. `_pickup_rival_occupies_slot` still runs. Lane zigzag is unchanged.

---

## Batteries per bridge

Before, from the spawn calls (one chain-step peak + one landing, no rival rejection at pad length ~10 m): **2 per step, 8 per 4-step bridge**.

After, QA log (not `--perf`, so the line is printed):

```
[Game3D] neon bridge batteries per_step=[6, 6, 6, 6] total=24 was_per_step=2 lanes=[0, 1, 2, 1] pad=10.1 gap=4.6
```

Same line again later in the 40 s run (`lanes=[0, 1, 2, 1]`). **6 per step, 24 per bridge.** The peak keeps `chain_step` and value 2 (jump boost, not stacked). The five landings are value 1, so recharge stays +1% per cell.

Sky glass is still climb 6 / bridge line 6–7. Truck and street knobs were not edited.

---

## Perf

`godot --path . -- --qa --perf --qa-seconds=90 --qa-scan`

Final code, log `user://perf_20260926_124444.csv`:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=9457 avg_fps=105.08 low1_fps=49.55 spikes=10 nodes_first=2861 nodes_last=3019 orphans_last=0`

**Spikes after boot: 10.** Target was <=5. Not met.

Same machine, same command, Fas 45 code restored for one run (`perf_20260926_124712.csv`): **spikes=8**, avg 106.43 fps, 1% low 53.12. Fas 45 on 2026-09-24 was spikes=2 at a 64 fps lock. Today both builds sit near 105 fps and already hitch on underground entry (~90 ms), the hole (~86 ms), and the jump-chain frame (~54 ms) with the old 2-per-step spawn. Chain frames still instantiate at most 2 `battery_pickup_v2.glb` nodes (the cap). The bridge change did not add a new hitch class beyond that band.

Orphans at end: 0. Test save only (`[SaveManager] TEST save — real file not opened`).

Real `%APPDATA%\Godot\app_userdata\Endless Runner\endless_runner_save.cfg` after every run:

| | |
|---|---|
| Bytes | 897 |
| mtime | 2026-09-26T12:16:01 |
| SHA256 | `F032877EC7B1A8EF37E7D9BC9E96FC5197F5963DEE4D6F2E6C6A45DBFAD4ADA1` |

Unchanged from before this phase's tests.

---

## Screenshots and selftest

`godot --path . -- --qa --screenshots --qa-seconds=40` exit 0. 23 shots in `screenshots/session_2026-09-26_124946/`. `shot_0010` is the jump-chain banner with a battery and the green steps ahead. `shot_0004` is the camera in the lime pad. Not committed.

`--selftest-hit` without `--qa`: `SELFTEST_HIT_OK`, exit 0, death path, test save.

---

## AAB

Preset `Android Release`: version name `0.2.2`, version code `4`. Debug preset name `0.2.2-debug`, code 4. `export_presets.cfg` is gitignored and was not staged. Manifest inside the bundle contains `0.2.2` and not `0.2.1` or `0.2.0`.

`builds/EndlessRunner-release-0.2.1-code3.aab` was already the backup and was not rewritten.

| | |
|---|---|
| SHA256 (unchanged) | `DC7CBF387C1F2DC089A906AF9FDAD8EB4589D798B0559E905BF7A49FCD143ABA` |

```
godot --headless --path . --export-release "Android Release" builds/EndlessRunner-release.aab
```

Godot printed `[ DONE ] export` and then sat with the Gradle daemon. The zip was already valid, so only that export Godot (pid 23172) and the Gradle daemon it started (java pid 22036) were killed. The editor Godot (no args, pid 20188) was left running.

| | |
|---|---|
| Path | `builds/EndlessRunner-release.aab` |
| Bytes | 131,754,732 |
| Size | **125.65 MB** |
| SHA256 | `35F3EA7A8D0A5F866A717C39576258A087780C6B958E346FBA6C79DAFB078E05` |
| Zip entries | 486 |
| Signature | `META-INF/ENDLESSR.SF`, `ENDLESSR.RSA`, `MANIFEST.MF` |
| Native | `base/lib/arm64-v8a/libgodot_android.so` and `libc++_shared.so` |

---

## Git

Local commit only. Not pushed. Staged list is the two paths below. Not staged: `export_presets.cfg`, keystores, `builds/`, `screenshots/`, `android/`, `.godot/`, the AAB, or the real save.

---

## Files touched

| Path | What |
|---|---|
| `scripts/main/Game3D.gd` | 6 batteries per neon step (was 2), even spacing, heavy queue unchanged |
| `export_presets.cfg` | version 0.2.2 / code 4 (not committed) |
| `builds/EndlessRunner-release.aab` | Signed release (not committed) |
| `screenshots/session_2026-09-26_124946/` | QA shots (not committed) |
| `progress_logs/46_bridge_batteries_x3.md` | This report |
