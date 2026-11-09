Get-CimInstance Win32_Process -Filter "name='grok.exe'" | ForEach-Object { "$($_.ProcessId)|$($_.CommandLine)" }
