@echo off
chcp 65001 >nul
cd /d "%~dp0"
if not exist "core\Launcher.ps1" (
  echo [ERROR] 缺失 core\Launcher.ps1，请确认便携包已完整解压。
  pause
  exit /b 1
)
set "PS=pwsh"
where pwsh >nul 2>nul
if errorlevel 1 set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" (
  echo [ERROR] 未找到 PowerShell（pwsh 或 Windows PowerShell 5.1）。请检查系统组件。
  pause
  exit /b 1
)
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0core\Launcher.ps1" %*
if errorlevel 1 pause
