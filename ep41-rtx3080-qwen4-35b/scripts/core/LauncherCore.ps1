# 玩客笔记统一大模型便携启动器 · 核心模块（母版 V1.0，禁止在产品目录私自修改）
# 兼容 Windows PowerShell 5.1 与 PowerShell 7+

$ErrorActionPreference = 'Stop'
$script:Utf8 = New-Object System.Text.UTF8Encoding($false)
$script:Root = Split-Path -Parent $PSScriptRoot
$script:ConfigDir = Join-Path $script:Root 'config'
$script:SettingsPath = Join-Path $script:ConfigDir 'launcher.settings.json'
$script:SettingsExamplePath = Join-Path $script:ConfigDir 'launcher.settings.example.json'
$script:SecretsPath = Join-Path $script:ConfigDir 'secrets.local.json'
$script:AdapterConfigPath = Join-Path $script:ConfigDir 'adapter.json'
$script:ModelConfigPath = Join-Path $script:ConfigDir 'model.json'
$script:ManifestPath = Join-Path $script:ConfigDir 'assets.manifest.json'
$script:StateDir = Join-Path $script:Root 'state'
$script:StatePath = Join-Path $script:StateDir 'instance.json'
$script:LogDir = Join-Path $script:Root 'logs'
$script:ProfilesDir = Join-Path $script:Root 'profiles'
$script:ChatScript = Join-Path $script:Root 'core\ChatWebServer.ps1'
$script:ChatHtml = Join-Path $script:Root 'web\chat.html'
$script:AdapterScript = Join-Path $script:Root 'core\EngineAdapter.ps1'
$script:PowerShellExe = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName

if (Test-Path -LiteralPath $script:AdapterScript) {
    . $script:AdapterScript
}

function Write-LauncherLog {
    param([string]$Message, [string]$Level = 'INFO')
    try {
        if (-not (Test-Path -LiteralPath $script:LogDir)) { New-Item -ItemType Directory -Path $script:LogDir -Force | Out-Null }
        $line = '{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level.ToUpperInvariant(), $Message
        $logFile = Join-Path $script:LogDir ('launcher-' + (Get-Date -Format 'yyyyMMdd') + '.log')
        [IO.File]::AppendAllText($logFile, $line + "`r`n", $script:Utf8)
    } catch { }
}

function Read-JsonFile {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $raw = [IO.File]::ReadAllText($Path, $script:Utf8)
    if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
    return ($raw | ConvertFrom-Json)
}

function ConvertTo-Hashtable {
    param($Value)
    if ($null -eq $Value) { return $null }
    if ($Value -is [System.Collections.IDictionary]) {
        $h = [ordered]@{}
        foreach ($k in $Value.Keys) { $h[[string]$k] = ConvertTo-Hashtable $Value[$k] }
        return $h
    }
    if ($Value -is [pscustomobject]) {
        $h = [ordered]@{}
        foreach ($p in $Value.PSObject.Properties) { $h[$p.Name] = ConvertTo-Hashtable $p.Value }
        return $h
    }
    if ($Value -is [System.Collections.IEnumerable] -and -not ($Value -is [string])) {
        $a = @()
        foreach ($x in $Value) { $a += ,(ConvertTo-Hashtable $x) }
        return $a
    }
    return $Value
}

function Write-JsonFile {
    param([string]$Path, $Object)
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $json = $Object | ConvertTo-Json -Depth 12
    $tmp = $Path + '.tmp.' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
    [IO.File]::WriteAllText($tmp, $json, $script:Utf8)
    Move-Item -LiteralPath $tmp -Destination $Path -Force
}

function Get-AdapterConfig {
    $a = Read-JsonFile $script:AdapterConfigPath
    if (-not $a) { throw "缺少适配器配置: $script:AdapterConfigPath" }
    return (ConvertTo-Hashtable $a)
}

function Get-ModelConfig {
    $m = Read-JsonFile $script:ModelConfigPath
    if (-not $m) { throw "缺少模型配置: $script:ModelConfigPath" }
    return (ConvertTo-Hashtable $m)
}

function Get-DefaultSettings {
    $model = Get-ModelConfig
    $adapter = Get-AdapterConfig
    $defThinking = if ($adapter.capabilities -and $adapter.capabilities.thinking_default) { [string]$adapter.capabilities.thinking_default } else { 'off' }
    return [ordered]@{
        schema_version   = '1.0'
        package_version  = [string]$model.package_version
        model_id         = [string]$model.model_id
        model_dir        = ''
        port             = [int]$model.default_port
        chat_port        = [int]$model.default_chat_port
        bind_mode        = 'loopback'
        lan_ip           = ''
        thinking_mode    = $defThinking
        auto_open        = $true
        default_profile  = [string]$model.recommended_tier
        verify_assets    = $true
        fingerprints     = [ordered]@{}
        last_started_at  = ''
        last_profile     = ''
        created_at       = (Get-Date).ToUniversalTime().ToString('o')
    }
}

function Find-LocalModelCandidate {
    param($Model)
    $marker = [string]$Model.required_marker
    if (-not $marker) { return '' }
    $rel = Join-Path $script:Root 'models'
    if (Test-Path -LiteralPath (Join-Path $rel $marker)) { return $rel }
    return ''
}

function Get-Settings {
    $d = Get-DefaultSettings
    $s = $null
    if (Test-Path -LiteralPath $script:SettingsPath) {
        $s = ConvertTo-Hashtable (Read-JsonFile $script:SettingsPath)
    } elseif (Test-Path -LiteralPath $script:SettingsExamplePath) {
        $s = ConvertTo-Hashtable (Read-JsonFile $script:SettingsExamplePath)
    }
    if (-not $s) { $s = [ordered]@{} }
    foreach ($k in $d.Keys) {
        if (-not $s.Contains($k) -or $null -eq $s[$k]) { $s[$k] = $d[$k] }
    }
    if (-not ($s.fingerprints -is [System.Collections.IDictionary])) { $s.fingerprints = [ordered]@{} }
    return $s
}

function Save-Settings {
    param($Settings)
    $model = Get-ModelConfig
    $Settings.package_version = [string]$model.package_version
    Write-JsonFile -Path $script:SettingsPath -Object $Settings
}

function Get-PlainText {
    param([string]$Cipher)
    Add-Type -AssemblyName System.Security -ErrorAction SilentlyContinue
    $bytes = [Convert]::FromBase64String($Cipher)
    $plain = [System.Security.Cryptography.ProtectedData]::Unprotect($bytes, $null, [System.Security.Cryptography.DataProtectionScope]::CurrentUser)
    return [Text.Encoding]::UTF8.GetString($plain)
}

function Protect-PlainText {
    param([string]$Plain)
    Add-Type -AssemblyName System.Security -ErrorAction SilentlyContinue
    $bytes = [Text.Encoding]::UTF8.GetBytes($Plain)
    $cipher = [System.Security.Cryptography.ProtectedData]::Protect($bytes, $null, [System.Security.Cryptography.DataProtectionScope]::CurrentUser)
    return [Convert]::ToBase64String($cipher)
}

function Get-ApiKey {
    if (-not (Test-Path -LiteralPath $script:SecretsPath)) { return '' }
    try {
        $s = ConvertTo-Hashtable (Read-JsonFile $script:SecretsPath)
        if ($s.api_key_dpapi) { return (Get-PlainText $s.api_key_dpapi) }
    } catch {
        Write-LauncherLog "读取本地密钥失败: $($_.Exception.Message)" 'WARN'
    }
    return ''
}

function New-ApiKey {
    $bytes = New-Object byte[] 24
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    return 'sk-wanke-' + (($bytes | ForEach-Object { $_.ToString('x2') }) -join '')
}

function Set-ApiKey {
    param([string]$Key)
    $obj = [ordered]@{
        schema_version = '1.0'
        api_key_dpapi  = (Protect-PlainText $Key)
        updated_at     = (Get-Date).ToUniversalTime().ToString('o')
        note           = 'DPAPI CurrentUser；仅本机本用户可解密；禁止打入分发 ZIP'
    }
    Write-JsonFile -Path $script:SecretsPath -Object $obj
    try {
        $acl = Get-Acl -LiteralPath $script:SecretsPath
        $acl.SetAccessRuleProtection($true, $false)
        $me = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
        $rule = New-Object System.Security.AccessControl.FileSystemAccessRule($me, 'FullControl', 'Allow')
        $acl.AddAccessRule($rule)
        Set-Acl -LiteralPath $script:SecretsPath -AclObject $acl
    } catch { Write-LauncherLog "设置密钥文件 ACL 失败: $($_.Exception.Message)" 'WARN' }
}

function Get-BindHost {
    param($Settings)
    if ($Settings.bind_mode -eq 'lan' -and $Settings.lan_ip) { return [string]$Settings.lan_ip }
    return '127.0.0.1'
}

function Get-TierEntries {
    $model = Get-ModelConfig
    $list = @()
    foreach ($t in $model.tiers) {
        $prof = $null
        if ($t.available -and $t.file) {
            $p = Join-Path $script:ProfilesDir ([string]$t.file)
            if (Test-Path -LiteralPath $p) { $prof = ConvertTo-Hashtable (Read-JsonFile $p) }
        }
        $list += [pscustomobject]@{
            Slot      = [string]$t.slot
            Id        = [string]$t.id
            Available = [bool]($t.available -and $null -ne $prof)
            Reason    = if ($t.Contains('reason')) { [string]$t.reason } else { '当前模型未配置该档位' }
            Profile   = $prof
        }
    }
    return $list
}

function Get-ProfileIds {
    return @(Get-TierEntries | Where-Object { $_.Available } | ForEach-Object { $_.Id })
}

function Get-Profile {
    param([string]$Id)
    $p = Join-Path $script:ProfilesDir ($Id + '.json')
    if (-not (Test-Path -LiteralPath $p)) { throw "未知或不可用配置档: $Id" }
    $prof = ConvertTo-Hashtable (Read-JsonFile $p)
    foreach ($k in 'id', 'label', 'context_tokens', 'args', 'model_name') {
        if (-not $prof.Contains($k)) { throw "配置档 $Id 缺少字段 $k" }
    }
    return $prof
}

function Get-Manifest {
    if (-not (Test-Path -LiteralPath $script:ManifestPath)) { return $null }
    return (ConvertTo-Hashtable (Read-JsonFile $script:ManifestPath))
}

function Get-Sha256 {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Test-Assets {
    param($Settings, [switch]$NoHash)
    $errors = New-Object System.Collections.ArrayList
    $manifest = Get-Manifest
    if ($null -eq $manifest) { [void]$errors.Add('缺少 config\assets.manifest.json，无法校验模型资产'); return $errors }
    $root = [string]$Settings.model_dir
    if ([string]::IsNullOrWhiteSpace($root)) { [void]$errors.Add('未配置模型资产目录，请按菜单 4 设置外部模型目录'); return $errors }
    if (-not (Test-Path -LiteralPath $root)) { [void]$errors.Add("模型目录不存在: $root"); return $errors }
    $total = @($manifest.files).Count
    $i = 0
    foreach ($f in $manifest.files) {
        $i++
        $p = Join-Path $root ([string]$f.rel)
        if (-not (Test-Path -LiteralPath $p)) { [void]$errors.Add("缺少模型资产文件: $($f.rel)"); continue }
        $item = Get-Item -LiteralPath $p
        if ($item.Length -ne [int64]$f.bytes) { [void]$errors.Add("文件大小不符: $($f.rel) 期望 $($f.bytes) 实际 $($item.Length)"); continue }
        if ($NoHash -or -not $Settings.verify_assets) { continue }
        $key = $p.ToLowerInvariant()
        $cache = $null
        if ($Settings.fingerprints.Contains($key)) { $cache = $Settings.fingerprints[$key] }
        $mtime = $item.LastWriteTimeUtc.ToString('o')
        if ($cache -and [int64]$cache.size -eq $item.Length -and [string]$cache.mtime -eq $mtime -and $cache.sha256) {
            if ([string]$f.sha256 -and ([string]$cache.sha256).ToLowerInvariant() -ne ([string]$f.sha256).ToLowerInvariant()) {
                [void]$errors.Add("指纹不符(缓存): $($f.rel)")
            }
            continue
        }
        Write-Host ("  校验 {0}/{1} {2} ..." -f $i, $total, $f.rel) -NoNewline
        $h = Get-Sha256 $p
        if ([string]$f.sha256 -and $h -ne ([string]$f.sha256).ToLowerInvariant()) {
            Write-Host ' FAIL' -ForegroundColor Red
            [void]$errors.Add("指纹不符: $($f.rel) 期望 $($f.sha256) 实际 $h")
        } else {
            Write-Host ' OK' -ForegroundColor Green
            $Settings.fingerprints[$key] = [ordered]@{ size = $item.Length; mtime = $mtime; sha256 = $h }
        }
    }
    return $errors
}

function Get-OsInfo {
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        return [pscustomobject]@{
            Caption = ([string]$os.Caption).Replace('Microsoft ', '').Trim()
            Version = [string]$os.Version
        }
    } catch {
        return [pscustomobject]@{ Caption = 'Windows'; Version = 'unknown' }
    }
}

function Get-CpuLoadPercent {
    try {
        $vals = @(Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Where-Object { $null -ne $_.LoadPercentage } | ForEach-Object { [double]$_.LoadPercentage })
        if ($vals.Count -gt 0) { return [math]::Round(($vals | Measure-Object -Average).Average, 1) }
    } catch { }
    return $null
}

function Get-GpuInfo {
    try {
        $line = & nvidia-smi --query-gpu=name,memory.total,memory.used,memory.free,utilization.gpu,power.draw,temperature.gpu,driver_version --format=csv,noheader,nounits 2>$null | Select-Object -First 1
        if (-not $line) { return $null }
        $p = $line -split ',' | ForEach-Object { $_.Trim() }
        return [pscustomobject]@{
            Name = $p[0]; TotalMiB = [int]$p[1]; UsedMiB = [int]$p[2]; FreeMiB = [int]$p[3]
            Util = [int]$p[4]; Power = [double]$p[5]; Temp = [int]$p[6]; Driver = $p[7]
        }
    } catch { return $null }
}

function Get-GpuProcesses {
    try {
        $lines = & nvidia-smi --query-compute-apps=pid,process_name,used_memory --format=csv,noheader,nounits 2>$null
        return @($lines | Where-Object { $_ -and $_.Trim() } | ForEach-Object {
            $p = $_ -split ',' | ForEach-Object { $_.Trim() }
            [pscustomobject]@{ Pid = [int]$p[0]; Name = $p[1]; UsedMiB = [int]$p[2] }
        })
    } catch { return @() }
}

function Get-RamInfo {
    $os = Get-CimInstance Win32_OperatingSystem
    return [pscustomobject]@{
        TotalGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        FreeGB  = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    }
}

function Test-PortFree {
    param([string]$BindHost, [int]$Port)
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $task = $client.ConnectAsync($BindHost, $Port)
        if ($task.Wait(300) -and $client.Connected) { return $false }
        return $true
    } catch { return $true } finally { $client.Dispose() }
}

function Get-PortOwner {
    param([int]$Port)
    try {
        $c = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($c) {
            $p = Get-Process -Id $c.OwningProcess -ErrorAction SilentlyContinue
            return "$($p.ProcessName) (PID $($c.OwningProcess))"
        }
    } catch { }
    return '未知进程'
}

function Get-ProcessIdentity {
    param([int]$ProcessId)
    try {
        $p = Get-Process -Id $ProcessId -ErrorAction Stop
        $c = Get-CimInstance Win32_Process -Filter "ProcessId=$ProcessId" -ErrorAction SilentlyContinue
        return [pscustomobject]@{
            Pid = $ProcessId
            StartTimeUtc = $p.StartTime.ToUniversalTime().ToString('o')
            Path = $p.Path
            CommandLine = if ($c) { [string]$c.CommandLine } else { '' }
        }
    } catch { return $null }
}

function Test-StartTimeClose {
    param($A, $B)
    try {
        $ta = if ($A -is [datetime]) { $A.ToUniversalTime() } else { [datetime]::Parse([string]$A, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind).ToUniversalTime() }
        $tb = if ($B -is [datetime]) { $B.ToUniversalTime() } else { [datetime]::Parse([string]$B, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind).ToUniversalTime() }
        return ([math]::Abs(($ta - $tb).TotalSeconds) -le 2)
    } catch { return $false }
}

function Get-NullInput {
    if (-not (Test-Path -LiteralPath $script:StateDir)) { New-Item -ItemType Directory -Path $script:StateDir -Force | Out-Null }
    $p = Join-Path $script:StateDir 'null.in'
    if (-not (Test-Path -LiteralPath $p)) { [IO.File]::WriteAllText($p, '', $script:Utf8) }
    return $p
}

function Find-OwnedChatServers {
    param($Settings)
    $needle = '-ChatPort ' + [string]$Settings.chat_port
    $list = @()
    foreach ($c in Get-CimInstance Win32_Process -Filter "Name='pwsh.exe' OR Name='powershell.exe'" -ErrorAction SilentlyContinue) {
        if ($c.CommandLine -and $c.CommandLine.Contains($needle) -and $c.CommandLine -match 'ChatWebServer\.ps1') {
            $list += [pscustomobject]@{ Pid = [int]$c.ProcessId; CommandLine = [string]$c.CommandLine }
        }
    }
    return $list
}

function Start-FallbackChatServer {
    param($Settings, $Profile, [int]$UpstreamPort, [bool]$RequireKey)
    $argList = @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $script:ChatScript,
        '-ChatPort', [string]$Settings.chat_port,
        '-ApiHost', (Get-BindHost $Settings),
        '-ApiPort', [string]$UpstreamPort,
        '-ModelName', [string]$Profile.model_name,
        '-DisplayName', [string]$Profile.label,
        '-ContextTokens', [string]$Profile.context_tokens,
        '-HtmlPath', $script:ChatHtml,
        '-SecretsFile', $script:SecretsPath
    )
    if ($RequireKey) { $argList += '-RequireClientKey' }
    $quoted = $argList | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
    $out = Join-Path $script:LogDir ('chat-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.out.log')
    $err = Join-Path $script:LogDir ('chat-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.err.log')
    $p = Start-Process -FilePath $script:PowerShellExe -ArgumentList ($quoted -join ' ') -WorkingDirectory $script:Root -PassThru -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError $err -RedirectStandardInput (Get-NullInput)
    $url = "http://127.0.0.1:$($Settings.chat_port)/api/info"
    $deadline = (Get-Date).AddSeconds(20)
    while ((Get-Date) -lt $deadline) {
        if ($p.HasExited) { throw "备用聊天页服务退出: $(Get-Content -LiteralPath $err -Tail 5 -ErrorAction SilentlyContinue)" }
        try {
            $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 2
            if ($r.StatusCode -eq 200) { return [pscustomobject]@{ Pid = $p.Id; Out = $out; Err = $err } }
        } catch { }
        Start-Sleep -Milliseconds 400
    }
    throw '备用聊天页服务 20 秒内未就绪'
}

function Stop-FallbackChatServer {
    param($State, $Settings)
    $pidValue = 0
    if ($State -and $State.chat -and $State.chat.pid) { $pidValue = [int]$State.chat.pid }
    if ($pidValue -le 0 -and $Settings) {
        $found = @(Find-OwnedChatServers -Settings $Settings)
        if ($found.Count -eq 1) { $pidValue = $found[0].Pid }
    }
    if ($pidValue -le 0) { return }
    $id = Get-ProcessIdentity -ProcessId $pidValue
    if (-not $id) { return }
    if ($id.CommandLine -notmatch 'ChatWebServer\.ps1') { Write-LauncherLog "拒绝停止非备用聊天页进程 PID $pidValue" 'WARN'; return }
    try { taskkill /PID $pidValue /T /F 2>&1 | Out-Null } catch { }
}

function Get-InstanceState {
    param($Settings)
    $adapter = Get-AdapterConfig
    return (Get-AdapterInstanceState -Settings $Settings -Adapter $adapter -Root $script:Root)
}

function Get-PrimaryWebUrl {
    param($Settings, $State)
    $adapter = Get-AdapterConfig
    if ($adapter.capabilities.native_web) {
        return (Get-AdapterWebUrl -State $State -Settings $Settings -Adapter $adapter)
    }
    $port = if ($State -and $State.chat_port) { [int]$State.chat_port } else { [int]$Settings.chat_port }
    return "http://127.0.0.1:$port/"
}

function Start-ModelService {
    param($Settings, [string]$ProfileId, [switch]$NoBrowser)
    $adapter = Get-AdapterConfig
    $model = Get-ModelConfig
    $inst = Get-InstanceState -Settings $Settings
    if (-not $inst.Running -and $inst.Reason -match 'mismatch') {
        throw "检测到状态文件与现有进程身份不一致（$($inst.Reason)），拒绝覆盖启动；请先人工核对"
    }
    if ($inst.Running) {
        if ($inst.State.profile -eq $ProfileId) {
            return [pscustomobject]@{ Already = $true; State = $inst.State; WebUrl = (Get-PrimaryWebUrl -Settings $Settings -State $inst.State); NativeWeb = [bool]$adapter.capabilities.native_web }
        }
        throw "模型已在运行（档位 $($inst.State.profile_label)），请先停止（9）或重启切档（R）"
    }

    $prof = Get-Profile $ProfileId
    $rtErrors = @(Test-AdapterRuntime -Adapter $adapter -Settings $Settings -Root $script:Root)
    if ($rtErrors.Count -gt 0) {
        throw ("随包引擎/控制组件不完整:`r`n  - " + ($rtErrors -join "`r`n  - "))
    }

    $gpu = Get-GpuInfo
    if (-not $gpu) { throw '未检测到 NVIDIA GPU（nvidia-smi 不可用）' }
    $foreign = @(Get-GpuProcesses | Where-Object { $_.UsedMiB -gt 300 })
    if ($gpu.UsedMiB -gt 1500) {
        $names = ($foreign | ForEach-Object { "$($_.Name)[$($_.Pid)] $($_.UsedMiB)MiB" }) -join '; '
        throw "GPU 已被其他任务占用 $($gpu.UsedMiB) MiB（$names）。请先确认归属并释放，启动器不抢占。"
    }
    $minVram = [int]$model.min_free_vram_mib
    if ($gpu.FreeMiB -lt $minVram) { throw "GPU 空闲显存不足: $($gpu.FreeMiB) MiB < $minVram MiB" }
    $ram = Get-RamInfo
    $minRam = [double]$model.min_free_ram_gb
    if ($ram.FreeGB -lt $minRam) { throw "系统可用内存不足: $($ram.FreeGB) GB < $minRam GB" }

    if (-not (Test-PortFree -BindHost '127.0.0.1' -Port ([int]$Settings.port))) {
        throw "端口 $($Settings.port) 已被占用：$(Get-PortOwner ([int]$Settings.port))"
    }
    if (-not $adapter.capabilities.native_web) {
        if (-not (Test-PortFree -BindHost '127.0.0.1' -Port ([int]$Settings.chat_port))) {
            throw "备用聊天端口 $($Settings.chat_port) 已被占用：$(Get-PortOwner ([int]$Settings.chat_port))"
        }
    }
    if ($Settings.bind_mode -eq 'lan') {
        if (-not $Settings.lan_ip) { throw 'LAN 模式未选择局域网 IPv4 接口（请在菜单 5 选择）' }
        if (-not (Test-PortFree -BindHost $Settings.lan_ip -Port ([int]$Settings.port))) {
            throw "LAN 端口 $($Settings.port) 已被占用：$(Get-PortOwner ([int]$Settings.port))"
        }
    }

    Write-Host '  检查外部模型资产（原地只读引用，首次全量 SHA256 后按大小/时间缓存）...' -ForegroundColor Cyan
    $assetErrors = @(Test-Assets -Settings $Settings)
    if ($assetErrors.Count -gt 0) {
        Save-Settings $Settings
        throw ("模型资产校验失败:`r`n  - " + ($assetErrors -join "`r`n  - "))
    }
    Save-Settings $Settings

    $key = ''
    $requireKey = $false
    if ($Settings.bind_mode -eq 'lan') {
        $requireKey = $true
        $key = Get-ApiKey
        if (-not $key) {
            $key = New-ApiKey
            Set-ApiKey $key
            Write-Host '  已生成 LAN API Key（DPAPI 加密保存于本机，不写入配置或日志）' -ForegroundColor Yellow
        }
    }

    $started = Start-AdapterService -Profile $prof -Settings $Settings -Adapter $adapter -Root $script:Root -ApiKey $key

    $chat = $null
    $useNativeWeb = [bool]$adapter.capabilities.native_web
    if (-not $useNativeWeb) {
        $chat = Start-FallbackChatServer -Settings $Settings -Profile $prof -UpstreamPort ([int]$Settings.port) -RequireKey $requireKey
    }

    $bindHost = Get-BindHost $Settings
    $state = [ordered]@{
        schema_version   = '1.0'
        package_version  = [string]$model.package_version
        model_id         = [string]$model.model_id
        engine_id        = [string]$adapter.engine_id
        native_web       = $useNativeWeb
        profile          = $ProfileId
        profile_label    = [string]$prof.short_label
        context_tokens   = [int]$prof.context_tokens
        bind_mode        = [string]$Settings.bind_mode
        host             = $bindHost
        port             = [int]$Settings.port
        chat_port        = [int]$Settings.chat_port
        thinking_mode    = [string]$Settings.thinking_mode
        api_key_required = $requireKey
        started_at       = (Get-Date).ToUniversalTime().ToString('o')
        control          = $started.Control
        chat             = if ($chat) { [ordered]@{ pid = $chat.Pid; out_log = $chat.Out; err_log = $chat.Err } } else { $null }
    }
    $webUrl = Get-PrimaryWebUrl -Settings $Settings -State $state
    $state.web_url = $webUrl

    Write-JsonFile -Path $script:StatePath -Object $state
    $Settings.last_started_at = $state.started_at
    $Settings.last_profile = $ProfileId
    Save-Settings $Settings

    if (-not $NoBrowser -and $Settings.auto_open) {
        try {
            Start-Process $webUrl | Out-Null
            Write-LauncherLog "OPEN web=$webUrl native=$useNativeWeb"
        } catch {
            Write-LauncherLog "自动打开浏览器失败: $($_.Exception.Message)" 'WARN'
        }
    }

    return [pscustomobject]@{
        Already   = $false
        State     = $state
        WebUrl    = $webUrl
        NativeWeb = $useNativeWeb
        Ready     = $started.Ready
    }
}

function Stop-ModelService {
    param($Settings, [switch]$Force)
    $adapter = Get-AdapterConfig
    $inst = Get-InstanceState -Settings $Settings
    $state = $inst.State
    if (-not $inst.Running) {
        if ($inst.Reason -eq 'process-gone' -or $inst.Reason -eq 'no-state') {
            $recovered = @(Find-AdapterOwnedProcesses -Settings $Settings -Adapter $adapter -Root $script:Root)
            if ($recovered.Count -gt 1) {
                throw ("发现 {0} 个由本启动器启动的服务进程，拒绝自动停止，请人工核对: {1}" -f $recovered.Count, (($recovered | ForEach-Object { $_.Pid }) -join ','))
            }
            if ($recovered.Count -eq 1) {
                Write-LauncherLog ("STOP recover from state loss: pid=" + $recovered[0].Pid) 'WARN'
                $state = $recovered[0].State
            } else {
                if (Test-Path -LiteralPath $script:StatePath) { Remove-Item -LiteralPath $script:StatePath -Force }
                return [pscustomobject]@{ Stopped = $false; Message = "未发现由本启动器运行的服务（$($inst.Reason)）" }
            }
        } else {
            throw "状态与进程身份不一致（$($inst.Reason)），拒绝停止以免误杀；请人工核对后重试"
        }
    }

    $key = if ($state.api_key_required) { Get-ApiKey } else { '' }
    if (-not $Force) {
        $tel = Get-AdapterTelemetry -State $state -Settings $Settings -ApiKey $key
        if ($tel -and $tel.LiveState -and $tel.LiveState -notin @('idle', 'unloaded', 'unavailable')) {
            throw "当前仍有活动请求（状态=$($tel.LiveState)），已取消停止；请等生成完成或确认后再停"
        }
    }

    Stop-FallbackChatServer -State $state -Settings $Settings
    Stop-AdapterService -State $state -Settings $Settings -Adapter $adapter -Root $script:Root -Force:$Force

    $portDeadline = (Get-Date).AddSeconds(20)
    while ((Get-Date) -lt $portDeadline) {
        if (Test-PortFree -BindHost '127.0.0.1' -Port ([int]$state.port)) { break }
        Start-Sleep -Milliseconds 400
    }
    $gpu = Get-GpuInfo
    Remove-Item -LiteralPath $script:StatePath -Force -ErrorAction SilentlyContinue
    Write-LauncherLog ("STOP profile=$($state.profile) gpu_used=$(if ($gpu) { $gpu.UsedMiB } else { 'n/a' })")
    return [pscustomobject]@{
        Stopped      = $true
        GpuUsedMiB   = if ($gpu) { $gpu.UsedMiB } else { $null }
        PortFree     = (Test-PortFree -BindHost '127.0.0.1' -Port ([int]$state.port))
        ChatPortFree = if ($adapter.capabilities.native_web) { $true } else { (Test-PortFree -BindHost '127.0.0.1' -Port ([int]$state.chat_port)) }
    }
}

function Open-PrimaryWebPage {
    param($Settings)
    $inst = Get-InstanceState -Settings $Settings
    if (-not $inst.Running) { throw '模型服务未运行，请先启动档位 1/2/3' }
    $url = Get-PrimaryWebUrl -Settings $Settings -State $inst.State
    Start-Process $url | Out-Null
    Write-LauncherLog "OPEN manual web=$url"
    return $url
}

function Get-ServiceSnapshot {
    param($Settings)
    $inst = Get-InstanceState -Settings $Settings
    $gpu = Get-GpuInfo
    $ram = Get-RamInfo
    $cpu = Get-CpuLoadPercent
    if (-not $inst.Running) {
        return [pscustomobject]@{ Running = $false; Reason = $inst.Reason; Gpu = $gpu; Ram = $ram; Cpu = $cpu; Telemetry = $null }
    }
    $key = if ($inst.State.api_key_required) { Get-ApiKey } else { '' }
    $tel = Get-AdapterTelemetry -State $inst.State -Settings $Settings -ApiKey $key
    return [pscustomobject]@{ Running = $true; State = $inst.State; Gpu = $gpu; Ram = $ram; Cpu = $cpu; Telemetry = $tel }
}
