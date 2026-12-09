param(
    [string]$LlamaServer = ".\bin\llama-server.exe",
    [string]$BaseModel   = ".\models\Qwen3.8-27B-UD-Q5_K_M.gguf",
    [string]$LoraFile    = ".\models\Qwen3.8-27B-pi-lora-F16.gguf",
    [string]$BindHost    = "127.0.0.1",
    [int]$Port           = 18080
)

foreach ($p in @($LlamaServer, $BaseModel, $LoraFile)) {
    if (-not (Test-Path $p)) {
        Write-Error "Missing file: $p"
        exit 1
    }
}

if ($BindHost -ne "127.0.0.1" -and $BindHost -ne "localhost" -and $BindHost -ne "::1") {
    Write-Warning "Binding llama-server to $BindHost exposes an unauthenticated local API. Ensure you are on a trusted network with firewall controls."
}

& $LlamaServer -m $BaseModel --lora $LoraFile -c 32768 -ngl 999 -fa on --reasoning off --jinja --host $BindHost --port $Port
