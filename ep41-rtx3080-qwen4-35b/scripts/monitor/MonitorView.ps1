# 玩客笔记统一大模型便携启动器 · 实时运行状态监控（Terminal UI Template V1.0）
# 复用 template\ui\UiComponents.ps1 统一视觉语言；Q 键返回菜单且不停止模型

function Format-MetricValue {
    param($Value, [string]$Suffix = '')
    if ($null -eq $Value -or [string]::IsNullOrWhiteSpace([string]$Value)) { return '不可用' }
    return ([string]$Value + $Suffix)
}

function Render-MonitorFrame {
    param(
        $Snapshot,
        $Model = $null,
        $EngineSummary = $null,
        [int]$ForceWidth = 0,
        [switch]$NoClear,
        [switch]$PreviewMode
    )
    if (-not $NoClear) { Clear-UiScreen }
    $w = Get-UiWidth -ForceWidth $ForceWidth
    $badge = if ($PreviewMode) { '[离线预览 · 演示状态]' } else { '' }
    $stamp = (Get-Date -Format 'HH:mm:ss')

    Write-UiBrandBar -BrandLeft '玩客笔记 · 实时运行监控' -RightText $stamp -Badge $badge -Width $w
    Write-Host ''

    if ($Model) {
        Write-Host ('  ' + [string]$Model.display_name) -ForegroundColor $script:UiTheme.Primary
        if ($EngineSummary) {
            Write-Host ('  ' + [string]$EngineSummary.display) -ForegroundColor $script:UiTheme.Muted
        }
        Write-Host ''
    }

    # 1. Inference Speed Highlight (Decode / Prefill / TTFT)
    Write-UiSectionTitle '推理性能指标'
    if ($Snapshot.Running) {
        $st = $Snapshot.State
        Write-UiRowPair -LeftText '运行实例' -RightText ("● {0}（{1:N0} tokens）· {2}:{3}" -f $st.profile_label, $st.context_tokens, $st.host, $st.port) -RightColor $script:UiTheme.Ok -Width $w
        $t = $Snapshot.Telemetry
        if ($t) {
            $modeTag = if ($t.LiveState -in @('reading', 'generating')) { '实时' } else { '最近一次' }
            Write-UiRowPair -LeftText '活动状态' -RightText ("{0}（phase={1}）" -f (Format-MetricValue $t.LiveStateText), (Format-MetricValue $t.Phase)) -RightColor $script:UiTheme.Accent -Width $w
            Write-UiRowPair -LeftText ("Decode 速率 ($modeTag)") -RightText (Format-MetricValue $t.LastTG ' tok/s') -RightColor $script:UiTheme.Accent -Width $w
            Write-UiRowPair -LeftText ("Prefill 速率 ($modeTag)") -RightText (Format-MetricValue $t.LastPP ' tok/s') -RightColor $script:UiTheme.Primary -Width $w
            Write-UiRowPair -LeftText ("首字延迟 TTFT ($modeTag)") -RightText (Format-MetricValue $t.LastTTFT ' s') -RightColor $script:UiTheme.Primary -Width $w
            Write-UiRowPair -LeftText '累计吞吐统计' -RightText ("请求 {0} · 输入 {1} / 输出 {2} · 均速 PP {3} / TG {4}" -f (Format-MetricValue $t.TotalRequests), (Format-MetricValue $t.TotalPromptTokens), (Format-MetricValue $t.TotalOutputTokens), (Format-MetricValue $t.AvgPP ' t/s'), (Format-MetricValue $t.AvgTG ' t/s')) -RightColor $script:UiTheme.Body -Width $w
        } else {
            Write-UiRowPair -LeftText '引擎遥测' -RightText '不可用（未响应 /metrics 或需要鉴权）' -RightColor $script:UiTheme.Warn -Width $w
        }
    } else {
        Write-UiRowPair -LeftText '运行实例' -RightText ("● 未启动（{0}）" -f $Snapshot.Reason) -RightColor $script:UiTheme.Warn -Width $w
    }

    Write-Host ''
    Write-UiDivider -Width $w

    # 2. Hardware Telemetry Bars
    Write-UiSectionTitle '硬件资源'
    Write-Host ''
    if ($Snapshot.Gpu) {
        $g = $Snapshot.Gpu
        Write-UiBarRow -Label 'GPU ' -Used ([double]$g.Util) -Total 100.0 -StatText ("{0}% · {1} · {2}C · {3} W" -f $g.Util, $g.Name, $g.Temp, [math]::Round($g.Power, 1)) -Width $w
        Write-UiBarRow -Label '显存' -Used ([double]$g.UsedMiB) -Total ([double]$g.TotalMiB) -StatText ("{0} / {1} MiB（可用 {2} MiB）" -f $g.UsedMiB, $g.TotalMiB, $g.FreeMiB) -Width $w
    } else {
        Write-UiRowPair -LeftText 'GPU / 显存' -RightText '不可用（nvidia-smi 未返回）' -RightColor $script:UiTheme.Warn -Width $w
    }

    if ($Snapshot.Ram) {
        $ramUsed = [math]::Round([Math]::Max(0.0, [double]$Snapshot.Ram.TotalGB - [double]$Snapshot.Ram.FreeGB), 1)
        Write-UiBarRow -Label '内存' -Used $ramUsed -Total ([double]$Snapshot.Ram.TotalGB) -StatText ("{0} / {1} GB（可用 {2} GB）" -f $ramUsed, $Snapshot.Ram.TotalGB, $Snapshot.Ram.FreeGB) -Width $w
    }
    $cpuVal = if ($null -ne $Snapshot.Cpu) { "$($Snapshot.Cpu)%" } else { '不可用' }
    Write-UiRowPair -LeftText 'CPU 占用' -RightText $cpuVal -RightColor $script:UiTheme.Body -Width $w

    # 3. Engine Internals (KV / Experts / MTP)
    if ($Snapshot.Running -and $Snapshot.Telemetry) {
        $t = $Snapshot.Telemetry
        Write-Host ''
        Write-UiDivider -Width $w
        Write-UiSectionTitle '引擎缓存与投机解码详情'
        Write-UiRowPair -LeftText 'KV Cache' -RightText ("类型 {0} · 常驻 {1}" -f (Format-MetricValue $t.KvType), (Format-MetricValue $t.KvResident)) -Width $w
        Write-UiRowPair -LeftText '专家缓存' -RightText ("槽位 {0} · 容量 {1} · 命中率 {2}" -f (Format-MetricValue $t.ExpertSlots), (Format-MetricValue $t.ExpertCacheMiB ' MiB'), (Format-MetricValue $t.HitRatePct '%')) -Width $w
        Write-UiRowPair -LeftText 'MTP 接受率' -RightText (Format-MetricValue $t.MtpAcceptPct '%') -Width $w
    }

    Write-Host ''
    Write-UiDivider -Width $w
    Write-Host '  提示：按 Q 返回主菜单（不停止运行中模型）；未由引擎返回的指标标「不可用」，逐进程共享显存不可得。' -ForegroundColor $script:UiTheme.Muted
}

function Show-LiveMonitor {
    param($Settings)
    $model = Get-ModelConfig
    $adapter = Get-AdapterConfig
    $eng = Get-AdapterEngineSummary -Adapter $adapter -Root $script:Root
    while ($true) {
        $snap = Get-ServiceSnapshot -Settings $Settings
        Render-MonitorFrame -Snapshot $snap -Model $model -EngineSummary $eng
        $deadline = (Get-Date).AddSeconds(2)
        while ((Get-Date) -lt $deadline) {
            try {
                if ([Console]::KeyAvailable) {
                    $k = [Console]::ReadKey($true)
                    if ($k.Key -eq 'Q') { return }
                }
            } catch {
                $ans = Read-Host '  输入 Q 返回，回车刷新'
                if ($ans -match '^[qQ]') { return }
                break
            }
            Start-Sleep -Milliseconds 120
        }
    }
}
