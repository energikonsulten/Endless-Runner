@echo off
REM Starta spelet i Godot (PC).
set "PROJ=%~dp0"

set "GODOT="
if exist "%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.1-stable_win64.exe" (
  set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.1-stable_win64.exe"
)
if exist "%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe" (
  set "GODOT=%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe"
)
if exist "%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe" (
  set "GODOT=%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"
)

if "%GODOT%"=="" (
  echo Godot 4.7 hittades inte.
  echo Installera med: winget install GodotEngine.GodotEngine
  echo Eller ladda ner fran https://godotengine.org
  pause
  exit /b 1
)

echo Startar Endless Runner...
echo Godot: %GODOT%
start "Endless Runner" "%GODOT%" --path "%PROJ%"
