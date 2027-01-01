@echo off
setlocal
cd /d "%~dp0"

if not exist "%~dp0run-site.ps1" (
    echo Could not find run-site.ps1 in this folder.
    pause
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0run-site.ps1" %*
if errorlevel 1 (
    echo.
    echo The website server stopped with an error.
    pause
    exit /b 1
)

endlocal
