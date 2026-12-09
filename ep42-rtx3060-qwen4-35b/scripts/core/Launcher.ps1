# 玩客笔记统一大模型便携启动器 · 主入口（母版 V1.0，禁止在产品目录私自修改）
[CmdletBinding()]
param(
    [ValidateSet('menu', 'start', 'stop', 'restart', 'status', 'info', 'open', 'render-menu', 'selftest')]
    [string]$Action = 'menu',
    [string]$ProfileId = '',
    [string]$ModelDir = '',
    [int]$Width = 0,
    [switch]$NoBrowser,
    [switch]$Force,
    [switch]$Json
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }
try { [Console]::InputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }

. (Join-Path $PSScriptRoot 'LauncherCore.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'ui\UiComponents.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'ui\LauncherUI.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'monitor\MonitorView.ps1')

$modelCfg = Get-ModelConfig
$adapterCfg = Get-AdapterConfig
try { $Host.UI.RawUI.WindowTitle = "玩客笔记 · $($modelCfg.display_name) Launcher $($modelCfg.package_version)" } catch { }

$settings = Get-Settings
if ($ModelDir) {
    $settings.model_dir = $ModelDir
    $settings.fingerprints = [ordered]@{}
    Save-Settings $settings
} elseif ([string]::IsNullOrWhiteSpace([string]$settings.model_dir)) {
    $cand = Find-LocalModelCandidate -Model $modelCfg
    if ($cand) {
        $settings.model_dir = $cand
        Save-Settings $settings
    }
}

function Invoke-SelfTest {
    $s = Get-Settings
    $results = New-Object System.Collections.ArrayList
    $add = { param($n, $ok, $d) [void]$results.Add([ordered]@{ item = $n; ok = [bool]$ok; detail = [string]$d }) }

    & $add 'settings-load' ($null -ne $s) $script:SettingsPath
    & $add 'adapter-load' ($null -ne $adapterCfg -and $adapterCfg.engine_id) $adapterCfg.engine_id
    & $add 'model-load' ($null -ne $modelCfg -and $modelCfg.model_id) "$($modelCfg.model_id) $($modelCfg.package_version)"

    $tiers = @(Get-TierEntries)
    & $add 'tiers-slots-3' ($tiers.Count -eq 3 -and $tiers[0].Slot -eq '1' -and $tiers[1].Slot -eq '2' -and $tiers[2].Slot -eq '3') (($tiers | ForEach-Object { "$($_.Slot):$($_.Id):$($_.Available)" }) -join ',')

    $rtErrs = @(Test-AdapterRuntime -Adapter $adapterCfg -Settings $s -Root $script:Root)
    & $add 'bundled-runtime' ($rtErrs.Count -eq 0) $(if ($rtErrs.Count -eq 0) { 'engine + control complete' } else { $rtErrs -join '; ' })

    $testSettings = Get-DefaultSettings
    $testSettings.model_dir = '{TEST_MODEL_DIR}'
    foreach ($t in ($tiers | Where-Object { $_.Available })) {
        $rc = New-AdapterRunConfig -Profile $t.Profile -Settings $testSettings -Adapter $adapterCfg -Root $script:Root
        $cfg = ConvertTo-Hashtable (Read-JsonFile $rc)
        $idx = [array]::IndexOf($cfg.args, '--max-context')
        $mc = if ($idx -ge 0) { [string]$cfg.args[$idx + 1] } else { '' }
        & $add ("run-config-" + $t.Id) ($mc -eq [string]$t.Profile.context_tokens -and $cfg.exe -like ($script:Root + '*')) "ctx=$mc exe=$($cfg.exe)"
        Remove-Item -LiteralPath $rc -Force -ErrorAction SilentlyContinue
    }

    & $add 'assets-manifest' ($null -ne (Get-Manifest)) 'config\assets.manifest.json'
    $isNativeWeb = [bool]$adapterCfg.capabilities.native_web
    $webRouteOk = if ($isNativeWeb) {
        -not [string]::IsNullOrWhiteSpace([string]$adapterCfg.capabilities.native_web_route)
    } else {
        (Test-Path -LiteralPath $script:ChatHtml) -and (Test-Path -LiteralPath $script:ChatScript)
    }
    & $add 'web-route-policy' $webRouteOk "native_web=$isNativeWeb"
    $gpu = Get-GpuInfo
    & $add 'gpu' ($null -ne $gpu) $(if ($gpu) { "$($gpu.Name) $($gpu.FreeMiB)MiB free" } else { 'n/a' })
    $ram = Get-RamInfo
    & $add 'ram' ($ram.FreeGB -ge [double]$modelCfg.min_free_ram_gb) "$($ram.FreeGB) GB free"
    & $add 'port-primary' (Test-PortFree -BindHost '127.0.0.1' -Port ([int]$s.port)) (Get-PortOwner ([int]$s.port))
    & $add 'single-instance' (-not (Get-InstanceState -Settings $s).Running) (Get-InstanceState -Settings $s).Reason
    & $add 'key-storage' ($true) $(if (Get-ApiKey) { 'DPAPI Key present' } else { 'unset (loopback ok)' })

    $out = [ordered]@{ when = (Get-Date).ToUniversalTime().ToString('o'); results = $results }
    if ($Json) {
        $jsonText = $out | ConvertTo-Json -Depth 6
        [Console]::Out.WriteLine($jsonText)
    } else {
        $results | ForEach-Object { Write-Host ('{0,-26} {1,-4}  {2}' -f $_.item, $(if ($_.ok) { 'PASS' } else { 'FAIL' }), $_.detail) }
    }
    return $results
}

switch ($Action) {
    'render-menu' {
        Show-LauncherHeader -Settings $settings -NoClear -ForceWidth $Width
        Write-Host ''
        Write-Host '  > 请选择操作（直接回车启动推荐档位）: ' -ForegroundColor Cyan
        exit 0
    }
    'start' {
        if (-not $ProfileId) { $ProfileId = [string]$settings.default_profile }
        $r = Start-ModelService -Settings $settings -ProfileId $ProfileId -NoBrowser:$NoBrowser
        if ($Json) { $r | ConvertTo-Json -Depth 6 } else { Show-AfterStart -Result $r -Settings $settings }
        exit 0
    }
    'stop' {
        $r = Stop-ModelService -Settings $settings -Force:$Force
        if ($Json) { $r | ConvertTo-Json -Depth 6 } else { if ($r.Stopped) { Write-Output ('STOPPED gpu=' + $r.GpuUsedMiB + ' port_free=' + $r.PortFree) } else { Write-Output $r.Message } }
        exit 0
    }
    'restart' {
        $inst = Get-InstanceState -Settings $settings
        $target = if ($ProfileId) { $ProfileId } elseif ($inst.Running) { [string]$inst.State.profile } else { [string]$settings.default_profile }
        if ($inst.Running) { Stop-ModelService -Settings $settings -Force | Out-Null }
        $r = Start-ModelService -Settings $settings -ProfileId $target -NoBrowser:$NoBrowser
        if ($Json) { $r | ConvertTo-Json -Depth 6 } else { Show-AfterStart -Result $r -Settings $settings }
        exit 0
    }
    'status' {
        $snap = Get-ServiceSnapshot -Settings $settings
        if ($Json) { $snap | ConvertTo-Json -Depth 8 } else { Show-StatusLine -Snapshot $snap }
        exit 0
    }
    'info' {
        $eng = Get-AdapterEngineSummary -Adapter $adapterCfg -Root $script:Root
        Write-Host ("launcher {0}  root {1}" -f $modelCfg.package_version, $script:Root)
        Write-Host ("engine {0}" -f $eng.display)
        foreach ($t in Get-TierEntries) {
            $ctx = if ($t.Profile) { $t.Profile.context_tokens } else { 'unavailable' }
            Write-Host ("[{0}] {1}  available={2}  context={3}" -f $t.Slot, $t.Id, $t.Available, $ctx)
        }
        Write-Host ("settings {0}" -f $script:SettingsPath)
        exit 0
    }
    'open' {
        $u = Open-PrimaryWebPage -Settings $settings
        Write-Output $u
        exit 0
    }
    'selftest' {
        $r = Invoke-SelfTest
        if (@($r | Where-Object { -not $_.ok }).Count -gt 0) { exit 1 }
        exit 0
    }
}

# Interactive main loop
Invoke-MenuLoop -Settings $settings -NoBrowser:$NoBrowser
