@echo off
rem The look's way in, as Windows itself, at each of its starts and now: by
rem Windows' setup as it ends, and again at the first sign-in, where it ran
rem too early for Windows to keep it.
schtasks /query /tn RuddrLook >nul 2>&1 && exit /b 0
schtasks /create /tn RuddrLook /sc onstart /ru SYSTEM /rl highest /f /tr "powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\look\inside.ps1 -Who system" || exit /b 1
rem The screen stays on, for the look to draw.
powercfg /change monitor-timeout-ac 0
powercfg /change standby-timeout-ac 0
schtasks /run /tn RuddrLook
exit /b 0
