$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$proj = "C:\Users\jimpa\Documents\Endless_Runner"
$srcZip = Join-Path $env:APPDATA "Godot\export_templates\4.7.1.stable\android_source.zip"
$androidDir = Join-Path $proj "android"
$buildDir = Join-Path $androidDir "build"

if (-not (Test-Path $srcZip)) { throw "Missing $srcZip" }

if (Test-Path $androidDir) {
  "Removing existing android/ ..."
  Remove-Item $androidDir -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
$tmp = Join-Path $env:TEMP "android_source_extract"
if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
New-Item -ItemType Directory -Force -Path $tmp | Out-Null

"Extracting $srcZip ..."
Expand-Archive -Path $srcZip -DestinationPath $tmp -Force
# zip root may be files directly or a single folder
$entries = Get-ChildItem $tmp
if (($entries.Count -eq 1) -and $entries[0].PSIsContainer) {
  Copy-Item -Path (Join-Path $entries[0].FullName "*") -Destination $buildDir -Recurse -Force
} else {
  Copy-Item -Path (Join-Path $tmp "*") -Destination $buildDir -Recurse -Force
}

# Godot expects android/.build_version matching template
$verFile = Join-Path $androidDir ".build_version"
Set-Content -Path $verFile -Value "4.7.1.stable" -NoNewline
# prevent Godot from importing android assets as game assets
$gdignore = Join-Path $androidDir ".gdignore"
Set-Content -Path $gdignore -Value "" -NoNewline

"Installed android build template:"
Get-ChildItem $buildDir | Select-Object -First 20 Name
"build dir file count: $((Get-ChildItem $buildDir -Recurse -File).Count)"
"DONE android tpl"
