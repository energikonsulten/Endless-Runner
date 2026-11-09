$root = "C:\Users\jimpa\Documents\Endless_Runner"
@(
  "assets\models\battery_pickup.glb",
  "assets\audio\sfx_battery_pickup.ogg",
  "assets\audio\sfx_battery_low_warn.ogg",
  "assets\powerups\battery.glb",
  "assets\audio\battery.wav"
) | ForEach-Object {
  $p = Join-Path $root $_
  if (Test-Path $p) {
    $i = Get-Item $p
    "FOUND $_ $($i.Length) $($i.LastWriteTime.ToString('s'))"
  } else {
    "MISS $_"
  }
}
Write-Output "=== models battery* ==="
Get-ChildItem (Join-Path $root "assets\models") -Filter "*battery*" -Recurse -EA SilentlyContinue |
  ForEach-Object { $_.FullName.Replace($root + "\", "") }
Write-Output "=== audio battery* ==="
Get-ChildItem (Join-Path $root "assets\audio") -Filter "*battery*" -EA SilentlyContinue |
  ForEach-Object { $_.Name + " " + $_.Length }
$sess = Join-Path $root "screenshots\session_2026-09-19_194228"
if (Test-Path $sess) {
  $n = (Get-ChildItem $sess -Filter "*.png" -EA SilentlyContinue | Measure-Object).Count
  "session shots=$n"
} else { "session MISSING" }
Write-Output "DONE"
