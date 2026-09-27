# Fas 52b: central print gate under --perf (standard for all perf measurements)

Date: 2026-09-27 (Europe/Stockholm)

## Background
Fas 52 showed that captured stdout (a redirected console) turns every game `print()` into a
30–150 ms frame stall. Before this change, perf numbers depended on whether stdout was captured,
and on a scattered set of `if not --perf` checks in Game3D.gd.

## Rule (permanent)
**Under `--perf`, ALL game prints are switched off in code through ONE central gate.**

- Every `print()` and `push_warning()` in `scripts/` and `autoload/` goes through
  `Log.p(...)` / `Log.w(...)` (`scripts/systems/Log.gd`, `class_name Log`).
- `Log.quiet()` is true when the user args contain `--perf` (cached after the first call).
  When it is true, `Log.p` and `Log.w` return immediately.
- Otherwise they behave like `print` / `push_warning`: args are concatenated with `str()`, no separator.
- The only exception is PerfLogger's own lines (`ON`, `run active`, `DONE`), which are printed
  directly so the harness can read `DONE`. PerfLogger's CSV writing is unchanged.
- `push_error` stays ungated, because real errors must always be visible.
- **New code must never call `print()` / `push_warning()` directly in scripts/ or autoload/.
  Use `Log.p()` / `Log.w()`.**
  Check: `git grep -nP "(?<![\w.])(print|push_warning)\(" -- scripts autoload`
  should only match Log.gd and PerfLogger.gd.
- Perf measurements are valid whether or not stdout is captured. Standard command:
  `godot --path . -- --qa --perf --qa-seconds=90 --qa-scan`
- Existing per-line `--perf` checks in Game3D.gd are left in place. They are redundant now but harmless.

## Change
- New file: `scripts/systems/Log.gd`.
- Mechanical replacement in 33 files: 217 `print(` → `Log.p(` and 24 `push_warning(` → `Log.w(`.
- No gameplay logic was touched.

## Verification (bbf8d99 + this change, GTX 1070, Windows)
- `--selftest-hit`: `SELFTEST_HIT_OK`, 0 SCRIPT ERROR, 0 Parse Error. Prints are still shown.
- Normal `--qa --screenshots --qa-seconds=22`: 156 output lines (all game prints present),
  `[Game3D] revive pads=4 steps=4`, 0 SCRIPT ERROR.
- `--qa --perf --qa-seconds=90 --qa-scan` with **stdout captured**, 2 runs.
  stdout contained only the engine banner and the 3 PerfLogger lines, with 0 game prints.
  - Run 1: avg 105.77 fps, 1% low 58.70. Spikes >33 ms after 5 s: 3 (37.2 / 38.8 / 37.9 ms,
    during UG entry and a FloorHole spawn).
  - Run 2: avg 107.91 fps, 1% low 68.82. Spikes >33 ms after 5 s: 1 (35.2 ms, UG).
  - No print-stall spikes (in Fas 52 with capture: 30–150 ms stalls). The remaining spikes are
    content/streaming spikes of 35–39 ms, the same level as uncaptured runs in Fas 52.

## Release
0.2.8 (versionCode 10) was exported from bbf8d99 **before** this change and is not re-exported.
The gate is in git only.