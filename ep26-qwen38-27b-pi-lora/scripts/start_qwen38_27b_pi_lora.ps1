param(
    [string]$LlamaServer = "D:\llama-b12019\llama-server.exe",
    [string]$BaseModel   = "D:\Qwen3.8 27B Q5\Qwen3.8-27B-UD-Q5_K_M.gguf",
    [string]$LoraFile    = "D:\AgentBench\Qwen3.8-27B-pi-lora-F16.gguf",
    [int]$Port           = 18080
)

foreach ($p in @($BaseModel, $LoraFile)) {
    if (-not (Test-Path $p)) {
        Write-Error "Missing file: $p"
        exit 1
    }
}

& $LlamaServer -m $BaseModel --lora $LoraFile -c 32768 -ngl 999 -fa on --reasoning off --jinja --host 0.0.0.0 --port $Port
