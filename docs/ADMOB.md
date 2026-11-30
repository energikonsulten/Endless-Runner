# AdMob (0.3.0-a, phase A: rewarded only, TEST ads)

Plugin: poingstudios godot-admob-plugin **v5.1.0** (`addons/admob/`, from the verified zips; Android
`addons/admob/android/bin/` = only `ads/` + `package.gd`). No banner, no mediation, no Firebase.
Plan: `docs/drafts/ads_030_implementation_plan.md`.

## Switches (`autoload/AdManager.gd`)
| Setting | Default | Meaning |
|---|---|---|
| `use_mock` | **true** | Kill-switch. true = mock (no plugin or network calls). A normal build makes no ad requests. |
| debug override | off | Only a **debug** build may use real (test) ads: `--qa` on the command line, or ProjectSettings `cyber_runner/ads/debug_real_ads=true` (never committed). Ignored in release. |
| `rewarded_only` | **true** | Phase A: interstitial never shows. |
| `ads_revenue_offdevice_enabled` | **false** | Privacy gate: `on_ad_paid` writes only to `user://ads_revenue.log`. |

Real ads also need Android plus the native plugin singleton. Desktop/editor always uses the mock.

## IDs
- Google's public **test** IDs only (debug builds / `--qa`): App `ca-app-pub-3940256099942544~3347511713`,
  rewarded `ca-app-pub-3940256099942544/5224354917`, interstitial `ca-app-pub-3940256099942544/1033173712`.
- App ID for the manifest: `admob/general/android/app_id` (test ID in project.godot).
- **Real IDs are never in the repo.** At release they are injected into ProjectSettings
  `cyber_runner/ads/android_rewarded_unit_id` / `..._interstitial_unit_id` (plus the real App ID) from a
  gitignored config on the build PC. Missing -> mock fallback (game runs as in 0.2.17).

## Flow (plan sections 1-3)
UMP `consent_information.update` -> consent form only if REQUIRED -> `MobileAds.initialize` only when status is
OBTAINED/NOT_REQUIRED -> preload rewarded. Rewarded: Casual only (continue + double coins, double 1x/run);
Hardcore has no rewarded at all. Interstitial (when `rewarded_only=false`): runs >= 3 AND >= 180 s since the last
fullscreen or revive AND never the first run, shown only at retry/menu. Settings shows "Privacy options" when UMP
requires it. Counters live in `user://ads_state.cfg`.

## Build notes
- Gradle constraints (rule 9) live in `android/build/build.gradle` (gitignored); see `qa/build_gradle_030a.diff`.
- `enable_r8_optimization=false`. Release export must use Gradle build.
- **Never export or open the editor with `--headless`**: the plugin auto-downloads missing platform binaries.
- QA: `--selftest-ads` (debug) checks interstitial rules and the K1/K3/K4/K5 guards.
