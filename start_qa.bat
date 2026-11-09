@echo off
REM QA God-mode screenshot pass (windowed, not headless).
set "PROJ=%~dp0"
if "%PROJ:~-1%"=="\" set "PROJ=%PROJ:~0,-1%"

set "GODOT="
if exist "%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe" (
  set "GODOT=%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe"
)
if not defined GODOT if exist "%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.1-stable_win64.exe" (
  set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.1-stable_win64.exe"
)
if not defined GODOT if exist "%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe" (
  set "GODOT=%USERPROFILE%\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"
)

if not defined GODOT (
  echo Godot 4.7 hittades inte.
  echo Installera med: winget install GodotEngine.GodotEngine
  pause
  exit /b 1
)

echo Startar QA God-mode (Casual, ododlig, ~90s, windowed)...
echo Godot: %GODOT%
echo Screenshots landar i: %PROJ%\screenshots\
"%GODOT%" --path "%PROJ%" -- --qa --screenshots --qa-seconds=90
