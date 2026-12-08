# 玩客笔记统一大模型便携启动器 · 统一终端界面渲染器（Terminal UI Template V1.0）
# 禁止在产品目录复制修改；所有视觉与布局组件均复用 template\ui\UiComponents.ps1

function Clear-UiScreen {
    try { Clear-Host } catch { }
}

function Get-ThinkingLabel {
    param([string]$Mode)
    switch ($Mode) {
        'off'    { return 'OFF' }
        'none'   { return 'OFF' }
        'low'    { return 'LOW' }
        'medium' { return 'MEDIUM' }
        'high'   { return 'HIGH' }
        default  { return $Mode }
    }
}

function Get-CompactEngineLine {
    param($Adapter, $Model, $EngineSummary)
    $engShort = if ($Adapter.engine_short_name) { [string]$Adapter.engine_short_name } else { [string]$Adapter.engine_id }
    $ver = if ($EngineSummary -and $EngineSummary.engine_version) { [string]$EngineSummary.engine_version } elseif ($Adapter.engine_version_short) { [string]$Adapter.engine_version_short } else { '' }
    $backend = if ($Adapter.backend_short) { [string]$Adapter.backend_short } else { '' }
    if (-not $backend -and $EngineSummary -and $EngineSummary.build_id -and $EngineSummary.build_id -match 'cuda(\d+)') {
        $backend = 'CUDA ' + $matches[1]
    }
    $quant = if ($Model.quant_short) { [string]$Model.quant_short } elseif ($Model.quant_summary) { ([string]$Model.quant_summary -split '·')[0].Trim() } else { '' }
    $parts = @()
    $parts += if ($ver) { "$engShort $ver" } else { $engShort }
    if ($backend) { $parts += $backend }
    if ($quant) { $parts += $quant }
    return ($parts -join ' · ')
}

function Render-MainMenuScreen {
    param(
        $Settings,
        $Model,
        $Adapter,
        $EngineSummary,
        $Gpu,
        $Ram,
        $InstanceState,
        $Telemetry,
        $Tiers,
        [int]$ForceWidth = 0,
        [switch]$NoClear,
        [switch]$PreviewMode
    )
    if (-not $NoClear) { Clear-UiScreen }
    $w = Get-UiWidth -ForceWidth $ForceWidth
    $badge = if ($PreviewMode) { '[离线预览 · 演示状态]' } else { '' }

    # 1. Top Brand Bar
    Write-UiBrandBar -BrandLeft '玩客笔记 · LLM Launcher' -RightText ([string]$Model.package_version) -Badge $badge -Width $w

    # 2. Prominent Model Name + Compact Engine/Backend/Quant Line
    Write-Host ''
    Write-Host ('  ' + [string]$Model.display_name) -ForegroundColor $script:UiTheme.Primary
    Write-Host ('  ' + (Get-CompactEngineLine -Adapter $Adapter -Model $Model -EngineSummary $EngineSummary)) -ForegroundColor $script:UiTheme.Body
    Write-Host ''

    # 3. Hardware Bars (VRAM & RAM with explicit 可用量)
    if ($Gpu) {
        $vramStat = if ($w -lt 82) {
            "{0}/{1} MiB · 余 {2}" -f $Gpu.UsedMiB, $Gpu.TotalMiB, $Gpu.FreeMiB
        } else {
            "{0} / {1} MiB（可用 {2} MiB）" -f $Gpu.UsedMiB, $Gpu.TotalMiB, $Gpu.FreeMiB
        }
        Write-UiBarRow -Label '显存' -Used ([double]$Gpu.UsedMiB) -Total ([double]$Gpu.TotalMiB) -StatText $vramStat -Width $w
    } else {
        Write-UiRowPair -LeftText '显存' -RightText '不可用（未检测到 NVIDIA GPU）' -LeftColor 'Gray' -RightColor 'DarkYellow' -Width $w
    }
    if ($Ram) {
        $ramUsed = [math]::Round([Math]::Max(0.0, [double]$Ram.TotalGB - [double]$Ram.FreeGB), 1)
        $ramStat = if ($w -lt 82) {
            "{0}/{1} GB · 余 {2}" -f $ramUsed, $Ram.TotalGB, $Ram.FreeGB
        } else {
            "{0} / {1} GB（可用 {2} GB）" -f $ramUsed, $Ram.TotalGB, $Ram.FreeGB
        }
        Write-UiBarRow -Label '内存' -Used $ramUsed -Total ([double]$Ram.TotalGB) -StatText $ramStat -Width $w
    } else {
        Write-UiRowPair -LeftText '内存' -RightText '不可用' -LeftColor 'Gray' -RightColor 'DarkYellow' -Width $w
    }

    Write-Host ''
    Write-UiDivider -Width $w
    Write-Host ''

    # 4. Status Key-Value Block
    if ($InstanceState -and $InstanceState.Running) {
        $sub = if ($Telemetry -and $Telemetry.LiveStateText) { [string]$Telemetry.LiveStateText } else { '就绪' }
        $stText = "● 运行中 · $($InstanceState.State.profile_label) ($sub)"
        Write-UiRowPair -LeftText '运行状态' -RightText $stText -LeftColor 'Gray' -RightColor $script:UiTheme.Ok -Width $w
    } else {
        $reasonSuffix = if ($InstanceState -and $InstanceState.Reason -and $InstanceState.Reason -ne 'no-state') { "（$($InstanceState.Reason)）" } else { '' }
        Write-UiRowPair -LeftText '运行状态' -RightText ("● 未启动$reasonSuffix") -LeftColor 'Gray' -RightColor $script:UiTheme.Warn -Width $w
    }

    if ([string]::IsNullOrWhiteSpace([string]$Settings.model_dir)) {
        Write-UiRowPair -LeftText '模型路径' -RightText '未配置（按 4 设置）' -LeftColor 'Gray' -RightColor $script:UiTheme.Warn -Width $w
    } else {
        $shortP = Format-ShortPath -PathText ([string]$Settings.model_dir) -MaxWidth ([Math]::Max(24, $w - 22))
        Write-UiRowPair -LeftText '模型路径' -RightText ("已配置 · $shortP") -LeftColor 'Gray' -RightColor $script:UiTheme.Ok -Width $w
    }

    $netVal = if ($Settings.bind_mode -eq 'lan' -and $Settings.lan_ip) {
        "LAN $($Settings.lan_ip):$($Settings.port)（需 Key）"
    } else {
        "127.0.0.1:$($Settings.port)"
    }
    $netColor = if ($Settings.bind_mode -eq 'lan' -and $Settings.lan_ip) { $script:UiTheme.Warn } else { $script:UiTheme.Primary }
    Write-UiRowPair -LeftText '网络访问' -RightText $netVal -LeftColor 'Gray' -RightColor $netColor -Width $w

    if ($Adapter.capabilities.thinking_supported) {
        $tkShort = Get-ThinkingLabel ([string]$Settings.thinking_mode)
        $tkVal = if ($Adapter.capabilities.native_web) {
            "$tkShort · 原生网页独立设置"
        } else {
            "$tkShort · 备用网页默认关"
        }
        Write-UiRowPair -LeftText 'API Thinking' -RightText $tkVal -LeftColor 'Gray' -RightColor $script:UiTheme.Primary -Width $w
    } else {
        Write-UiRowPair -LeftText 'API Thinking' -RightText '不可用（当前引擎不支持）' -LeftColor 'Gray' -RightColor $script:UiTheme.Muted -Width $w
    }

    Write-Host ''
    Write-UiDivider -Width $w

    # 5. Launch Tiers Section (3 dedicated rows)
    Write-UiSectionTitle '启动模型'
    Write-Host ''
    $recId = [string]$Model.recommended_tier
    foreach ($t in $Tiers) {
        if ($t.Available) {
            $isRec = ($t.Id -eq $recId)
            $titleName = if ($t.Profile.short_label) { [string]$t.Profile.short_label + '模式' } else { [string]$t.Profile.label }
            $leftTier = "[$($t.Slot)] $titleName"
            $capStr = "{0:N0} tokens" -f [int]$t.Profile.context_tokens
            $rightTier = if ($isRec) { "$capStr · 推荐" } else { $capStr }
            $lCol = if ($isRec) { $script:UiTheme.Accent } else { $script:UiTheme.Primary }
            $rCol = if ($isRec) { $script:UiTheme.Accent } else { $script:UiTheme.Body }
            Write-UiRowPair -LeftText $leftTier -RightText $rightTier -LeftColor $lCol -RightColor $rCol -Width $w
        } else {
            $leftTier = "[$($t.Slot)] 不可用"
            $rightTier = "不可用（$($t.Reason)）"
            Write-UiRowPair -LeftText $leftTier -RightText $rightTier -LeftColor $script:UiTheme.Muted -RightColor $script:UiTheme.Muted -Width $w
        }
    }

    Write-Host ''
    Write-UiDivider -Width $w

    # 6. Config & Maintenance (2-column wide / 1-column narrow)
    $engShort = if ($Adapter.engine_short_name) { [string]$Adapter.engine_short_name } else { [string]$Adapter.engine_id }
    $webTag = if ($Adapter.capabilities.native_web) {
        if ($Adapter.native_web_label) { [string]$Adapter.native_web_label } else { "$engShort 原生网页" }
    } else {
        '备用离线网页'
    }
    $item6Text = if ($Adapter.capabilities.thinking_supported) { '[6] Thinking 设置' } else { '[6] Thinking 设置（不可用）' }
    $item6Color = if ($Adapter.capabilities.thinking_supported) { $script:UiTheme.Primary } else { $script:UiTheme.Muted }

    $leftMenu = @(
        @{ Text = '[4] 设置模型路径'; Color = $script:UiTheme.Primary },
        @{ Text = '[5] 局域网及端口'; Color = $script:UiTheme.Primary },
        @{ Text = $item6Text; Color = $item6Color },
        @{ Text = "[7] 打开 $webTag"; Color = $script:UiTheme.Primary },
        @{ Text = '[8] 实时运行监控'; Color = $script:UiTheme.Primary },
        @{ Text = '[9] 停止模型'; Color = $script:UiTheme.Primary }
    )
    $rightMenu = @(
        @{ Text = '[R] 重启模型'; Color = $script:UiTheme.Primary },
        @{ Text = '[L] 查看运行日志'; Color = $script:UiTheme.Primary },
        @{ Text = '[H] 帮助及 API 地址'; Color = $script:UiTheme.Primary },
        @{ Text = '[0] 退出管理菜单'; Color = $script:UiTheme.Body },
        @{ Text = '    退出菜单不停止模型'; Color = $script:UiTheme.Muted }
    )

    Write-UiTwoColMenu -LeftTitle '配置与交互' -LeftItems $leftMenu -RightTitle '维护与帮助' -RightItems $rightMenu -Width $w

    Write-Host ''
    Write-UiDivider -Width $w
}

function Show-LauncherHeader {
    param($Settings, [switch]$NoClear, [int]$ForceWidth = 0)
    $model = Get-ModelConfig
    $adapter = Get-AdapterConfig
    $eng = Get-AdapterEngineSummary -Adapter $adapter -Root $script:Root
    $gpu = Get-GpuInfo
    $ram = Get-RamInfo
    $inst = Get-InstanceState -Settings $Settings
    $tel = $null
    if ($inst.Running) {
        $key = if ($inst.State.api_key_required) { Get-ApiKey } else { '' }
        $tel = Get-AdapterTelemetry -State $inst.State -Settings $Settings -ApiKey $key
    }
    $tiers = @(Get-TierEntries)
    Render-MainMenuScreen -Settings $Settings -Model $model -Adapter $adapter -EngineSummary $eng `
        -Gpu $gpu -Ram $ram -InstanceState $inst -Telemetry $tel -Tiers $tiers -ForceWidth $ForceWidth -NoClear:$NoClear
}

function Show-LauncherMenu {
    param($Settings)
    # Unified screen is rendered in Show-LauncherHeader -> Render-MainMenuScreen
}

function Show-AfterStart {
    param($Result, $Settings)
    $adapter = Get-AdapterConfig
    $model = Get-ModelConfig
    $w = Get-UiWidth
    Write-Host ''
    Write-UiDivider -Width $w
    if ($Result.Already) {
        Write-Host ("  ● 该配置档已在运行：{0}" -f $Result.State.profile_label) -ForegroundColor $script:UiTheme.Ok
    } else {
        Write-Host '  ● 模型服务已就绪' -ForegroundColor $script:UiTheme.Ok
        Write-Host ''
        Write-UiRowPair -LeftText '运行档位' -RightText ("{0}（{1:N0} tokens）" -f $Result.State.profile_label, $Result.State.context_tokens) -Width $w
        Write-UiRowPair -LeftText 'API 地址' -RightText ("http://{0}:{1}/v1" -f $Result.State.host, $Result.State.port) -Width $w
        $webDesc = if ($Result.NativeWeb) { '原生网页' } else { '备用网页' }
        Write-UiRowPair -LeftText $webDesc -RightText ([string]$Result.WebUrl) -RightColor $script:UiTheme.Accent -Width $w
        if ($Result.State.api_key_required) {
            Write-UiRowPair -LeftText 'LAN 鉴权' -RightText '已启用（菜单 5 可查看/重置 API Key）' -RightColor $script:UiTheme.Warn -Width $w
        }
        if ($adapter.capabilities.thinking_supported) {
            $note = if ($Result.NativeWeb -and $adapter.native_web_thinking_note) { [string]$adapter.native_web_thinking_note } else { '请按页内或 API 参数切换' }
            Write-Host ("  Thinking   API/服务端默认={0}；{1}" -f (Get-ThinkingLabel ([string]$Result.State.thinking_mode)), $note) -ForegroundColor $script:UiTheme.Muted
        } else {
            Write-Host '  Thinking   不可用（当前引擎不支持）' -ForegroundColor $script:UiTheme.Muted
        }
        Write-Host ("  运行日志   {0}" -f $Result.State.control.err_log) -ForegroundColor $script:UiTheme.Muted
    }
    Write-UiDivider -Width $w
    Write-Host ''
}

function Show-StatusLine {
    param($Snapshot)
    if ($Snapshot.Running) {
        $st = $Snapshot.State
        $sub = if ($Snapshot.Telemetry -and $Snapshot.Telemetry.LiveStateText) { $Snapshot.Telemetry.LiveStateText } else { 'ready' }
        Write-Host ("RUNNING {0} {1} tokens {2}:{3} state={4}" -f $st.profile_label, $st.context_tokens, $st.host, $st.port, $sub)
        if ($Snapshot.Gpu) {
            Write-Host ("GPU {0}% {1}/{2} MiB (free {3} MiB) {4} W {5}C" -f $Snapshot.Gpu.Util, $Snapshot.Gpu.UsedMiB, $Snapshot.Gpu.TotalMiB, $Snapshot.Gpu.FreeMiB, [math]::Round($Snapshot.Gpu.Power, 0), $Snapshot.Gpu.Temp)
        }
        if ($null -ne $Snapshot.Cpu) {
            Write-Host ("CPU {0}%  RAM {1}/{2} GB free" -f $Snapshot.Cpu, $Snapshot.Ram.FreeGB, $Snapshot.Ram.TotalGB)
        }
    } else {
        Write-Host ('STOPPED ' + $Snapshot.Reason)
    }
}

function Invoke-ConfigureModelDir {
    param($Settings)
    $model = Get-ModelConfig
    $w = Get-UiWidth
    Clear-UiScreen
    Write-UiBrandBar -BrandLeft '玩客笔记 · LLM Launcher' -RightText '[4] 模型路径设置' -Width $w
    Write-Host ''
    Write-UiRowPair -LeftText '当前模型目录（完整路径）' -RightText $(if ($Settings.model_dir) { [string]$Settings.model_dir } else { '未设置' }) -Width $w
    Write-UiRowPair -LeftText '必需标记文件' -RightText ([string]$model.required_marker) -Width $w
    Write-UiRowPair -LeftText '启动前校验模式' -RightText $(if ($Settings.verify_assets) { 'SHA256 校验（按大小/时间缓存）' } else { '仅大小校验' }) -Width $w
    $cand = Find-LocalModelCandidate -Model $model
    if ($cand) {
        Write-Host ("  检测到包旁默认目录可用: {0}" -f $cand) -ForegroundColor $script:UiTheme.Ok
    }
    Write-Host ''
    Write-Host '  输入外部模型目录路径回车保存（原地只读引用，不复制不移动）；输入 T 切换校验模式；直接回车返回。' -ForegroundColor $script:UiTheme.Muted
    Write-UiDivider -Width $w
    $v = Read-Host '  模型目录路径'
    if ([string]::IsNullOrWhiteSpace($v)) { return $false }
    if ($v.Trim() -match '^[tT]$') {
        $Settings.verify_assets = -not [bool]$Settings.verify_assets
        Save-Settings $Settings
        Write-Host ("  已切换启动前校验为: {0}" -f $(if ($Settings.verify_assets) { 'SHA256' } else { '仅大小' })) -ForegroundColor $script:UiTheme.Ok
        return $true
    }
    $clean = $v.Trim().Trim('"')
    if (-not (Test-Path -LiteralPath $clean)) {
        Write-Host ("  目录不存在: {0}" -f $clean) -ForegroundColor $script:UiTheme.Err
        return $false
    }
    $markerPath = Join-Path $clean ([string]$model.required_marker)
    if (-not (Test-Path -LiteralPath $markerPath)) {
        Write-Host ("  目录缺少必需文件 {0}，拒绝保存" -f $model.required_marker) -ForegroundColor $script:UiTheme.Err
        return $false
    }
    $Settings.model_dir = $clean
    $Settings.fingerprints = [ordered]@{}
    Write-Host '  正在校验模型文件清单...' -ForegroundColor $script:UiTheme.Accent
    $errs = @(Test-Assets -Settings $Settings)
    if ($errs.Count -gt 0) {
        Write-Host ("  校验未通过:`r`n  - " + ($errs -join "`r`n  - ")) -ForegroundColor $script:UiTheme.Err
        return $false
    }
    Save-Settings $Settings
    Write-Host '  ● 模型路径与资产指纹已验证并保存' -ForegroundColor $script:UiTheme.Ok
    return $true
}

function Invoke-ConfigureNetwork {
    param($Settings)
    $w = Get-UiWidth
    while ($true) {
        Clear-UiScreen
        Write-UiBrandBar -BrandLeft '玩客笔记 · LLM Launcher' -RightText '[5] 局域网及端口' -Width $w
        Write-Host ''
        $netMode = if ($Settings.bind_mode -eq 'lan') { "LAN $($Settings.lan_ip)" } else { '仅本机 127.0.0.1（推荐默认）' }
        Write-UiRowPair -LeftText '[1] 网络监听模式' -RightText $netMode -Width $w
        Write-UiRowPair -LeftText '[2] 服务端口' -RightText ([string]$Settings.port) -Width $w
        Write-UiRowPair -LeftText '[3] 启动后自动开页' -RightText $(if ($Settings.auto_open) { '开' } else { '关' }) -Width $w
        Write-UiRowPair -LeftText '[4] LAN API Key' -RightText $(if (Get-ApiKey) { '已保存（Windows DPAPI）' } else { '未生成（切到 LAN 自动生成）' }) -Width $w
        Write-UiRowPair -LeftText '[0] 返回主菜单' -RightText '' -LeftColor 'Gray' -Width $w
        Write-Host ''
        Write-UiDivider -Width $w
        Write-Host '  安全提示：LAN 仅限可信局域网内使用，HTTP 为明文传输，切勿暴露到公网或使用 0.0.0.0。' -ForegroundColor $script:UiTheme.Warn
        Write-Host '  修改网络或端口后，如模型正在运行，需按 R 重启生效。' -ForegroundColor $script:UiTheme.Muted
        $c = Read-Host '  请选择'
        switch ($c.Trim()) {
            '1' {
                $ips = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object {
                    $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254*' -and $_.IPAddress -notlike '172.22.*'
                })
                Write-Host '  [0] 仅本机 127.0.0.1'
                for ($i = 0; $i -lt $ips.Count; $i++) {
                    Write-Host ("  [{0}] {1}  ({2})" -f ($i + 1), $ips[$i].IPAddress, $ips[$i].InterfaceAlias)
                }
                $pick = Read-Host '  选择网卡编号'
                $n = 0
                if ($pick -eq '0') {
                    $Settings.bind_mode = 'loopback'; $Settings.lan_ip = ''; Save-Settings $Settings
                    Write-Host '  已切回仅本机 127.0.0.1' -ForegroundColor $script:UiTheme.Ok
                } elseif ([int]::TryParse($pick, [ref]$n) -and $n -ge 1 -and $n -le $ips.Count) {
                    $Settings.bind_mode = 'lan'; $Settings.lan_ip = $ips[$n - 1].IPAddress; Save-Settings $Settings
                    if (-not (Get-ApiKey)) { $k = New-ApiKey; Set-ApiKey $k }
                    Write-Host ("  已切到可信 LAN {0}；API Key 已用 DPAPI 安全保存（选 4 可查看）" -f $Settings.lan_ip) -ForegroundColor $script:UiTheme.Warn
                }
                Start-Sleep -Milliseconds 600
            }
            '2' {
                $v = Read-Host ("  输入服务端口 (1024-65535) [{0}]" -f $Settings.port)
                $n = 0
                if ([int]::TryParse($v, [ref]$n) -and $n -ge 1024 -and $n -le 65535) {
                    if ($n -eq [int]$Settings.chat_port) { Write-Host '  不能与备用端口冲突' -ForegroundColor $script:UiTheme.Err }
                    else { $Settings.port = $n; Save-Settings $Settings; Write-Host ("  已更新端口为 {0}" -f $n) -ForegroundColor $script:UiTheme.Ok }
                } elseif (-not [string]::IsNullOrWhiteSpace($v)) { Write-Host '  无效端口，需为 1024-65535' -ForegroundColor $script:UiTheme.Err }
                Start-Sleep -Milliseconds 500
            }
            '3' { $Settings.auto_open = -not [bool]$Settings.auto_open; Save-Settings $Settings }
            '4' {
                $k = Get-ApiKey
                if ($k) { Write-Host ("  当前 Key (脱敏): {0}...{1}" -f $k.Substring(0, [Math]::Min(12, $k.Length)), $k.Substring([Math]::Max(0, $k.Length - 6))) -ForegroundColor $script:UiTheme.Body }
                else { Write-Host '  当前尚未生成 API Key' -ForegroundColor $script:UiTheme.Warn }
                $act = Read-Host '  输入 R 生成/重置 Key，S 显示完整 Key，回车返回'
                if ($act -match '^[rR]') { $nk = New-ApiKey; Set-ApiKey $nk; Write-Host '  ● 已重置 API Key（运行中请按 R 重启生效）' -ForegroundColor $script:UiTheme.Ok; Start-Sleep -Milliseconds 800 }
                elseif ($act -match '^[sS]') { if (-not $k) { $k = New-ApiKey; Set-ApiKey $k }; Write-Host ("  明文 Key（请妥善保管，勿截图外传）: {0}" -f $k) -ForegroundColor $script:UiTheme.Warn; Read-Host '  回车继续' | Out-Null }
            }
            '0' { return }
        }
    }
}

function Invoke-ConfigureThinking {
    param($Settings)
    $adapter = Get-AdapterConfig
    $w = Get-UiWidth
    if (-not $adapter.capabilities.thinking_supported) {
        Write-Host '  当前引擎适配器声明不支持 Thinking 模式切换。' -ForegroundColor $script:UiTheme.Warn
        Read-Host '  回车返回' | Out-Null
        return
    }
    Clear-UiScreen
    Write-UiBrandBar -BrandLeft '玩客笔记 · LLM Launcher' -RightText '[6] Thinking 设置' -Width $w
    Write-Host ''
    Write-UiRowPair -LeftText '当前 API / 服务端默认' -RightText (Get-ThinkingLabel ([string]$Settings.thinking_mode)) -RightColor $script:UiTheme.Accent -Width $w
    Write-Host ''
    Write-Host '  [1] 关（off · 默认，API 未显式传参时不输出思考）' -ForegroundColor $script:UiTheme.Accent
    Write-Host '  [2] 开 · 简短（low）' -ForegroundColor $script:UiTheme.Primary
    Write-Host '  [3] 开 · 适中（medium）' -ForegroundColor $script:UiTheme.Primary
    Write-Host '  [4] 开 · 深入（high）' -ForegroundColor $script:UiTheme.Primary
    Write-Host '  [0] 返回主菜单' -ForegroundColor $script:UiTheme.Body
    Write-Host ''
    Write-Host ("  API 说明：{0}" -f $adapter.capabilities.thinking_api_note) -ForegroundColor $script:UiTheme.Muted
    if ($adapter.capabilities.native_web -and $adapter.native_web_thinking_note) {
        Write-Host ("  网页说明：{0}" -f $adapter.native_web_thinking_note) -ForegroundColor $script:UiTheme.Warn
    } else {
        Write-Host '  网页说明：备用离线网页默认关闭思考，可在页面底部手动切换。' -ForegroundColor $script:UiTheme.Muted
    }
    Write-UiDivider -Width $w
    $v = Read-Host '  请选择'
    $newMode = switch ($v.Trim()) { '1' { 'off' } '2' { 'low' } '3' { 'medium' } '4' { 'high' } default { '' } }
    if (-not $newMode) { return }
    $Settings.thinking_mode = $newMode
    Save-Settings $Settings
    $inst = Get-InstanceState -Settings $Settings
    if ($inst.Running) {
        $key = if ($inst.State.api_key_required) { Get-ApiKey } else { '' }
        $sync = Set-AdapterRuntimeThinking -State $inst.State -Settings $Settings -ThinkingMode $newMode -ApiKey $key
        Write-Host ("  ● 已保存 API/服务端默认 Thinking={0}；{1}" -f $newMode, $sync.Message) -ForegroundColor $script:UiTheme.Ok
    } else {
        Write-Host ("  ● 已保存 API/服务端默认 Thinking={0}（下次启动生效）" -f $newMode) -ForegroundColor $script:UiTheme.Ok
    }
    Read-Host '  回车继续' | Out-Null
}

function Show-LogsScreen {
    param($Settings)
    $w = Get-UiWidth
    $inst = Get-InstanceState -Settings $Settings
    $targetLog = ''
    if ($inst.Running -and $inst.State.control.err_log -and (Test-Path -LiteralPath $inst.State.control.err_log)) {
        $targetLog = [string]$inst.State.control.err_log
    } else {
        $latest = Get-ChildItem -LiteralPath $script:LogDir -Filter '*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($latest) { $targetLog = $latest.FullName }
    }
    if (-not $targetLog) {
        Write-Host '  暂无日志文件' -ForegroundColor $script:UiTheme.Warn
        Read-Host '  回车返回' | Out-Null
        return
    }
    while ($true) {
        Clear-UiScreen
        Write-UiBrandBar -BrandLeft '玩客笔记 · LLM Launcher' -RightText '[L] 运行日志' -Width $w
        Write-Host ("  文件: {0}" -f $targetLog) -ForegroundColor $script:UiTheme.Body
        Write-Host '  说明: 引擎进度信息也会输出到 stderr，不代表全部是 ERROR；已按实际级别着色。' -ForegroundColor $script:UiTheme.Muted
        Write-UiDivider -Width $w
        Get-Content -LiteralPath $targetLog -Tail 40 -ErrorAction SilentlyContinue | ForEach-Object {
            $color = $script:UiTheme.Body
            if ($_ -match '(?i)\[ERROR\]|traceback|fatal|exception|out of memory|failed to|启动失败|校验失败') { $color = $script:UiTheme.Err }
            elseif ($_ -match '(?i)\[WARN\]|warning|警告|timeout') { $color = $script:UiTheme.Warn }
            elseif ($_ -match '(?i)\[INFO\]|ready:') { $color = $script:UiTheme.Ok }
            Write-Host ('  ' + $_) -ForegroundColor $color
        }
        Write-UiDivider -Width $w
        $k = Read-Host '  回车刷新 / Q 返回主菜单'
        if ($k -match '^[qQ]') { return }
    }
}

function Render-HelpScreen {
    param($Settings, $Model, $Adapter, $EngineSummary, $Gpu, [int]$ForceWidth = 0, [switch]$NoClear, [switch]$PreviewMode)
    if (-not $NoClear) { Clear-UiScreen }
    $w = Get-UiWidth -ForceWidth $ForceWidth
    $badge = if ($PreviewMode) { '[离线预览 · 演示状态]' } else { '' }
    $bindHost = Get-BindHost $Settings
    $apiBase = "http://${bindHost}:$($Settings.port)/v1"
    $webUrl = "http://${bindHost}:$($Settings.port)/"
    $engShort = if ($Adapter.engine_short_name) { [string]$Adapter.engine_short_name } else { [string]$Adapter.engine_id }
    $webKind = if ($Adapter.capabilities.native_web) {
        if ($Adapter.native_web_label) { [string]$Adapter.native_web_label } else { "$engShort 原生网页" }
    } else { '备用离线网页' }
    $promptSample = if ($Model.api_example_prompt) { [string]$Model.api_example_prompt } else { '你好' }

    Write-UiBrandBar -BrandLeft '玩客笔记 · LLM Launcher' -RightText '[H] 帮助及 API 地址' -Badge $badge -Width $w

    Write-UiSectionTitle '1. 详细环境与规格'
    Write-UiRowPair -LeftText '模型标识' -RightText ("{0} ({1})" -f $Model.display_name, $Model.model_id) -Width $w
    Write-UiRowPair -LeftText '引擎与构建' -RightText ([string]$EngineSummary.display) -Width $w
    Write-UiRowPair -LeftText '量化与特性' -RightText ([string]$Model.quant_summary) -Width $w
    if ($Gpu) {
        Write-UiRowPair -LeftText 'GPU 与驱动' -RightText ("{0} · 驱动 {1}" -f $Gpu.Name, $Gpu.Driver) -Width $w
    }
    Write-UiRowPair -LeftText '完整模型路径' -RightText $(if ($Settings.model_dir) { [string]$Settings.model_dir } else { '未设置' }) -Width $w

    Write-UiSectionTitle '2. OpenAI 兼容 API 与网页入口'
    Write-UiRowPair -LeftText 'Base URL' -RightText $apiBase -RightColor $script:UiTheme.Accent -Width $w
    Write-UiRowPair -LeftText ("网页入口 ($webKind)") -RightText $webUrl -RightColor $script:UiTheme.Accent -Width $w
    Write-UiRowPair -LeftText 'Model ID' -RightText ([string]$Model.model_id) -RightColor $script:UiTheme.Accent -Width $w
    if ($Adapter.capabilities.thinking_supported) {
        $extraField = if ($Adapter.capabilities.thinking_api_example_field) { ",$([string]$Adapter.capabilities.thinking_api_example_field)" } else { '' }
        Write-Host '  API 关闭 Thinking 示例（服务端默认已为 off，建议客户端显式携带）：' -ForegroundColor $script:UiTheme.Body
        Write-Host ("    curl {0}/chat/completions -H `"Content-Type: application/json`" ^" -f $apiBase) -ForegroundColor $script:UiTheme.Muted
        $jsonSample = '{"model":"' + $Model.model_id + '","messages":[{"role":"user","content":"' + $promptSample + '"}]' + $extraField + '}'
        Write-Host ("      -d '{0}'" -f $jsonSample) -ForegroundColor $script:UiTheme.Muted
    } else {
        Write-Host '  Thinking 模式：当前引擎适配器不支持。' -ForegroundColor $script:UiTheme.Muted
    }

    Write-UiSectionTitle '3. Thinking 与安全说明'
    if ($Adapter.capabilities.thinking_supported) {
        if ($Adapter.capabilities.native_web -and $Adapter.native_web_thinking_note) {
            Write-Host ("  · {0}" -f $Adapter.native_web_thinking_note) -ForegroundColor $script:UiTheme.Body
        }
        Write-Host '  · 菜单 6 仅控制 API 与服务端默认，不会改写浏览器本地页面配置。' -ForegroundColor $script:UiTheme.Body
    }
    $prereqList = if ($Adapter.prerequisites -and @($Adapter.prerequisites).Count -gt 0) { @($Adapter.prerequisites) } else { @('Windows 10 / 11 x64') }
    $rtNote = if ($Adapter.runtime_components_note) { [string]$Adapter.runtime_components_note } else { '随包已含引擎与配套运行库' }
    Write-Host ("  · 系统前置：{0}（{1}）。" -f ($prereqList -join '、'), $rtNote) -ForegroundColor $script:UiTheme.Body
    Write-Host '  · 默认仅监听 127.0.0.1；LAN 模式需在菜单 5 显式选网卡并强制 API Key（DPAPI 保存），仅限可信私网。' -ForegroundColor $script:UiTheme.Body
    Write-Host '  · 退出菜单（0）不会停止后台模型；释放显存请选 9 或双击 STOP 脚本。' -ForegroundColor $script:UiTheme.Body
    Write-Host ''
    Write-UiDivider -Width $w
}

function Show-HelpScreen {
    param($Settings)
    $model = Get-ModelConfig
    $adapter = Get-AdapterConfig
    $eng = Get-AdapterEngineSummary -Adapter $adapter -Root $script:Root
    $gpu = Get-GpuInfo
    Render-HelpScreen -Settings $Settings -Model $model -Adapter $adapter -EngineSummary $eng -Gpu $gpu
    Read-Host '  回车返回主菜单' | Out-Null
}

function Invoke-UiStartTier {
    param($Settings, [string]$ProfileId, [switch]$NoBrowser)
    if ([string]::IsNullOrWhiteSpace([string]$Settings.model_dir)) {
        Write-Host '  尚未配置外部模型目录，请先指定模型资产目录。' -ForegroundColor $script:UiTheme.Warn
        $ok = Invoke-ConfigureModelDir -Settings $Settings
        if (-not $ok) { return }
    }
    try {
        $r = Start-ModelService -Settings $Settings -ProfileId $ProfileId -NoBrowser:$NoBrowser
        Show-AfterStart -Result $r -Settings $Settings
    } catch {
        Write-Host ''
        Write-Host ('  ✗ 启动失败：' + $_.Exception.Message) -ForegroundColor $script:UiTheme.Err
        Write-LauncherLog ("START FAILED: " + $_.Exception.Message) 'ERROR'
    }
    Read-Host '  回车继续' | Out-Null
}

function Invoke-MenuLoop {
    param($Settings, [switch]$NoBrowser)
    $tiers = @(Get-TierEntries)
    while ($true) {
        $Settings = Get-Settings
        Show-LauncherHeader -Settings $Settings
        Write-Host ''
        Write-Host '  > ' -ForegroundColor $script:UiTheme.Accent -NoNewline
        $rawChoice = Read-Host '请选择操作（直接回车启动推荐档位）'
        $choice = if ($null -eq $rawChoice) { '' } else { $rawChoice.Trim() }
        if ($choice -eq '') { $choice = '1' }

        switch ($choice.ToUpperInvariant()) {
            '1' {
                $t = $tiers | Where-Object { $_.Slot -eq '1' } | Select-Object -First 1
                if ($t -and $t.Available) { Invoke-UiStartTier -Settings $Settings -ProfileId $t.Id -NoBrowser:$NoBrowser }
                else { Write-Host '  档位 1 不可用' -ForegroundColor $script:UiTheme.Warn; Start-Sleep -Milliseconds 700 }
            }
            '2' {
                $t = $tiers | Where-Object { $_.Slot -eq '2' } | Select-Object -First 1
                if ($t -and $t.Available) { Invoke-UiStartTier -Settings $Settings -ProfileId $t.Id -NoBrowser:$NoBrowser }
                else { Write-Host '  档位 2 不可用' -ForegroundColor $script:UiTheme.Warn; Start-Sleep -Milliseconds 700 }
            }
            '3' {
                $t = $tiers | Where-Object { $_.Slot -eq '3' } | Select-Object -First 1
                if ($t -and $t.Available) { Invoke-UiStartTier -Settings $Settings -ProfileId $t.Id -NoBrowser:$NoBrowser }
                else { Write-Host ("  档位 3 不可用：{0}" -f $t.Reason) -ForegroundColor $script:UiTheme.Warn; Start-Sleep -Milliseconds 900 }
            }
            '4' { Invoke-ConfigureModelDir -Settings $Settings | Out-Null; Start-Sleep -Milliseconds 500 }
            '5' { Invoke-ConfigureNetwork -Settings $Settings }
            '6' { Invoke-ConfigureThinking -Settings $Settings }
            '7' {
                try {
                    $u = Open-PrimaryWebPage -Settings $Settings
                    Write-Host ("  ● 已打开网页对话: {0}" -f $u) -ForegroundColor $script:UiTheme.Ok
                } catch {
                    Write-Host ('  ✗ ' + $_.Exception.Message) -ForegroundColor $script:UiTheme.Err
                }
                Start-Sleep -Milliseconds 900
            }
            '8' { Show-LiveMonitor -Settings $Settings }
            '9' {
                try {
                    $inst = Get-InstanceState -Settings $Settings
                    if ($inst.Running) {
                        $ans = Read-Host ("  确认停止 {0}？(y/N)" -f $inst.State.profile_label)
                        if ($ans -notmatch '^[yY]') { Write-Host '  已取消停止' -ForegroundColor $script:UiTheme.Muted }
                        else {
                            $r = Stop-ModelService -Settings $Settings
                            if ($r.Stopped) { Write-Host ("  ● 已停止；GPU 占用 {0} MiB；端口释放={1}" -f $r.GpuUsedMiB, $r.PortFree) -ForegroundColor $script:UiTheme.Ok }
                            else { Write-Host ('  ' + $r.Message) -ForegroundColor $script:UiTheme.Warn }
                        }
                    } else {
                        $r = Stop-ModelService -Settings $Settings
                        Write-Host ('  ' + $(if ($r.Stopped) { '● 已清理并停止残留所属实例' } else { $r.Message })) -ForegroundColor $script:UiTheme.Warn
                    }
                } catch {
                    Write-Host ('  ✗ 停止失败：' + $_.Exception.Message) -ForegroundColor $script:UiTheme.Err
                    Write-LauncherLog ("STOP FAILED: " + $_.Exception.Message) 'ERROR'
                }
                Read-Host '  回车继续' | Out-Null
            }
            'R' {
                try {
                    $inst = Get-InstanceState -Settings $Settings
                    if (-not $inst.Running) { Write-Host '  当前没有运行中的模型服务' -ForegroundColor $script:UiTheme.Warn }
                    else {
                        $targetProf = [string]$inst.State.profile
                        Stop-ModelService -Settings $Settings -Force | Out-Null
                        $r = Start-ModelService -Settings $Settings -ProfileId $targetProf -NoBrowser:$NoBrowser
                        Show-AfterStart -Result $r -Settings $Settings
                    }
                } catch {
                    Write-Host ('  ✗ 重启失败：' + $_.Exception.Message) -ForegroundColor $script:UiTheme.Err
                    Write-LauncherLog ("RESTART FAILED: " + $_.Exception.Message) 'ERROR'
                }
                Read-Host '  回车继续' | Out-Null
            }
            'L' { Show-LogsScreen -Settings $Settings }
            'H' { Show-HelpScreen -Settings $Settings }
            '0' {
                $inst = Get-InstanceState -Settings $Settings
                if ($inst.Running) {
                    Write-Host ''
                    Write-Host '  提示：退出管理菜单不会停止运行中的模型！' -ForegroundColor $script:UiTheme.Warn
                    Write-Host ("  如需停止请重新打开菜单选 9，或双击 STOP 脚本。网页地址: {0}" -f (Get-PrimaryWebUrl -Settings $Settings -State $inst.State)) -ForegroundColor $script:UiTheme.Body
                }
                return
            }
            default { Write-Host ("  无效选项: {0}" -f $choice) -ForegroundColor $script:UiTheme.Warn; Start-Sleep -Milliseconds 600 }
        }
    }
}
