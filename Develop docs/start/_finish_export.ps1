# Stop hung headless export Godot only (keep editor PID 27692)
Get-CimInstance Win32_Process -Filter "name='Godot_v4.7.1-stable_win64_console.exe'" | ForEach-Object {
  if ($_.CommandLine -match 'export-release') {
    "Killing hung export Godot PID $($_.ProcessId)"
    Stop-Process -Id $_.ProcessId -Force
  }
}
Start-Sleep -Seconds 2
$a = "C:\Users\jimpa\Documents\Endless_Runner\builds\EndlessRunner-release.aab"
$i = Get-Item $a
"AAB_READY $($i.FullName)"
"BYTES $($i.Length)"
"MB $([math]::Round($i.Length/1MB,2))"
"MTIME $($i.LastWriteTime)"
