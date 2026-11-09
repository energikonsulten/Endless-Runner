# Quick PC-lank check — no secrets
Write-Output "=== grok ==="
Get-CimInstance Win32_Process -Filter "name='grok.exe'" | ForEach-Object {
  "$($_.ProcessId)|$($_.CommandLine)"
}
Write-Output "=== godot ==="
Get-CimInstance Win32_Process -Filter "name='Godot_v4.7.1-stable_win64.exe'" | ForEach-Object {
  "$($_.ProcessId)|$($_.CommandLine.Substring(0,[Math]::Min(120,$_.CommandLine.Length)))"
}
Get-CimInstance Win32_Process -Filter "name='Godot_v4.7.1-stable_win64_console.exe'" | ForEach-Object {
  "$($_.ProcessId)|$($_.CommandLine.Substring(0,[Math]::Min(160,$_.CommandLine.Length)))"
}
Write-Output "=== screenshotcapture ==="
Get-CimInstance Win32_Process | Where-Object { $_.Name -match 'Screenshot|start_qa' -or ($_.CommandLine -and $_.CommandLine -match 'ScreenshotCapture|start_qa') } |
  ForEach-Object { "$($_.ProcessId)|$($_.Name)|$($_.CommandLine)" }
Write-Output "=== newest sessions ==="
Get-ChildItem "C:\Users\jimpa\Documents\Endless_Runner\screenshots" -Directory -ErrorAction SilentlyContinue |
  Sort-Object LastWriteTime -Descending | Select-Object -First 3 |
  ForEach-Object { "$($_.Name) $($_.LastWriteTime)" }
Write-Output "=== aab ==="
$aab = "C:\Users\jimpa\Documents\Endless_Runner\builds\EndlessRunner-release.aab"
if (Test-Path $aab) { $i=Get-Item $aab; "AAB $($i.Length) $($i.LastWriteTime)" } else { "AAB missing" }
Write-Output "=== jeff prompts ==="
Get-ChildItem "C:\Users\jimpa\Documents\Endless_Runner\Develop docs\start\_jeff_run*.txt" -ErrorAction SilentlyContinue |
  Sort-Object LastWriteTime -Descending | Select-Object -First 5 |
  ForEach-Object { "$($_.Name) $($_.LastWriteTime)" }
Write-Output "DONE"
