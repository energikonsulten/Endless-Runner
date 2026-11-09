Write-Output "=== docs ==="
@(
  "C:\Users\jimpa\Documents\Endless_Runner\docs\MOBILE_EXPORT.md",
  "C:\Users\jimpa\Documents\Endless_Runner\docs\HANDOFF_MOBILE.md",
  "C:\Users\jimpa\Documents\Endless_Runner\docs\ADMOB.md"
) | ForEach-Object {
  if (Test-Path $_) { "FOUND $_" } else { "MISS $_" }
}
Get-ChildItem "C:\Users\jimpa\Documents\Endless_Runner" -Recurse -Filter "*MOBILE*" -ErrorAction SilentlyContinue |
  Select-Object -First 15 -ExpandProperty FullName

Write-Output "=== godot ==="
@(
  "C:\Users\jimpa\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe",
  "C:\Users\jimpa\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe"
) | ForEach-Object {
  if (Test-Path $_) { "FOUND $_" } else { "MISS $_" }
}

Write-Output "=== keystore note ==="
$ks = Join-Path $env:APPDATA "Godot\keystores\endlessrunner_release.txt"
if (Test-Path $ks) { "FOUND $ks" } else { "MISS $ks" }
Get-ChildItem (Join-Path $env:APPDATA "Godot\keystores") -ErrorAction SilentlyContinue | Select-Object Name,Length

Write-Output "=== java/android ==="
where.exe java 2>$null
where.exe javac 2>$null
if ($env:JAVA_HOME) { "JAVA_HOME=$env:JAVA_HOME" } else { "JAVA_HOME unset" }
if ($env:ANDROID_HOME) { "ANDROID_HOME=$env:ANDROID_HOME" } else { "ANDROID_HOME unset" }
if ($env:ANDROID_SDK_ROOT) { "ANDROID_SDK_ROOT=$env:ANDROID_SDK_ROOT" } else { "ANDROID_SDK_ROOT unset" }
@(
  "$env:LOCALAPPDATA\Android\Sdk",
  "$env:USERPROFILE\AppData\Local\Android\Sdk"
) | ForEach-Object { if (Test-Path $_) { "SDK $_" } }

Write-Output "=== export presets (names only, no secrets) ==="
$ep = "C:\Users\jimpa\Documents\Endless_Runner\export_presets.cfg"
if (Test-Path $ep) {
  Select-String -Path $ep -Pattern '^(name=|export_path=|export_filter=|gradle_build/|architectures/|package/unique_name=|version/)' |
    ForEach-Object { $_.Line }
}
