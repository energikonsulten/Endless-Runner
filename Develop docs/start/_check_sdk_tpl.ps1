Write-Output "=== export_templates ==="
$tplRoot = Join-Path $env:APPDATA "Godot\export_templates"
if (Test-Path $tplRoot) {
  Get-ChildItem $tplRoot -Force | ForEach-Object { $_.FullName }
  Get-ChildItem $tplRoot -Recurse -Filter "android*" -ErrorAction SilentlyContinue |
    Select-Object -First 20 FullName,Length
} else { "MISS $tplRoot" }

Write-Output "=== sdk tree ==="
$sdk = "$env:LOCALAPPDATA\Android\Sdk"
"SDK exists: $(Test-Path $sdk)"
@(
  "platforms",
  "build-tools",
  "cmdline-tools",
  "platform-tools",
  "ndk"
) | ForEach-Object {
  $p = Join-Path $sdk $_
  if (Test-Path $p) {
    "OK $_ :"
    Get-ChildItem $p -ErrorAction SilentlyContinue | ForEach-Object { "  - $($_.Name)" }
  } else { "MISS $_" }
}

Write-Output "=== java candidates ==="
@(
  "C:\Program Files\Microsoft\jdk-17.0.20.8-hotspot",
  "C:\Program Files\Android\Android Studio\jbr",
  "C:\Program Files\Java"
) | ForEach-Object { if (Test-Path $_) { "FOUND $_" } else { "MISS $_" } }
