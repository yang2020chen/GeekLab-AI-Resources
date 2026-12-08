# Strata 引擎适配器（对应 Strata 0.1.75.1 / control 0.2.28）
# 本文件实现 template/references/ADAPTER_SPEC.md 约定的全部适配函数

function Get-StrataDirs {
    param($Adapter, [string]$Root)
    $engRel = if ($Adapter.engine_rel) { [string]$Adapter.engine_rel } else { 'engine' }
    $ctlRel = if ($Adapter.control_rel) { [string]$Adapter.control_rel } else { 'control' }
    return [pscustomobject]@{
        EngineDir  = (Join-Path $Root $engRel)
        ControlDir = (Join-Path $Root $ctlRel)
    }
}

function Get-AdapterEngineSummary {
    param($Adapter, [string]$Root)
    $dirs = Get-StrataDirs -Adapter $Adapter -Root $Root
    $engVer = ''
    $buildId = ''
    $ctlVer = ''
    try {
        $compPath = Join-Path $dirs.EngineDir 'engine-component.json'
        if (Test-Path -LiteralPath $compPath) {
            $comp = Read-JsonFile $compPath
            $engVer = [string]$comp.version
            $buildId = [string]$comp.build_id
        }
    } catch { }
    try {
        $verPath = Join-Path $dirs.ControlDir 'VERSION'
        if (Test-Path -LiteralPath $verPath) {
            $ctlVer = ([IO.File]::ReadAllText($verPath, $script:Utf8)).Trim()
        }
    } catch { }
    $disp = if ($engVer -and $ctlVer) {
        "Strata Q4 Lite $engVer ($buildId) / control $ctlVer"
    } else {
        [string]$Adapter.engine_display
    }
    return [pscustomobject]@{
        engine_version = $engVer
        build_id       = $buildId
        control_version = $ctlVer
        display        = $disp
    }
}

function Test-AdapterRuntime {
    param($Adapter, $Settings, [string]$Root)
    $errs = New-Object System.Collections.ArrayList
    $dirs = Get-StrataDirs -Adapter $Adapter -Root $Root
    if (-not (Test-Path -LiteralPath $dirs.EngineDir)) {
        [void]$errs.Add("缺少随包引擎目录: $($dirs.EngineDir)")
    } else {
        foreach ($f in $Adapter.required_engine_files) {
            $p = Join-Path $dirs.EngineDir ([string]$f.rel)
            if (-not (Test-Path -LiteralPath $p)) {
                [void]$errs.Add("缺少引擎必需文件: engine\$($f.rel)")
            }
        }
    }
    if (-not (Test-Path -LiteralPath $dirs.ControlDir)) {
        [void]$errs.Add("缺少随包 control 目录: $($dirs.ControlDir)")
    } else {
        foreach ($rel in $Adapter.required_control_files) {
            $p = Join-Path $dirs.ControlDir ([string]$rel)
            if (-not (Test-Path -LiteralPath $p)) {
                [void]$errs.Add("缺少 control 必需文件: control\$rel")
            }
        }
    }
    return $errs
}

function New-AdapterRunConfig {
    param($Profile, $Settings, $Adapter, [string]$Root)
    $dirs = Get-StrataDirs -Adapter $Adapter -Root $Root
    $resolvedArgs = @()
    foreach ($a in $Profile.args) {
        $s = [string]$a
        $s = $s.Replace('{MODEL_DIR}', [string]$Settings.model_dir)
        $s = $s.Replace('{ENGINE_DIR}', $dirs.EngineDir)
        $s = $s.Replace('{CONTROL_DIR}', $dirs.ControlDir)
        $resolvedArgs += $s
    }
    $effort = if ($Settings.thinking_mode) { [string]$Settings.thinking_mode } elseif ($Profile.Contains('reasoning_effort')) { [string]$Profile.reasoning_effort } else { 'off' }
    if ($effort -eq 'none') { $effort = 'off' }
    $cfg = [ordered]@{
        exe              = (Join-Path $dirs.EngineDir 'strata.exe')
        args             = $resolvedArgs
        gpu              = @(0)
        env              = $Profile.env
        sampling         = $Profile.sampling
        model_name       = [string]$Profile.model_name
        tokenizer        = ([string]$Profile.tokenizer).Replace('{MODEL_DIR}', [string]$Settings.model_dir)
        host             = (Get-BindHost $Settings)
        reasoning_effort = $effort
        open_browser     = $false
    }
    $path = Join-Path $Root ('state\run-' + [string]$Profile.id + '.json')
    Write-JsonFile -Path $path -Object $cfg
    return $path
}

function Wait-StrataReady {
    param($Process, [string]$ReadyFile, [string]$ErrLog, [int]$TimeoutSec = 300)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    $lastShown = ''
    while ((Get-Date) -lt $deadline) {
        if ($Process.HasExited) { return @{ Ok = $false; Message = 'Strata 服务进程提前退出' } }
        if (Test-Path -LiteralPath $ReadyFile) {
            try {
                $r = Read-JsonFile $ReadyFile
                if ($r) { return @{ Ok = $true; Ready = (ConvertTo-Hashtable $r) } }
            } catch { }
        }
        if (Test-Path -LiteralPath $ErrLog) {
            $tail = Get-Content -LiteralPath $ErrLog -Tail 6 -ErrorAction SilentlyContinue
            foreach ($line in $tail) {
                if (-not $line) { continue }
                $show = $line.Trim()
                if ($show.Length -gt 120) { $show = $show.Substring(0, 120) + '...' }
                if ($show -ne $lastShown -and ($line -match 'ready:|loading|prepar|expert|arena|KV|context|error|错误|失败')) {
                    Write-Host ("  " + $show) -ForegroundColor DarkGray
                    $lastShown = $show
                }
                if ($line -match 'ready: (http://\S+)') { return @{ Ok = $true; Ready = @{ url = $matches[1] } } }
            }
        }
        Start-Sleep -Milliseconds 800
    }
    return @{ Ok = $false; Message = "等待 Strata 就绪超时(${TimeoutSec}s)" }
}

function Test-StrataProcessIsOurs {
    param($Identity, $Adapter, [string]$Root)
    if (-not $Identity -or -not $Identity.Path) { return $false }
    $dirs = Get-StrataDirs -Adapter $Adapter -Root $Root
    $expectExe = Join-Path $dirs.ControlDir 'python\python.exe'
    if (([IO.Path]::GetFullPath($Identity.Path)).ToLowerInvariant() -ne ([IO.Path]::GetFullPath($expectExe)).ToLowerInvariant()) { return $false }
    if ($Identity.CommandLine -notmatch 'serve\.server|strata\.py') { return $false }
    return $true
}

function Find-StrataServers {
    param($Adapter, [string]$Root)
    $dirs = Get-StrataDirs -Adapter $Adapter -Root $Root
    $expectExe = ([IO.Path]::GetFullPath((Join-Path $dirs.ControlDir 'python\python.exe'))).ToLowerInvariant()
    $needle = Join-Path $Root 'state\run-'
    $list = @()
    foreach ($c in Get-CimInstance Win32_Process -Filter "Name='python.exe'" -ErrorAction SilentlyContinue) {
        if ($c.CommandLine -and $c.CommandLine.Contains($needle) -and $c.CommandLine -match 'serve\.server|strata\.py') {
            $p = Get-Process -Id $c.ProcessId -ErrorAction SilentlyContinue
            if ($p -and $p.Path -and ([IO.Path]::GetFullPath($p.Path)).ToLowerInvariant() -eq $expectExe) {
                $list += [pscustomobject]@{
                    Pid          = [int]$c.ProcessId
                    StartTimeUtc = $p.StartTime.ToUniversalTime().ToString('o')
                    Path         = $p.Path
                    CommandLine  = [string]$c.CommandLine
                }
            }
        }
    }
    return $list
}

function Find-StrataSupervisors {
    param($Adapter, [string]$Root)
    $dirs = Get-StrataDirs -Adapter $Adapter -Root $Root
    $expectExe = ([IO.Path]::GetFullPath((Join-Path $dirs.ControlDir 'python\python.exe'))).ToLowerInvariant()
    $needle = Join-Path $Root 'state\run-'
    $list = @()
    foreach ($c in Get-CimInstance Win32_Process -Filter "Name='python.exe'" -ErrorAction SilentlyContinue) {
        if ($c.CommandLine -and $c.CommandLine.Contains($needle) -and $c.CommandLine -match 'serve_supervisor\.py') {
            $p = Get-Process -Id $c.ProcessId -ErrorAction SilentlyContinue
            if (-not $p -or -not $p.Path) { continue }
            if (([IO.Path]::GetFullPath($p.Path)).ToLowerInvariant() -ne $expectExe) { continue }
            $m = [regex]::Match([string]$c.CommandLine, '(?i)(?:"([^"]+\.flag)"|([^\s"]+\.flag))\s*$')
            $flag = if ($m.Success) { if ($m.Groups[1].Success) { $m.Groups[1].Value } else { $m.Groups[2].Value } } else { '' }
            $list += [pscustomobject]@{ Pid = [int]$c.ProcessId; CommandLine = [string]$c.CommandLine; StopFlag = $flag }
        }
    }
    return $list
}

function Start-AdapterService {
    param($Profile, $Settings, $Adapter, [string]$Root, [string]$ApiKey)
    $dirs = Get-StrataDirs -Adapter $Adapter -Root $Root
    $runCfg = New-AdapterRunConfig -Profile $Profile -Settings $Settings -Adapter $Adapter -Root $Root
    $readyFile = Join-Path $Root 'state\ready.json'
    Remove-Item -LiteralPath $readyFile -Force -ErrorAction SilentlyContinue

    if (-not (Test-Path -LiteralPath (Join-Path $Root 'logs'))) { New-Item -ItemType Directory -Path (Join-Path $Root 'logs') -Force | Out-Null }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $outLog = Join-Path $Root ("logs\control-$($Profile.id)-$stamp.out.log")
    $errLog = Join-Path $Root ("logs\control-$($Profile.id)-$stamp.err.log")
    $cmdPath = Join-Path $dirs.ControlDir 'bin\strata.cmd'
    $py = Join-Path $dirs.ControlDir 'python\python.exe'
    $supervisor = Join-Path $Root 'core\serve_supervisor.py'
    $stopFlag = Join-Path $Root ('state\stop-' + [string]$Profile.id + '.flag')
    Remove-Item -LiteralPath $stopFlag -Force -ErrorAction SilentlyContinue

    $bindHost = Get-BindHost $Settings
    Write-Host ("  启动 {0}（上下文 {1:N0} tokens，{2}:{3}）..." -f $Profile.short_label, $Profile.context_tokens, $bindHost, $Settings.port) -ForegroundColor Cyan
    Write-LauncherLog ("START profile=$($Profile.id) host=$bindHost port=$($Settings.port) runcfg=$runCfg")

    $oldKey = $env:STRATA_API_KEY
    try {
        if ($ApiKey) { $env:STRATA_API_KEY = $ApiKey } else { Remove-Item Env:STRATA_API_KEY -ErrorAction SilentlyContinue }
        $supArgs = @($supervisor, $cmdPath, $runCfg, $bindHost, [string]$Settings.port, $readyFile, $outLog, $errLog, $stopFlag)
        $quotedSup = $supArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
        $proc = Start-Process -FilePath $py -ArgumentList ($quotedSup -join ' ') -WorkingDirectory $dirs.ControlDir -PassThru -WindowStyle Hidden
    } finally {
        if ($null -ne $oldKey) { $env:STRATA_API_KEY = $oldKey } else { Remove-Item Env:STRATA_API_KEY -ErrorAction SilentlyContinue }
    }

    $ready = Wait-StrataReady -Process $proc -ReadyFile $readyFile -ErrLog $errLog -TimeoutSec 300
    if (-not $ready.Ok) {
        try { taskkill /PID $proc.Id /T /F 2>&1 | Out-Null } catch { }
        throw ("启动失败: {0}`r`n最近日志:`r`n{1}" -f $ready.Message, ((Get-Content -LiteralPath $errLog -Tail 25 -ErrorAction SilentlyContinue) -join "`r`n"))
    }

    $serverPid = 0
    if ($ready.Ready -and $ready.Ready.pid) { $serverPid = [int]$ready.Ready.pid }
    if ($serverPid -le 0) {
        $owned = @(Find-StrataServers -Adapter $Adapter -Root $Root | Where-Object { $_.CommandLine -like ('*' + $runCfg + '*') })
        if ($owned.Count -eq 1) { $serverPid = $owned[0].Pid }
    }
    if ($serverPid -le 0) {
        try { taskkill /PID $proc.Id /T /F 2>&1 | Out-Null } catch { }
        throw '服务已就绪但无法定位服务进程（ready.json 缺少 pid）'
    }
    $srvId = Get-ProcessIdentity -ProcessId $serverPid
    if (-not $srvId -or -not (Test-StrataProcessIsOurs -Identity $srvId -Adapter $Adapter -Root $Root) -or $srvId.CommandLine -notlike ('*' + $runCfg + '*')) {
        try { taskkill /PID $proc.Id /T /F 2>&1 | Out-Null } catch { }
        throw "服务进程身份校验失败（PID $serverPid）"
    }

    return [pscustomobject]@{
        Ready   = $ready.Ready
        Control = [ordered]@{
            cmd_pid          = $proc.Id
            supervisor_pid   = $proc.Id
            server_pid       = $serverPid
            server_start_utc = $srvId.StartTimeUtc
            run_config       = $runCfg
            stop_flag        = $stopFlag
            out_log          = $outLog
            err_log          = $errLog
        }
    }
}

function Send-StrataCtrlBreak {
    param([int]$TargetPid, $Adapter, [string]$Root)
    $dirs = Get-StrataDirs -Adapter $Adapter -Root $Root
    $py = Join-Path $dirs.ControlDir 'python\python.exe'
    $brk = Join-Path $Root 'core\send_ctrl_break.py'
    if (-not (Test-Path -LiteralPath $py) -or -not (Test-Path -LiteralPath $brk)) { return $false }
    foreach ($evt in 0, 1) {
        try {
            $out = & $py $brk $TargetPid $evt 2>&1
            $code = $LASTEXITCODE
            Write-LauncherLog ("Ctrl event={0} pid={1} exit={2} out={3}" -f $evt, $TargetPid, $code, (($out | Out-String).Trim()))
            if ($code -eq 0) { return $true }
        } catch { }
    }
    return $false
}

function Stop-AdapterService {
    param($State, $Settings, $Adapter, [string]$Root, [switch]$Force)
    $srvPid = [int]$State.control.server_pid
    Write-Host "  停止 Strata 服务 PID $srvPid ..." -ForegroundColor Cyan
    $stopFlag = [string]$State.control.stop_flag
    if ($stopFlag) {
        [IO.File]::WriteAllText($stopFlag, 'stop', $script:Utf8)
        Write-Host '  已请求优雅停止（关闭 owner-pipe，服务将 drain 后退出）...' -ForegroundColor DarkGray
    } else {
        $ok = Send-StrataCtrlBreak -TargetPid $srvPid -Adapter $Adapter -Root $Root
        if ($ok) { Write-Host '  已发送 Ctrl+Break，等待模型卸载...' -ForegroundColor DarkGray }
    }
    $deadline = (Get-Date).AddSeconds(90)
    while ((Get-Date) -lt $deadline) {
        if (-not (Get-Process -Id $srvPid -ErrorAction SilentlyContinue)) { break }
        Start-Sleep -Milliseconds 500
    }
    if (Get-Process -Id $srvPid -ErrorAction SilentlyContinue) {
        Write-Host '  正常退出超时，对已核实进程树作有限终止...' -ForegroundColor Yellow
        try { taskkill /PID $srvPid /T /F 2>&1 | Out-Null } catch { }
    }
    $supPid = 0
    if ($State.control.supervisor_pid) { $supPid = [int]$State.control.supervisor_pid }
    elseif ($State.control.cmd_pid) { $supPid = [int]$State.control.cmd_pid }
    if ($supPid -gt 0) {
        $supDeadline = (Get-Date).AddSeconds(10)
        while ((Get-Date) -lt $supDeadline -and (Get-Process -Id $supPid -ErrorAction SilentlyContinue)) { Start-Sleep -Milliseconds 300 }
        if (Get-Process -Id $supPid -ErrorAction SilentlyContinue) {
            try { taskkill /PID $supPid /T /F 2>&1 | Out-Null } catch { }
        }
    }
}

function Get-AdapterInstanceState {
    param($Settings, $Adapter, [string]$Root)
    $st = Read-JsonFile (Join-Path $Root 'state\instance.json')
    if (-not $st) { return [pscustomobject]@{ Running = $false; Reason = 'no-state' } }
    $st = ConvertTo-Hashtable $st
    $srv = [int]$st.control.server_pid
    $id = Get-ProcessIdentity -ProcessId $srv
    if (-not $id) { return [pscustomobject]@{ Running = $false; Reason = 'process-gone'; State = $st } }
    if (-not (Test-StartTimeClose $id.StartTimeUtc $st.control.server_start_utc)) {
        return [pscustomobject]@{ Running = $false; Reason = 'start-time-mismatch'; State = $st }
    }
    $dirs = Get-StrataDirs -Adapter $Adapter -Root $Root
    $expectExe = Join-Path $dirs.ControlDir 'python\python.exe'
    if ($id.Path -and ([IO.Path]::GetFullPath($id.Path)).ToLowerInvariant() -ne ([IO.Path]::GetFullPath($expectExe)).ToLowerInvariant()) {
        return [pscustomobject]@{ Running = $false; Reason = "exe-mismatch:$($id.Path)"; State = $st }
    }
    if ($id.CommandLine -notmatch 'serve\.server|strata\.py') {
        return [pscustomobject]@{ Running = $false; Reason = 'cmdline-mismatch'; State = $st }
    }
    if ($st.control.run_config -and $id.CommandLine -notlike ('*' + [string]$st.control.run_config + '*')) {
        return [pscustomobject]@{ Running = $false; Reason = 'profile-mismatch'; State = $st }
    }
    return [pscustomobject]@{ Running = $true; Reason = 'ok'; State = $st; Identity = $id }
}

function Find-AdapterOwnedProcesses {
    param($Settings, $Adapter, [string]$Root)
    $owned = @(Find-StrataServers -Adapter $Adapter -Root $Root)
    $out = @()
    foreach ($o in $owned) {
        $runPath = ''
        $rm = [regex]::Match([string]$o.CommandLine, '(?i)--config\s+"?([^"]*?run-[^"]*?\.json)')
        if ($rm.Success) { $runPath = $rm.Groups[1].Value }
        $sup = @()
        if ($runPath) { $sup = @(Find-StrataSupervisors -Adapter $Adapter -Root $Root | Where-Object { $_.CommandLine -like ('*' + $runPath + '*') }) }
        if ($sup.Count -eq 0) {
            $srvCim = Get-CimInstance Win32_Process -Filter ("ProcessId=" + [int]$o.Pid) -ErrorAction SilentlyContinue
            if ($srvCim -and $srvCim.ParentProcessId) {
                $parentCim = Get-CimInstance Win32_Process -Filter ("ProcessId=" + [int]$srvCim.ParentProcessId) -ErrorAction SilentlyContinue
                if ($parentCim -and $parentCim.CommandLine -match 'serve_supervisor\.py') {
                    $fm = [regex]::Match([string]$parentCim.CommandLine, '(?i)(?:"([^"]+\.flag)"|([^\s"]+\.flag))\s*$')
                    $parentFlag = if ($fm.Success) { if ($fm.Groups[1].Success) { $fm.Groups[1].Value } else { $fm.Groups[2].Value } } else { '' }
                    $sup = @([pscustomobject]@{ Pid = [int]$parentCim.ProcessId; StopFlag = $parentFlag })
                }
            }
        }
        $supPid = if ($sup.Count -eq 1) { $sup[0].Pid } else { 0 }
        $supFlag = if ($sup.Count -eq 1) { $sup[0].StopFlag } else { '' }
        $out += [pscustomobject]@{
            Pid = $o.Pid
            State = @{
                host = (Get-BindHost $Settings)
                port = [int]$Settings.port
                chat_port = [int]$Settings.chat_port
                profile = 'recovered'
                control = @{
                    server_pid = $o.Pid
                    cmd_pid = $supPid
                    supervisor_pid = $supPid
                    server_start_utc = $o.StartTimeUtc
                    run_config = $runPath
                    stop_flag = $supFlag
                }
                chat = $null
            }
        }
    }
    return $out
}

function Get-AdapterTelemetry {
    param($State, $Settings, [string]$ApiKey)
    $hostAddr = [string]$State.host
    $port = [int]$State.port
    $headers = @{}
    if ($ApiKey) { $headers['Authorization'] = "Bearer $ApiKey" }
    $m = $null
    try {
        $m = Invoke-RestMethod -Uri "http://${hostAddr}:$port/metrics" -Headers $headers -TimeoutSec 3 -UseBasicParsing
    } catch { return $null }
    if (-not $m) { return $null }

    $liveState = if ($m.live -and $m.live.state) { [string]$m.live.state } else { 'unavailable' }
    $liveText = switch ($liveState) {
        'idle'       { '空闲就绪' }
        'reading'    { '预填推理 (prefill)' }
        'generating' { '生成输出 (decode)' }
        'unloaded'   { '已卸载' }
        default      { $liveState }
    }

    $lastReq = $null
    if ($m.requests -and @($m.requests).Count -gt 0) { $lastReq = $m.requests[0] }

    $lastPP = $null
    if ($liveState -eq 'reading' -and $m.live.prefill_tok_s_mean) {
        $lastPP = [math]::Round([double]$m.live.prefill_tok_s_mean, 1)
    } elseif ($lastReq -and $lastReq.prompt_tokens -and $lastReq.prompt_ms -and [double]$lastReq.prompt_ms -gt 0) {
        $lastPP = [math]::Round(([double]$lastReq.prompt_tokens / ([double]$lastReq.prompt_ms / 1000.0)), 1)
    }

    $lastTG = $null
    if ($liveState -eq 'generating' -and $m.live.tok_s) {
        $lastTG = [math]::Round([double]$m.live.tok_s, 1)
    } elseif ($lastReq -and $lastReq.decode_tok_s) {
        $lastTG = [math]::Round([double]$lastReq.decode_tok_s, 1)
    }

    $lastTTFT = if ($lastReq -and $null -ne $lastReq.first_engine_token_s) { [math]::Round([double]$lastReq.first_engine_token_s, 2) } else { $null }

    $avgPP = if ($m.totals -and $m.totals.prompt_ms -gt 0) { [math]::Round($m.totals.prompt_tokens / ($m.totals.prompt_ms / 1000.0), 1) } else { $null }
    $avgTG = if ($m.totals -and $m.totals.decode_ms -gt 0) { [math]::Round($m.totals.output_tokens / ($m.totals.decode_ms / 1000.0), 1) } else { $null }

    $hitRatePct = if ($lastReq -and $null -ne $lastReq.hit_rate) { [math]::Round([double]$lastReq.hit_rate * 100.0, 1) } else { $null }
    $mtpPct = $null
    if ($m.totals -and $m.totals.drafts_offered -and [double]$m.totals.drafts_offered -gt 0) {
        $mtpPct = [math]::Round(([double]$m.totals.drafts_accepted / [double]$m.totals.drafts_offered) * 100.0, 1)
    } elseif ($lastReq -and $lastReq.drafts_offered -and [double]$lastReq.drafts_offered -gt 0) {
        $mtpPct = [math]::Round(([double]$lastReq.drafts_accepted / [double]$lastReq.drafts_offered) * 100.0, 1)
    }

    return [pscustomobject]@{
        LiveState         = $liveState
        LiveStateText     = $liveText
        Phase             = if ($m.live -and $m.live.phase) { [string]$m.live.phase } else { $null }
        LastPP            = $lastPP
        LastTG            = $lastTG
        LastTTFT          = $lastTTFT
        TotalRequests     = if ($m.totals) { $m.totals.requests } else { $null }
        TotalPromptTokens = if ($m.totals) { $m.totals.prompt_tokens } else { $null }
        TotalOutputTokens = if ($m.totals) { $m.totals.output_tokens } else { $null }
        AvgPP             = $avgPP
        AvgTG             = $avgTG
        KvType            = if ($m.engine) { $m.engine.kv } else { $null }
        KvResident        = if ($m.engine) { $m.engine.kv_resident } else { $null }
        ExpertSlots       = if ($m.engine) { $m.engine.expert_slots } else { $null }
        ExpertCacheMiB    = if ($m.engine) { $m.engine.expert_cache_mib } else { $null }
        HitRatePct        = $hitRatePct
        MtpAcceptPct      = $mtpPct
    }
}

function Set-AdapterRuntimeThinking {
    param($State, $Settings, [string]$ThinkingMode, [string]$ApiKey)
    $hostAddr = [string]$State.host
    $port = [int]$State.port
    $eff = if ($ThinkingMode -eq 'off') { 'none' } else { $ThinkingMode }
    $headers = @{
        'Content-Type' = 'application/json'
        'Origin'       = "http://${hostAddr}:$port"
    }
    if ($ApiKey) { $headers['Authorization'] = "Bearer $ApiKey" }
    $body = (@{ defaults = @{ reasoning_effort = $eff } } | ConvertTo-Json -Compress)
    try {
        Invoke-RestMethod -Uri "http://${hostAddr}:$port/settings" -Method POST -Headers $headers -Body $body -TimeoutSec 3 -UseBasicParsing | Out-Null
        return [pscustomobject]@{ Ok = $true; Message = "已通过 POST /settings 更新 API/服务端默认 reasoning_effort=$eff（原生网页仍以页内 Chat settings 为准）" }
    } catch {
        return [pscustomobject]@{ Ok = $false; Message = "已保存配置，重启后生效（在线同步返回: $($_.Exception.Message)）" }
    }
}

function Get-AdapterWebUrl {
    param($State, $Settings, $Adapter)
    $hostAddr = ''
    if ($State -and $State.host) { $hostAddr = [string]$State.host }
    elseif ($Settings.bind_mode -eq 'lan' -and $Settings.lan_ip) { $hostAddr = [string]$Settings.lan_ip }
    else { $hostAddr = '127.0.0.1' }
    if ($hostAddr -in @('0.0.0.0', '::', '[::]')) { $hostAddr = '127.0.0.1' }
    $port = if ($State -and $State.port) { [int]$State.port } else { [int]$Settings.port }
    $route = if ($Adapter.capabilities -and $Adapter.capabilities.native_web_route) { [string]$Adapter.capabilities.native_web_route } else { '/' }
    if (-not $route.StartsWith('/')) { $route = '/' + $route }
    return "http://${hostAddr}:$port$route"
}
