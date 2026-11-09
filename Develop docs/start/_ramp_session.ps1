$root = "C:\Users\jimpa\Documents\Endless_Runner"
Write-Output "=== newest sessions ==="
Get-ChildItem (Join-Path $root "screenshots") -Directory |
  Sort-Object LastWriteTime -Descending | Select-Object -First 4 |
  ForEach-Object {
    $n = (Get-ChildItem $_.FullName -Filter "*.png" -EA SilentlyContinue | Measure-Object).Count
    "$($_.Name)|$($_.LastWriteTime.ToString('s'))|png=$n"
  }
$s = Get-ChildItem (Join-Path $root "screenshots") -Directory | Sort-Object LastWriteTime -Descending | Select-Object -First 1
Write-Output ("=== newest=" + $s.Name + " ===")
Get-ChildItem $s.FullName -Filter "*.png" | Sort-Object Name | ForEach-Object { $_.Name }
Write-Output "=== mtimes ==="
@("scripts\main\Game3D.gd","scenes\main\Game3D.tscn","scripts\player\Player3D.gd") | ForEach-Object {
  $p = Join-Path $root $_
  if (Test-Path $p) { $i=Get-Item $p; "$($_)|$($i.LastWriteTime.ToString('s'))" } else { "$_|MISSING" }
}
Write-Output "DONE"
