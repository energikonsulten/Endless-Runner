$t = Get-Content "C:\Users\jimpa\terminals\446220.txt" -Raw
if ($t -match 'exit_code:') { "TERMINAL_DONE" } else { "TERMINAL_RUNNING" }
Select-String -Path "C:\Users\jimpa\terminals\446220.txt" -Pattern 'OK AAB|FAIL AAB|DONE export|ERROR:' | ForEach-Object { $_.Line }
Get-CimInstance Win32_Process -Filter "name='java.exe'" | ForEach-Object { "JAVA $($_.ProcessId) $($_.CommandLine.Substring(0,[Math]::Min(180,$_.CommandLine.Length)))" }
Get-CimInstance Win32_Process -Filter "name='Godot_v4.7.1-stable_win64_console.exe'" | ForEach-Object { "GODOT $($_.ProcessId) $($_.CommandLine.Substring(0,[Math]::Min(200,$_.CommandLine.Length)))" }
