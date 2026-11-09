$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

$sdk = Join-Path $env:LOCALAPPDATA "Android\Sdk"
$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk
$env:JAVA_HOME = "C:\Program Files\Microsoft\jdk-17.0.20.8-hotspot"
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
$sdkmanager = Join-Path $sdk "cmdline-tools\latest\bin\sdkmanager.bat"
if (-not (Test-Path $sdkmanager)) { throw "sdkmanager missing: $sdkmanager" }

"Accepting licenses via cmd..."
cmd /c "cd /d `"$sdk`" && (for /L %i in (1,1,40) do @echo y) | `"$sdkmanager`" --sdk_root=`"$sdk`" --licenses"

"Installing packages via cmd..."
cmd /c "`"$sdkmanager`" --sdk_root=`"$sdk`" platforms;android-36 build-tools;36.0.0 platform-tools"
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
