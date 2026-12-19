@echo off
cd /d "%~dp0"
if not exist rojo.exe (
  echo rojo.exe not found. Download rojo-7.5.1-windows-x86_64.zip from https://github.com/rojo-rbx/rojo/releases/tag/v7.5.1 and put rojo.exe in this folder.
  pause
  exit /b 1
)
rojo.exe plugin install
echo.
echo Rojo is running. In Studio: Plugins tab, Rojo, Connect. Close this window to stop.
rojo.exe serve
pause
