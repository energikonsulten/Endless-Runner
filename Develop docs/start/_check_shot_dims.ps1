Add-Type -AssemblyName System.Drawing
$dir = "C:\Users\jimpa\Documents\Endless_Runner\screenshots\session_2026-09-06_190308"
$files = @(
  "shot_0002_t22s_auto_Game3D_L1_street_city.png",
  "shot_0003_t24s_train_Game3D_L1_train_city.png",
  "shot_0006_t31s_sky_Game3D_L1_sky_city.png",
  "shot_0009_t37s_auto_Game3D_L1_street_city.png",
  "shot_0011_t44s_ug_enter_Game3D_L1_ug_city.png",
  "shot_0012_t46s_level_2_Game3D_L2_ug_city.png"
)
foreach ($f in $files) {
  $p = Join-Path $dir $f
  $img = [System.Drawing.Image]::FromFile($p)
  Write-Output ("{0} {1}x{2} {3}" -f $f, $img.Width, $img.Height, (Get-Item $p).Length)
  $img.Dispose()
}
