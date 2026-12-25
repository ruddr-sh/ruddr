@echo off
rem Run from the look's own disc by Windows' setup (autounattend.xml), as
rem Windows itself, before anyone's account is made: puts the look's files on
rem the PC, and has ready.cmd run once Windows is in.
xcopy "%~dp0*" C:\look\ /E /I /Y
mkdir "%SystemRoot%\Setup\Scripts"
copy /Y C:\look\ready.cmd "%SystemRoot%\Setup\Scripts\SetupComplete.cmd"

rem What a new person meets before their desktop: no film, no privacy page,
rem and no question on the network.
reg add HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System /v EnableFirstLogonAnimation /t REG_DWORD /d 0 /f
reg add HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE /v DisablePrivacyExperience /t REG_DWORD /d 1 /f
reg add HKLM\SYSTEM\CurrentControlSet\Control\Network\NewNetworkWindowOff /f
rem Windows Update waits to be asked, so that no restart but the look's comes.
reg add HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU /v NoAutoUpdate /t REG_DWORD /d 1 /f

rem The look's way in, as whoever signs in.
reg add HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run /v RuddrLook /f /d "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\look\inside.ps1 -Who person"
exit /b 0
