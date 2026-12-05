@echo off
chcp 65001 >nul
setlocal
rem  ArrumaPC - ponto de entrada.  Uso: ArrumaPC.bat [/auto ^| /simular ^| /silencioso ^| /navegadores ^| /atualizar]
rem  Sysnative garante o PowerShell de 64 bits mesmo se quem chamou for um programa de 32 bits.
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"

if /i "%~1"=="/simular" goto console
if /i "%~1"=="/ajuda" goto console
if /i "%~1"=="/navegadores" goto console
if /i "%~1"=="/atualizar" goto console
if /i "%~1"=="/?" goto console

rem  Interface, /auto e /silencioso: sem janela preta
start "" "%PS%" -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0ArrumaPC.ps1" %*
exit /b 0

:console
"%PS%" -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0ArrumaPC.ps1" %*
set "CODIGO=%ERRORLEVEL%"
rem  Fecha sozinho: nunca fica preso quando chamado pelo Veyon
timeout /t 30 2>nul
exit /b %CODIGO%
