Get-CimInstance Win32_Process -Filter "name='grok.exe'" | ForEach-Object {
  if ($_.CommandLine -and ($_.CommandLine -match 'prompt-file')) {
    "ACTIVE_BUILD|$($_.ProcessId)"
  }
}
Write-Output "CHECK_DONE"
