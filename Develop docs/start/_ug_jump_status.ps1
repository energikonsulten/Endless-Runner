$root = "C:\Users\jimpa\Documents\Endless_Runner"
Write-Output "=== newest sessions ==="
Get-ChildItem (Join-Path $root "screenshots") -Directory -ErrorAction SilentlyContinue |
  Sort-Object LastWriteTime -Descending | Select-Object -First 4 |
  ForEach-Object {
    $n = (Get-ChildItem $_.FullName -Filter "*.png" -EA SilentlyContinue | Measure-Object).Count
    "$($_.Name)|$($_.LastWriteTime.ToString('s'))|png=$n"
  }
Write-Output "=== file mtimes ==="
@("scripts\main\Game3D.gd","scenes\main\Game3D.tscn","scripts\player\Player3D.gd","scenes\player\Player3D.tscn") | ForEach-Object {
  $p = Join-Path $root $_
  if (Test-Path $p) { $i=Get-Item $p; "$($_)|$($i.LastWriteTime.ToString('s'))|$($i.Length)" } else { "$_|MISSING" }
}
Write-Output "=== ug_jump shots in newest ==="
$s = Get-ChildItem (Join-Path $root "screenshots") -Directory | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($s) {
  Write-Output ("session=" + $s.Name)
  Get-ChildItem $s.FullName -Filter "*ug_jump*" -EA SilentlyContinue | ForEach-Object { $_.Name }
  Get-ChildItem $s.FullName -Filter "*ug*" -EA SilentlyContinue | Select-Object -First 20 | ForEach-Object { $_.Name }
}
Write-Output "DONE"
