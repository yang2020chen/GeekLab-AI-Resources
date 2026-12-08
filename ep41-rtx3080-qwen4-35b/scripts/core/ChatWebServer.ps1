# 统一离线备用聊天页代理（仅在适配器声明 capabilities.native_web = false 时启用；原生网页存在时不启动、不常驻）
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][int]$ChatPort,
    [Parameter(Mandatory = $true)][string]$ApiHost,
    [Parameter(Mandatory = $true)][int]$ApiPort,
    [Parameter(Mandatory = $true)][string]$ModelName,
    [Parameter(Mandatory = $true)][string]$DisplayName,
    [Parameter(Mandatory = $true)][int]$ContextTokens,
    [Parameter(Mandatory = $true)][string]$HtmlPath,
    [string]$SecretsFile = '',
    [switch]$RequireClientKey
)

$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Read-ApiKey {
    if ([string]::IsNullOrWhiteSpace($SecretsFile) -or -not (Test-Path -LiteralPath $SecretsFile)) { return '' }
    try {
        Add-Type -AssemblyName System.Security -ErrorAction SilentlyContinue
        $raw = [IO.File]::ReadAllText($SecretsFile, $utf8) | ConvertFrom-Json
        if (-not $raw.api_key_dpapi) { return '' }
        $bytes = [Convert]::FromBase64String([string]$raw.api_key_dpapi)
        $plain = [System.Security.Cryptography.ProtectedData]::Unprotect($bytes, $null, [System.Security.Cryptography.DataProtectionScope]::CurrentUser)
        return [Text.Encoding]::UTF8.GetString($plain)
    } catch { return '' }
}

$apiKey = Read-ApiKey
if ($RequireClientKey -and -not $apiKey) { throw 'RequireClientKey 已开启但本机没有可解密 API Key' }

function Write-Json {
    param($Response, [int]$Status, $Object)
    $body = $Object | ConvertTo-Json -Compress -Depth 8
    $bytes = $utf8.GetBytes($body)
    $Response.StatusCode = $Status
    $Response.ContentType = 'application/json; charset=utf-8'
    $Response.Headers.Add('Cache-Control', 'no-store')
    $Response.Headers.Add('X-Content-Type-Options', 'nosniff')
    $Response.ContentLength64 = $bytes.Length
    $Response.OutputStream.Write($bytes, 0, $bytes.Length)
    $Response.OutputStream.Close()
}

function Get-UpstreamHealth {
    try {
        $h = [System.Net.HttpWebRequest]::Create("http://${ApiHost}:$ApiPort/health")
        $h.Method = 'GET'; $h.Proxy = $null; $h.Timeout = 1500
        if ($apiKey) { $h.Headers['Authorization'] = "Bearer $apiKey" }
        $r = [System.Net.HttpWebResponse]$h.GetResponse()
        $ok = ([int]$r.StatusCode -eq 200)
        $r.Close()
        return $ok
    } catch { return $false }
}

$listener = New-Object System.Net.HttpListener
$prefix = "http://127.0.0.1:$ChatPort/"
$listener.Prefixes.Add($prefix)
$listener.Start()
Write-Output "FALLBACK_CHAT_LISTENING=$prefix"

try {
    while ($listener.IsListening) {
        $ctx = $null
        try { $ctx = $listener.GetContext() } catch { break }
        $req = $ctx.Request
        $resp = $ctx.Response
        try {
            $path = $req.Url.AbsolutePath
            $method = $req.HttpMethod.ToUpperInvariant()

            if ($method -eq 'GET' -and ($path -eq '/' -or $path -eq '/index.html')) {
                $html = [IO.File]::ReadAllBytes($HtmlPath)
                $resp.StatusCode = 200
                $resp.ContentType = 'text/html; charset=utf-8'
                $resp.Headers.Add('Cache-Control', 'no-store')
                $resp.Headers.Add('X-Content-Type-Options', 'nosniff')
                $resp.ContentLength64 = $html.Length
                $resp.OutputStream.Write($html, 0, $html.Length)
                $resp.OutputStream.Close()
                continue
            }

            if ($method -eq 'GET' -and $path -eq '/favicon.ico') {
                $resp.StatusCode = 204; $resp.ContentLength64 = 0; $resp.OutputStream.Close(); continue
            }

            if ($method -eq 'GET' -and $path -eq '/api/info') {
                $apiBaseHost = if ($ApiHost -eq '0.0.0.0') { '127.0.0.1' } else { $ApiHost }
                Write-Json $resp 200 ([ordered]@{
                    ok = $true
                    model = $ModelName
                    display_name = $DisplayName
                    context_tokens = $ContextTokens
                    chat_url = $prefix
                    api_base = "http://${apiBaseHost}:$ApiPort/v1"
                    auth_required = [bool]$RequireClientKey
                    thinking_default = 'off'
                    health_ok = (Get-UpstreamHealth)
                })
                continue
            }

            if ($method -eq 'POST' -and $path -eq '/api/chat') {
                if ($RequireClientKey) {
                    $given = $req.Headers['X-API-Key']
                    if (-not $given -or $given -ne $apiKey) {
                        Write-Json $resp 401 ([ordered]@{ error = [ordered]@{ message = '需要有效的 API Key（LAN 模式）' } })
                        continue
                    }
                }
                if ($req.ContentLength64 -gt 4MB) {
                    Write-Json $resp 413 ([ordered]@{ error = [ordered]@{ message = '请求体过大' } })
                    continue
                }
                $sr = New-Object IO.StreamReader($req.InputStream, $utf8)
                $rawBody = $sr.ReadToEnd(); $sr.Dispose()
                if ([string]::IsNullOrWhiteSpace($rawBody)) {
                    Write-Json $resp 400 ([ordered]@{ error = [ordered]@{ message = '空请求体' } })
                    continue
                }
                $up = [System.Net.HttpWebRequest]::Create("http://${ApiHost}:$ApiPort/v1/chat/completions")
                $up.Method = 'POST'
                $up.Proxy = $null
                $up.ContentType = 'application/json; charset=utf-8'
                $up.Timeout = 600000
                $up.ReadWriteTimeout = 600000
                if ($apiKey) { $up.Headers['Authorization'] = "Bearer $apiKey" }
                $bodyBytes = $utf8.GetBytes($rawBody)
                $up.ContentLength = $bodyBytes.Length
                $upIn = $up.GetRequestStream()
                $upIn.Write($bodyBytes, 0, $bodyBytes.Length)
                $upIn.Close()

                $upResp = $null
                try {
                    $upResp = [System.Net.HttpWebResponse]$up.GetResponse()
                } catch [System.Net.WebException] {
                    if ($_.Exception.Response) {
                        $errResp = [System.Net.HttpWebResponse]$_.Exception.Response
                        $esr = New-Object IO.StreamReader($errResp.GetResponseStream(), $utf8)
                        $ebody = $esr.ReadToEnd(); $esr.Dispose()
                        $resp.StatusCode = [int]$errResp.StatusCode
                        $resp.ContentType = 'application/json; charset=utf-8'
                        $eb = $utf8.GetBytes($ebody)
                        $resp.ContentLength64 = $eb.Length
                        $resp.OutputStream.Write($eb, 0, $eb.Length)
                        $resp.OutputStream.Close()
                        $errResp.Close()
                        continue
                    }
                    throw
                }

                $resp.StatusCode = [int]$upResp.StatusCode
                $resp.ContentType = if ($upResp.ContentType) { $upResp.ContentType } else { 'application/json; charset=utf-8' }
                $resp.Headers.Add('Cache-Control', 'no-store')
                $resp.SendChunked = $true
                $upStream = $upResp.GetResponseStream()
                $buf = New-Object byte[] 8192
                while (($n = $upStream.Read($buf, 0, $buf.Length)) -gt 0) {
                    $resp.OutputStream.Write($buf, 0, $n)
                    $resp.OutputStream.Flush()
                }
                $upStream.Close(); $upResp.Close(); $resp.OutputStream.Close()
                continue
            }

            Write-Json $resp 404 ([ordered]@{ error = [ordered]@{ message = 'not found' } })
        } catch {
            try { Write-Json $resp 502 ([ordered]@{ error = [ordered]@{ message = $_.Exception.Message } }) } catch { }
        }
    }
} finally {
    try { $listener.Stop(); $listener.Close() } catch { }
}
