@echo off
chcp 65001 >nul
cd /d "%~dp0"
if not exist "core\Launcher.ps1" (
  echo [ERROR] 缺失 core\Launcher.ps1，无法停止服务。
  pause
  exit /b 1
)
set "PS=pwsh"
where pwsh >nul 2>nul
if errorlevel 1 set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" (
  echo [ERROR] 未找到 PowerShell（pwsh 或 Windows PowerShell 5.1）。
  pause
  exit /b 1
)
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0core\Launcher.ps1" -Action stop -Force
if errorlevel 1 pause
exit /b %errorlevel%
