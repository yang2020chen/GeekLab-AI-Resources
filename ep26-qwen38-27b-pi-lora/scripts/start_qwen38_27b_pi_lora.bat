@echo off
setlocal
REM 请按实际本地路径修改以下三个路径
set LLAMA_SERVER=D:\llama-b12019\llama-server.exe
set BASE_MODEL=D:\Qwen3.8 27B Q5\Qwen3.8-27B-UD-Q5_K_M.gguf
set LORA_FILE=D:\AgentBench\Qwen3.8-27B-pi-lora-F16.gguf

if not exist "%BASE_MODEL%" (
  echo [ERROR] 未找到底座模型: %BASE_MODEL%
  pause
  exit /b 1
)
if not exist "%LORA_FILE%" (
  echo [ERROR] 未找到 Pi LoRA: %LORA_FILE%
  pause
  exit /b 1
)

"%LLAMA_SERVER%" -m "%BASE_MODEL%" --lora "%LORA_FILE%" -c 32768 -ngl 999 -fa on --reasoning off --jinja --host 0.0.0.0 --port 18080
pause
