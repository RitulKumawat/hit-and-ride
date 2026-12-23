@echo off
rem Double-click to play HIT & RIDE on Windows. Everything it fetches stays in this folder, nothing is installed.
setlocal
cd /d "%~dp0"
set PYTHONNOUSERSITE=1
set PY=.tools\python\python.exe
if exist %PY% goto ready
echo Fetching Python (14 MB, only for this folder)...
set SYS=%SystemRoot%\System32
set ZIP=.tools\dl\python.nupkg
if not exist .tools\dl mkdir .tools\dl
if not exist %ZIP% %SYS%\curl.exe -fsSL --retry 3 -o %ZIP% https://api.nuget.org/v3-flatcontainer/python/3.13.1/python.3.13.1.nupkg || goto failed
%SYS%\certutil.exe -hashfile %ZIP% SHA256 | %SYS%\findstr.exe /i eba9c88a4b0bed9a1b48a18910f10db066eebf27b58443f329775d15984ac2df >nul || goto damaged
if exist .tools\python.part rmdir /s /q .tools\python.part
mkdir .tools\python.part
%SYS%\tar.exe -xf %ZIP% -C .tools\python.part tools || goto failed
move .tools\python.part\tools .tools\python >nul || goto failed
rmdir /s /q .tools\python.part
del %ZIP%
:ready
%PY% win\setup.py || goto failed
echo.
echo   HIT ^& RIDE
echo.
echo   Menus     arrow keys to choose, ENTER to select, ESC to go back
echo   Ride      UP throttle     DOWN brake, then reverse     LEFT / RIGHT steer
echo   Fight     SPACE hit       X kick       N nitro
echo   Other     C camera        R back on the road       M music       ESC pause
echo   Screen    F window or full screen
echo   After     V watch the best moments of your race again
echo   Pad       Xbox, DualShock 4 and DualSense work as soon as they are connected
echo.
start "" /wait "%~dp0HitAndRide.exe"
if %errorlevel%==0 exit /b 0
echo The game stopped with error %errorlevel%.
pause
exit /b 1
:damaged
del %ZIP%
echo The download was damaged. Please start play.cmd again.
:failed
echo.
echo That did not work. Check the internet connection and the free disk space (about 5 GB), then start play.cmd again: it goes on where it stopped.
pause
exit /b 1
