@echo off
rem terminal-setup: copied to ~\.terminal-setup\uninstall.cmd. Opens the uninstaller.
setlocal
set "PS=pwsh.exe"
where pwsh.exe >nul 2>&1 || set "PS=powershell.exe"
"%PS%" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0uninstall.ps1" %*
echo.
pause
