Get-Content -Path "C:\Users\jimpa\terminals\446220.txt" -Tail 30
Write-Output "===="
$a = "C:\Users\jimpa\Documents\Endless_Runner\builds\EndlessRunner-release.aab"
if (Test-Path $a) {
  $i = Get-Item $a
  "AAB $($i.FullName)"
  "BYTES $($i.Length)"
  "SIZE_MB $([math]::Round($i.Length/1MB,2))"
  "MTIME $($i.LastWriteTime)"
} else { "AAB missing" }
Get-Process -Name "Godot*","java" -ErrorAction SilentlyContinue | Select-Object Name,Id | Format-Table -AutoSize
