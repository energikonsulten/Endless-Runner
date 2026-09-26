# Fas 46b — About 50 gold coins per underground visit

Jimmy, every underground visit now places 50 gold coins, spread from the drop until about 0.8 s before auto-surface. Neon-bridge batteries stay at 6 per step. Underground length, underground obstacles, zero drain, coin value 2, and street/bridge coins were not changed. Nothing was pushed.

Gold discs stay off the heavy queue (`HEAVY_SPAWN_CAP` is still only FULL tubes, ramps, battery GLBs, and speedboosts). Each coin still goes through `_pickup_blocked_by_obstacle` and the gold-vs-battery slot check. Lines sit on an open lane. Arcs step to a neighbour only after a gap longer than a lane change (0.28 s). Jump arcs are run height, peak, run height.

---

## Coins per visit

Before, three casual QA visits (`--qa --qa-seconds=55`, exit log, one visit each). Cumulative counter starts at 0, so the exit total is the visit:

| Visit | Coins spawned |
|---|---|
| 1 | 21 |
| 2 | 14 |
| 3 | 18 |

**Before: min 14, avg 17.7.** Batteries underground stayed 0.

After, same command, three visits, then one more on the final log line:

```
[Game3D] UG visit coins spawned=50 target=50
[Game3D] UG batteries spawned=0 UG coins spawned=50
```

All four visits printed **50**. **After: min 50, avg 50.**

The 50th coin landed with time left on the stretch:

```
[Game3D] UG visit coins full timer_left=0.80 spawned=50
```

Enter still logs 4 coins (the first line only). The rest are placed on a timer across the 15 s, not in one burst. `UG drain=0` on enter and exit. Street log unchanged: `battery spawn street interval=2.4 chance=0.42`. A neon bridge in the same runs was still `per_step=[6, 6, 6, 6] total=24`.

---

## Perf

`godot --path . -- --qa --perf --qa-seconds=90 --qa-scan`

Final code, log `user://perf_20260926_132724.csv`:

`[PerfLogger] DONE reason=qa-seconds run_s=90.0 frames=9607 avg_fps=106.74 low1_fps=53.02 spikes=7 nodes_first=2861 nodes_last=2762 orphans_last=0`

**Spikes after boot: 7.** Target was <=5. Not met.

Fas 46 on this machine the same day, before this coin change (`perf_20260926_124444.csv`), was **spikes=10**. The seven frames are the same classes as that run, not a new coin-burst hitch:

| t (s) | ms | What spawned |
|---|---|---|
| 23.6 | 65 | Neon-bridge step (2 battery GLBs, the heavy cap, plus pad coins) |
| 40.6 | 73 | Underground entry. Fas 46 was 74 ms on this frame with no coin scenes named. This run names 5 gold discs on that same frame. |
| 41.9 | 36 | `+5` nodes, no scene file. Same row existed in Fas 46 (44 ms). |
| 44.9 | 34 | `+6` nodes, no scene file. Same row existed in Fas 46 (39 ms). |
| 45.5 | 133 | Street ramp + FULL after surfacing |
| 71.6 | 71 | Second neon-bridge step |
| 92.5 | 79 | Underground hole (`FloorHole3D`) |

Orphans at end: 0. Test save only (`[SaveManager] TEST save — real file not opened`).

Real `%APPDATA%\Godot\app_userdata\Endless Runner\endless_runner_save.cfg` after every run:

| | |
|---|---|
| Bytes | 897 |
| mtime | 2026-09-26T12:16:01 |
| SHA256 | `F032877EC7B1A8EF37E7D9BC9E96FC5197F5963DEE4D6F2E6C6A45DBFAD4ADA1` |

Unchanged from before this add-on.

---

## Screenshots and selftest

`godot --path . -- --qa --screenshots --qa-seconds=40` exit 0. 23 shots in `screenshots/session_2026-09-26_133154/`. `shot_0013` is the drop with gold coins ahead in the open lanes. `shot_0017` is a four-coin line on the open right lane while battery stays at 81% (drain still frozen). Not committed.

`--selftest-hit` without `--qa`: `SELFTEST_HIT_OK`, exit 0, test save, real file not opened.

---

## AAB

Preset `Android Release` was already version name `0.2.2`, version code `4` from Fas 46. It was not edited. `export_presets.cfg` is gitignored and was not staged. `base/manifest/AndroidManifest.xml` inside the new bundle contains `versionName` `0.2.2` and does not contain `0.2.1` or `0.2.0`.

`builds/EndlessRunner-release-0.2.1-code3.aab` was not rewritten.

| | |
|---|---|
| SHA256 (unchanged) | `DC7CBF387C1F2DC089A906AF9FDAD8EB4589D798B0559E905BF7A49FCD143ABA` |
| Bytes | 131,751,230 |
| mtime | 2026-09-24T22:25:20 |

```
godot --headless --path . --export-release "Android Release" builds/EndlessRunner-release.aab
```

Godot printed `[ DONE ] export`. The zip was already valid. No Gradle daemon was left running. The editor Godot (no args, pid 20188) was left running.

| | |
|---|---|
| Path | `builds/EndlessRunner-release.aab` |
| Bytes | 131,758,183 |
| Size | **125.66 MB** |
| SHA256 | `8007C9C8B8C22B5F77AEE1F48679F16D3CEA341D07092D8AE220B4FA8380EA70` |
| Zip entries | 486 |
| Signature | `META-INF/ENDLESSR.SF`, `ENDLESSR.RSA`, `MANIFEST.MF` |
| Native | `base/lib/arm64-v8a/libgodot_android.so` and `libc++_shared.so` |

Both the Fas 46 bridge-battery change and this underground-coin change are in that bundle.

---

## Git

Local commit only. Not pushed. Staged list is the two paths below. Not staged: `export_presets.cfg`, keystores, `builds/`, `screenshots/`, `android/`, `.godot/`, the AAB, or the real save.

Commit: `f729b338736ff3a540c7a0dd86ca3ddabe1cd98e`

---

## Files touched

| Path | What |
|---|---|
| `scripts/main/Game3D.gd` | Underground visit scheduler: 50 gold coins, value 2, lines/arcs, overlap check kept, discs not queued |
| `progress_logs/46b_ug_coins_50.md` | This report |
| `builds/EndlessRunner-release.aab` | Signed release rebuilt (not committed) |
| `screenshots/session_2026-09-26_133154/` | QA shots (not committed) |
