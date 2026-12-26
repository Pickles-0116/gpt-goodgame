@echo off
cd /d "%~dp0"
if exist "build\v0.5.4\Emberhold.exe" if exist "build\v0.5.4\Emberhold.pck" (
  start "" "build\v0.5.4\Emberhold.exe" --windowed --resolution 1440x900 --log-file "%~dp0game\playtest-v0.5.4.log"
  exit /b 0
)
if exist "build\v0.5.3\Emberhold.exe" if exist "build\v0.5.3\Emberhold.pck" (
  start "" "build\v0.5.3\Emberhold.exe" --windowed --resolution 1440x900 --log-file "%~dp0game\playtest-v0.5.3.log"
  exit /b 0
)
if exist "build\v0.5.2\Emberhold.exe" if exist "build\v0.5.2\Emberhold.pck" (
  start "" "build\v0.5.2\Emberhold.exe" --windowed --resolution 1440x900 --log-file "%~dp0game\playtest-v0.5.2.log"
  exit /b 0
)
if exist "build\v0.5.1\Emberhold.exe" if exist "build\v0.5.1\Emberhold.pck" (
  start "" "build\v0.5.1\Emberhold.exe" --windowed --resolution 1440x900 --log-file "%~dp0game\playtest-v0.5.1.log"
  exit /b 0
)
if exist "build\v0.5.0\Emberhold.exe" if exist "build\v0.5.0\Emberhold.pck" (
  start "" "build\v0.5.0\Emberhold.exe" --windowed --resolution 1440x900 --log-file "%~dp0game\playtest-v0.5.0.log"
  exit /b 0
)
if exist "build\v0.4.1\Emberhold.exe" if exist "build\v0.4.1\Emberhold.pck" (
  start "" "build\v0.4.1\Emberhold.exe" --windowed --resolution 1440x900 --log-file "%~dp0game\playtest-v0.4.1.log"
  exit /b 0
)
if exist "build\v0.4\Emberhold.exe" if exist "build\v0.4\Emberhold.pck" (
  start "" "build\v0.4\Emberhold.exe" --windowed --resolution 1440x900 --log-file "%~dp0game\playtest-v0.4.log"
  exit /b 0
)
if exist "build\v0.3\Emberhold.exe" (
  start "" "build\v0.3\Emberhold.exe" --windowed --resolution 1440x900 --log-file "%~dp0game\playtest-0.3.log"
  exit /b 0
)
if exist "build\v0.2\Emberhold.exe" (
  start "" "build\v0.2\Emberhold.exe" --windowed --resolution 1440x900 --log-file "%~dp0game\playtest-0.2.log"
  exit /b 0
)
if exist "build\Emberhold.exe" (
  start "" "build\Emberhold.exe" --windowed --resolution 1440x900 --log-file "%~dp0game\playtest.log"
  exit /b 0
)
if not exist "tools\godot\Godot_v4.5.1-stable_win64.exe" (
  echo Godot runtime not found. Please keep the tools folder with the game.
  pause
  exit /b 1
)
start "" "tools\godot\Godot_v4.5.1-stable_win64.exe" --path "%~dp0game" --windowed --resolution 1440x900 --log-file "%~dp0game\playtest.log"
