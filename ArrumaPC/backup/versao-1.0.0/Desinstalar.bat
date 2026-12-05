@echo off
chcp 65001 >nul
setlocal
set "ARRUMA_SELF=%~f0"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"

fltmc >nul 2>&1
if not errorlevel 1 goto admin
if /i "%~1"=="/elevado" goto semadmin
"%PS%" -NoProfile -Command "try { Start-Process -FilePath $env:ARRUMA_SELF -ArgumentList '/elevado' -Verb RunAs -ErrorAction Stop } catch { exit 1 }"
if errorlevel 1 goto semadmin
exit /b 0

:semadmin
echo.
echo   Este passo precisa de administrador. Nada foi alterado.
timeout /t 15 2>nul
exit /b 1

:admin
rem  Uma linha so: o Desinstalar pode apagar este proprio arquivo
"%PS%" -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0ArrumaPC.ps1" /desinstalar & timeout /t 60 2>nul & exit /b
