@echo off
setlocal EnableExtensions
set "PROJ=%~dp0.."
set "APK=%PROJ%\builds\EndlessRunner-debug.apk"

if not exist "%APK%" (
  echo [FEL] Hittar inte: %APK%
  echo Kör tools\export_android.bat först.
  pause
  exit /b 1
)

set "ADB="
if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" (
  set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
)
if "%ADB%"=="" if exist "%USERPROFILE%\AppData\Local\Android\Sdk\platform-tools\adb.exe" (
  set "ADB=%USERPROFILE%\AppData\Local\Android\Sdk\platform-tools\adb.exe"
)
if "%ADB%"=="" (
  where adb >nul 2>&1 && for /f "delims=" %%i in ('where adb') do set "ADB=%%i"
)

if "%ADB%"=="" (
  echo [FEL] adb hittades inte.
  echo Installera Android Studio SDK Platform-Tools
  echo eller kopiera APK manuellt till telefonen.
  echo APK: %APK%
  pause
  exit /b 1
)

echo Använder: %ADB%
echo Enheter:
"%ADB%" devices
echo.
echo Installerar (ersätter om redan finns)...
"%ADB%" install -r "%APK%"
if errorlevel 1 (
  echo [FEL] Installation misslyckades.
  echo - USB-felsökning på?
  echo - Tillåtit datorn på telefonen?
  pause
  exit /b 1
)

echo.
echo [OK] Installerat. Starta "Endless Runner" på telefonen.
pause
