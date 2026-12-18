@echo off
setlocal
cd /d "%~dp0"
if not defined GODOT_EXE set "GODOT_EXE=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT_EXE%" (
 echo Set GODOT_EXE to the full path of Godot 4.7 for Windows.
 pause
 exit /b 1
)
if not exist ".godot\global_script_class_cache.cfg" (
 start "" /wait "%GODOT_EXE%" --headless --path . --import
 if errorlevel 1 exit /b 1
)
start "" "%GODOT_EXE%" --path . --max-fps 90 %*
