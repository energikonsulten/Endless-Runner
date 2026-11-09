$ed = Join-Path $env:APPDATA "Godot\editor_settings-4.7.tres"
if (Test-Path $ed) {
  Write-Output "FOUND $ed"
  Select-String -Path $ed -Pattern 'android|java|sdk|keystore' -CaseSensitive:$false |
    ForEach-Object { $_.Line.Trim() } |
    Select-Object -First 40
} else {
  Write-Output "MISS $ed"
  Get-ChildItem (Join-Path $env:APPDATA "Godot") -Filter "editor_settings*" -ErrorAction SilentlyContinue |
    Select-Object Name
}
Write-Output "=== templates ==="
$tpl = Join-Path $env:APPDATA "Godot\export_templates"
if (Test-Path $tpl) {
  Get-ChildItem $tpl | Select-Object Name
} else { "MISS templates dir" }
Write-Output "=== sdk platforms ==="
$sdk = "$env:LOCALAPPDATA\Android\Sdk"
if (Test-Path $sdk) {
  Get-ChildItem (Join-Path $sdk "platforms") -ErrorAction SilentlyContinue | Select-Object Name
  Get-ChildItem (Join-Path $sdk "build-tools") -ErrorAction SilentlyContinue | Select-Object Name
}
Write-Output "=== export_android.bat ==="
Get-Content "C:\Users\jimpa\Documents\Endless_Runner\tools\export_android.bat" -ErrorAction SilentlyContinue
