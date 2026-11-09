$root = "C:\Users\jimpa\Documents\Endless_Runner"
@(
  "assets\models\speedboost_pickup.glb",
  "assets\audio\sfx_speedboost_whoosh.ogg",
  "assets\audio\sfx_speedboost_end.ogg"
) | ForEach-Object {
  $p = Join-Path $root $_
  if (Test-Path $p) {
    $i = Get-Item $p
    "FOUND $_ $($i.Length)"
  } else { "MISS $_" }
}
Get-ChildItem (Join-Path $root "assets\models") -Filter "*speed*" -Recurse -EA SilentlyContinue |
  ForEach-Object { $_.FullName.Replace($root + "\", "") }
Write-Output "DONE"
