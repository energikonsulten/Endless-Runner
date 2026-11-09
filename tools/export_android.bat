@echo off
setlocal EnableExtensions
REM Bygger debug-APK med Godot CLI.
REM Krav: Godot 4.7, export templates, Android SDK + Java i Editor Settings.

set "PROJ=%~dp0.."
cd /d "%PROJ%"

REM --- Hitta Godot ---
set "GODOT="
if exist "%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.1-stable_win64.exe" (
  set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.1-stable_win64.exe"
)
if exist "%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe" (
  set "GODOT=%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"
)
if exist "%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe" (
  set "GODOT=%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe"
)
if "%GODOT%"=="" (
  where godot >nul 2>&1 && for /f "delims=" %%i in ('where godot') do set "GODOT=%%i"
)

if "%GODOT%"=="" (
  echo [FEL] Godot hittades inte.
  echo Installera Godot 4.7 eller uppdatera sökvägen i denna bat-fil.
  pause
  exit /b 1
)

if not exist "export_presets.cfg" (
  echo [FEL] export_presets.cfg saknas i projektroten.
  pause
  exit /b 1
)

if not exist "builds" mkdir "builds"

echo.
echo === Endless Runner – Android Debug Export ===
echo Godot: %GODOT%
echo Projekt: %CD%
echo Output:  builds\EndlessRunner-debug.apk
echo.

echo Importerar assets (kan ta en stund)...
"%GODOT%" --path "%CD%" --headless --import
if errorlevel 1 (
  echo [VARNING] Import returnerade felkod %errorlevel% – fortsätter ändå...
)

echo.
echo Exporterar Android Debug...
"%GODOT%" --path "%CD%" --headless --export-debug "Android Debug" "builds\EndlessRunner-debug.apk"
set "ERR=%errorlevel%"

if not exist "builds\EndlessRunner-debug.apk" (
  echo.
  echo [FEL] APK skapades inte.
  echo Kolla att du gjort detta i Godot-editorn:
  echo   1. Editor -^> Manage Export Templates -^> Download 4.7
  echo   2. Editor Settings -^> Export -^> Android:
  echo        - Android SDK Path  t.ex. %%LOCALAPPDATA%%\Android\Sdk
  echo        - Java SDK Path     t.ex. Android Studio\jbr
  echo   3. Project -^> Export -^> Android Debug fungerar manuellt
  echo.
  echo Se docs\MOBILE_EXPORT.md
  pause
  exit /b 1
)

echo.
echo [OK] APK klar: builds\EndlessRunner-debug.apk
for %%A in ("builds\EndlessRunner-debug.apk") do echo Storlek: %%~zA bytes
echo.
echo Installera med: tools\install_apk.bat
echo.
pause
exit /b 0
