$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

# --- Java path into Godot editor settings (if empty) ---
$ed = Join-Path $env:APPDATA "Godot\editor_settings-4.7.tres"
$javaHome = "C:/Program Files/Microsoft/jdk-17.0.20.8-hotspot"
if ((Test-Path $ed) -and (Test-Path $javaHome)) {
  $txt = Get-Content $ed -Raw
  if ($txt -match 'export/android/java_sdk_path = ""') {
    $txt = $txt -replace 'export/android/java_sdk_path = ""', ("export/android/java_sdk_path = `"" + $javaHome + "`"")
    Set-Content -Path $ed -Value $txt -NoNewline
    "Patched java_sdk_path -> $javaHome"
  } else {
    Select-String -Path $ed -Pattern 'java_sdk_path' | ForEach-Object { $_.Line.Trim() }
  }
}

# --- Godot export templates 4.7.1 ---
$tplDir = Join-Path $env:APPDATA "Godot\export_templates\4.7.1.stable"
$androidRel = Join-Path $tplDir "android_source.zip"
if (-not (Test-Path $androidRel)) {
  $tmp = Join-Path $env:TEMP "godot_templates_4.7.1"
  if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $tmp | Out-Null
  $tpz = Join-Path $tmp "templates.tpz"
  $zip = Join-Path $tmp "templates.zip"
  $url = "https://github.com/godotengine/godot-builds/releases/download/4.7.1-stable/Godot_v4.7.1-stable_export_templates.tpz"
  "Downloading templates: $url"
  Invoke-WebRequest -Uri $url -OutFile $tpz -UseBasicParsing
  "Downloaded $((Get-Item $tpz).Length) bytes"
  Copy-Item $tpz $zip -Force
  Expand-Archive -Path $zip -DestinationPath $tmp -Force
  $src = Join-Path $tmp "templates"
  if (-not (Test-Path $src)) {
    throw "templates folder missing after extract"
  }
  New-Item -ItemType Directory -Force -Path $tplDir | Out-Null
  Copy-Item -Path (Join-Path $src "*") -Destination $tplDir -Recurse -Force
  "Templates installed to $tplDir"
  Get-ChildItem $tplDir | Select-Object Name,Length | Format-Table -AutoSize
} else {
  "Templates already present: $tplDir"
}

# --- Android cmdline-tools ---
$sdk = Join-Path $env:LOCALAPPDATA "Android\Sdk"
New-Item -ItemType Directory -Force -Path $sdk | Out-Null
$sdkmanager = Join-Path $sdk "cmdline-tools\latest\bin\sdkmanager.bat"
if (-not (Test-Path $sdkmanager)) {
  $cmdToolsZip = Join-Path $env:TEMP "cmdline-tools.zip"
  $cmdToolsUrl = "https://dl.google.com/android/repository/commandlinetools-win-11082027_latest.zip"
  "Downloading Android cmdline-tools..."
  Invoke-WebRequest -Uri $cmdToolsUrl -OutFile $cmdToolsZip -UseBasicParsing
  $extract = Join-Path $env:TEMP "cmdline-tools-extract"
  if (Test-Path $extract) { Remove-Item $extract -Recurse -Force }
  Expand-Archive -Path $cmdToolsZip -DestinationPath $extract -Force
  $dest = Join-Path $sdk "cmdline-tools\latest"
  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  $inner = Join-Path $extract "cmdline-tools"
  Copy-Item -Path (Join-Path $inner "*") -Destination $dest -Recurse -Force
  "cmdline-tools installed at $dest"
} else {
  "cmdline-tools already present"
}

$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk
$env:JAVA_HOME = "C:\Program Files\Microsoft\jdk-17.0.20.8-hotspot"
$sdkmanager = Join-Path $sdk "cmdline-tools\latest\bin\sdkmanager.bat"

"Accepting licenses..."
$yes = ("y`n" * 20)
$yes | & $sdkmanager --sdk_root=$sdk --licenses | Out-Host

"Installing platforms;android-36 build-tools;36.0.0 platform-tools..."
& $sdkmanager --sdk_root=$sdk "platforms;android-36" "build-tools;36.0.0" "platform-tools"
if ($LASTEXITCODE -ne 0) { throw "sdkmanager failed: $LASTEXITCODE" }

"=== VERIFY ==="
@(
  "platforms\android-36",
  "build-tools\36.0.0",
  "cmdline-tools\latest\bin\sdkmanager.bat"
) | ForEach-Object {
  $p = Join-Path $sdk $_
  if (Test-Path $p) { "OK $p" } else { "MISS $p" }
}
$androidRel2 = Join-Path $tplDir "android_release.apk"
$androidSrc = Join-Path $tplDir "android_source.zip"
if (Test-Path $androidRel2) { "OK template android_release.apk" } else { "MISS android_release.apk" }
if (Test-Path $androidSrc) { "OK template android_source.zip" } else { "MISS android_source.zip" }
"DONE deps"
