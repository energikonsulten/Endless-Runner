Add-Type -AssemblyName System.Drawing
$srcDir = "C:\Users\jimpa\Documents\Endless_Runner\screenshots\session_2026-09-06_190308"
$outDir = "C:\Users\jimpa\Documents\Endless_Runner\assets\ui\store\screenshots"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

$picks = @(
  @{ Src = "shot_0002_t22s_auto_Game3D_L1_street_city.png"; Dest = "shot_01_street.png" },
  @{ Src = "shot_0003_t24s_train_Game3D_L1_train_city.png"; Dest = "shot_02_train.png" },
  @{ Src = "shot_0006_t31s_sky_Game3D_L1_sky_city.png"; Dest = "shot_03_sky.png" },
  @{ Src = "shot_0009_t37s_auto_Game3D_L1_street_city.png"; Dest = "shot_04_street_action.png" },
  @{ Src = "shot_0011_t44s_ug_enter_Game3D_L1_ug_city.png"; Dest = "shot_05_underground.png" },
  @{ Src = "shot_0012_t46s_level_2_Game3D_L2_ug_city.png"; Dest = "shot_06_underground_l2.png" }
)

$footerCrop = 22
$targetW = 1080
$targetH = 1920

foreach ($pick in $picks) {
  $srcPath = Join-Path $srcDir $pick.Src
  $dstPath = Join-Path $outDir $pick.Dest
  $src = [System.Drawing.Image]::FromFile($srcPath)
  $cropH = $src.Height - $footerCrop
  # restore 9:16 after footer crop by trimming sides
  $needW = [int][Math]::Round($cropH * 9.0 / 16.0)
  if ($needW -gt $src.Width) { $needW = $src.Width }
  $xOff = [int](($src.Width - $needW) / 2)
  $rect = New-Object System.Drawing.Rectangle($xOff, 0, $needW, $cropH)
  $cropped = New-Object System.Drawing.Bitmap($needW, $cropH)
  $g1 = [System.Drawing.Graphics]::FromImage($cropped)
  $g1.DrawImage($src, (New-Object System.Drawing.Rectangle(0,0,$needW,$cropH)), $rect, [System.Drawing.GraphicsUnit]::Pixel)
  $g1.Dispose()
  $src.Dispose()

  $out = New-Object System.Drawing.Bitmap($targetW, $targetH)
  $g2 = [System.Drawing.Graphics]::FromImage($out)
  $g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g2.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $g2.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g2.DrawImage($cropped, 0, 0, $targetW, $targetH)
  $g2.Dispose()
  $cropped.Dispose()

  $out.Save($dstPath, [System.Drawing.Imaging.ImageFormat]::Png)
  $len = (Get-Item $dstPath).Length
  Write-Output ("{0} {1}x{2} {3} bytes" -f $pick.Dest, $out.Width, $out.Height, $len)
  $out.Dispose()
}
Write-Output "DONE"
Get-ChildItem $outDir | Select-Object Name, Length | Format-Table -AutoSize
