$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$sdk = Join-Path $env:LOCALAPPDATA "Android\Sdk"
New-Item -ItemType Directory -Force -Path $sdk | Out-Null
$sdkmanager = Join-Path $sdk "cmdline-tools\latest\bin\sdkmanager.bat"
if (-not (Test-Path $sdkmanager)) {
  $cmdToolsZip = Join-Path $env:TEMP "cmdline-tools.zip"
  $cmdToolsUrl = "https://dl.google.com/android/repository/commandlinetools-win-15859902_latest.zip"
  "Downloading Android cmdline-tools: $cmdToolsUrl"
  Invoke-WebRequest -Uri $cmdToolsUrl -OutFile $cmdToolsZip -UseBasicParsing
  "Downloaded $((Get-Item $cmdToolsZip).Length) bytes"
  $extract = Join-Path $env:TEMP "cmdline-tools-extract"
  if (Test-Path $extract) { Remove-Item $extract -Recurse -Force }
  Expand-Archive -Path $cmdToolsZip -DestinationPath $extract -Force
  $dest = Join-Path $sdk "cmdline-tools\latest"
  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  $inner = Join-Path $extract "cmdline-tools"
  if (-not (Test-Path $inner)) { throw "cmdline-tools folder missing in zip" }
  Copy-Item -Path (Join-Path $inner "*") -Destination $dest -Recurse -Force
  "cmdline-tools installed at $dest"
} else {
  "cmdline-tools already present"
}

$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk
$env:JAVA_HOME = "C:\Program Files\Microsoft\jdk-17.0.20.8-hotspot"
$sdkmanager = Join-Path $sdk "cmdline-tools\latest\bin\sdkmanager.bat"
if (-not (Test-Path $sdkmanager)) { throw "sdkmanager missing: $sdkmanager" }

"Accepting licenses..."
$yes = ("y`n" * 30)
$yes | & $sdkmanager --sdk_root=$sdk --licenses 2>&1 | Out-Host

"Installing platforms;android-36 build-tools;36.0.0 platform-tools..."
& $sdkmanager --sdk_root=$sdk "platforms;android-36" "build-tools;36.0.0" "platform-tools"
"sdkmanager exit=$LASTEXITCODE"

"=== VERIFY ==="
@(
  "platforms\android-36",
  "build-tools\36.0.0",
  "cmdline-tools\latest\bin\sdkmanager.bat"
) | ForEach-Object {
  $p = Join-Path $sdk $_
  if (Test-Path $p) { "OK $p" } else { "MISS $p" }
}
"DONE sdk"
