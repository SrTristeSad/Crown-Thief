@echo off
setlocal
cd /d "%~dp0"
where py.exe >nul 2>&1
if not errorlevel 1 (
    py -3 tools\validate_crown_thief.py %*
    goto :finish
)
where python.exe >nul 2>&1
if errorlevel 1 (
    echo Python 3 is required. Install Python and reopen the terminal.
    exit /b 1
)
python tools\validate_crown_thief.py %*
:finish
exit /b %errorlevel%
