$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

$proj = "C:\Users\jimpa\Documents\Endless_Runner"
$godot = "C:\Users\jimpa\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"
$out = Join-Path $proj "builds\EndlessRunner-release.aab"
$sdk = Join-Path $env:LOCALAPPDATA "Android\Sdk"
$java = "C:\Program Files\Microsoft\jdk-17.0.20.8-hotspot"

$env:JAVA_HOME = $java
$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk
$env:Path = "$java\bin;$sdk\platform-tools;$sdk\cmdline-tools\latest\bin;$env:Path"

New-Item -ItemType Directory -Force -Path (Join-Path $proj "builds") | Out-Null
if (Test-Path $out) {
  Remove-Item $out -Force
  "Removed old AAB"
}

"Godot: $godot"
"Project: $proj"
"Output: $out"
"JAVA_HOME=$env:JAVA_HOME"
"ANDROID_HOME=$env:ANDROID_HOME"

Set-Location $proj
"Importing..."
& $godot --path $proj --headless --import
"Import exit=$LASTEXITCODE"

"Exporting Android Release AAB..."
& $godot --path $proj --headless --export-release "Android Release" $out
"Export exit=$LASTEXITCODE"

if (Test-Path $out) {
  $fi = Get-Item $out
  "OK AAB $($fi.FullName) size=$($fi.Length) bytes mtime=$($fi.LastWriteTime)"
} else {
  "FAIL AAB missing"
  "Listing builds:"
  Get-ChildItem (Join-Path $proj "builds") -ErrorAction SilentlyContinue | Format-Table Name,Length,LastWriteTime -AutoSize
}
"DONE export"
