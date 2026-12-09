@echo off
setlocal
REM Configure local paths before running (or set environment variables)
if not defined LLAMA_SERVER set "LLAMA_SERVER=.\bin\llama-server.exe"
if not defined BASE_MODEL set "BASE_MODEL=.\models\Qwen3.8-27B-UD-Q5_K_M.gguf"
if not defined LORA_FILE set "LORA_FILE=.\models\Qwen3.8-27B-pi-lora-F16.gguf"
REM Default loopback-only binding. llama-server has no built-in auth; only override BIND_HOST
REM (e.g. set BIND_HOST=0.0.0.0) on a trusted LAN with host firewall rules.
if not defined BIND_HOST set "BIND_HOST=127.0.0.1"
if not defined PORT set "PORT=18080"

if not exist "%LLAMA_SERVER%" (
  echo [ERROR] llama-server not found: %LLAMA_SERVER%
  pause
  exit /b 1
)
if not exist "%BASE_MODEL%" (
  echo [ERROR] Base model not found: %BASE_MODEL%
  pause
  exit /b 1
)
if not exist "%LORA_FILE%" (
  echo [ERROR] Pi LoRA adapter not found: %LORA_FILE%
  pause
  exit /b 1
)

"%LLAMA_SERVER%" -m "%BASE_MODEL%" --lora "%LORA_FILE%" -c 32768 -ngl 999 -fa on --reasoning off --jinja --host "%BIND_HOST%" --port %PORT%
pause
