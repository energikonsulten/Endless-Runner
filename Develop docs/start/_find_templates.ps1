$candidates = @(
  (Join-Path $env:APPDATA "Godot\export_templates"),
  (Join-Path $env:LOCALAPPDATA "Godot\export_templates"),
  "C:\Users\jimpa\AppData\Roaming\Godot\export_templates"
)
foreach ($c in $candidates) {
  "--- $c exists=$(Test-Path $c) ---"
  if (Test-Path $c) {
    cmd /c "dir /s /b `"$c`" 2>nul" | Select-Object -First 40
  }
}
"--- winget android ---"
winget search "Android SDK" 2>$null | Select-Object -First 20
"--- godot template zip? ---"
Get-ChildItem "$env:USERPROFILE\Downloads" -Filter "*template*" -ErrorAction SilentlyContinue | Select-Object Name,Length
Get-ChildItem "$env:USERPROFILE\Downloads" -Filter "*.tpz" -ErrorAction SilentlyContinue | Select-Object Name,Length
