@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\jimpa\Documents\Endless_Runner\Develop docs\start\_patch_etc2.ps1"
if errorlevel 1 exit /b 1
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\jimpa\Documents\Endless_Runner\Develop docs\start\_export_aab.ps1"
exit /b %ERRORLEVEL%
