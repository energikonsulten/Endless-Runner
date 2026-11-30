# 0.3.0-a D: review of the AdMob export plugin's build.gradle patch (poingstudios v5.1.0)

Source reviewed: `addons/admob/internal/exporters/android/export_plugin.gd` (from the verified zip, unmodified).

## What the plugin does on Android export (`_export_begin`)
1. Errors out unless the preset has `gradle_build/use_gradle_build=true` (release preset: on; debug preset: off).
2. `_patch_android_gradle_file()` (every export, debug and release), idempotent (skips if the exclude line already exists). It appends this to `res://android/build/build.gradle`:
```gradle
// Added by Poing Godot AdMob Plugin to support GMA Next-Gen SDK
configurations.configureEach {
    exclude group: "com.google.android.gms", module: "play-services-ads"
    exclude group: "com.google.android.gms", module: "play-services-ads-lite"
    resolutionStrategy.force "androidx.browser:browser:1.8.0"
}
```
   It only appends text. Our `dependencies { constraints { ... } }` block (protobuf-javalite 3.25.5, okio/okio-jvm 3.4.0, UMP 4.0.0, guava 33.7.2-android) is not touched. `browser:1.8.0` is the same version ads-mobile-sdk 1.4.0 already asks for. Neither play-services-ads nor play-services-ads-lite is in our graph (qa/deps_030a.txt), so the excludes change nothing.
3. `_patch_android_r8()`: **release only, and only if** `admob/general/android/enable_r8_optimization == true`. If enabled it would prepend a `buildscript { classpath 'com.android.tools:r8:8.8.27' }` block, set `minifyEnabled true` and write proguard rules. We keep **`enable_r8_optimization=false`**, set explicitly in project.godot, so none of this runs. The Godot template's release buildType has no `minifyEnabled`, so R8/minify stays **off**.
4. Manifest: adds `<meta-data com.google.android.gms.ads.APPLICATION_ID>` from `admob/general/android/app_id`, which is set to Google's TEST App ID `ca-app-pub-3940256099942544~3347511713`. The ads AAR merges INTERNET, ACCESS_NETWORK_STATE and AD_ID.

## Related risk (separate from build.gradle)
`addons/admob/admob.gd::_enter_tree` calls `BinaryInstaller.install_missing_binaries_sync()`. With `DisplayServer == headless`, it downloads any platform binaries that are missing from GitHub. `addons/admob/ios/bin/package.gd` is missing, so a **headless** editor or export would try to download the iOS zip. Director's decision 2a: never export with `--headless`, and leave the plugin untouched.
