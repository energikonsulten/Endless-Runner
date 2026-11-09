$root = "C:\Users\jimpa\Documents\Endless_Runner"
$sess = Join-Path $root "screenshots\session_2026-09-18_192453"
Write-Output "=== session ==="
if (Test-Path $sess) {
  $pngs = Get-ChildItem $sess -Filter "*.png" | Sort-Object Name
  Write-Output ("count=" + $pngs.Count)
  $pngs | ForEach-Object { $_.Name }
} else {
  Write-Output "MISSING"
  Get-ChildItem (Join-Path $root "screenshots") -Directory | Sort-Object LastWriteTime -Descending | Select-Object -First 3 | ForEach-Object { $_.Name + " " + $_.LastWriteTime }
}
Write-Output "=== git diff names ==="
Push-Location $root
git diff --name-only 2>$null
git status -sb -- "scripts/main/Game3D.gd" "scenes/main/Game3D.tscn" 2>$null
Pop-Location
Write-Output "DONE"
