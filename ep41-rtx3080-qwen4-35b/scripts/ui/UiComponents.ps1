# 玩客笔记统一大模型便携启动器 · 共享终端 UI 组件库（Terminal UI Template V1.0）
# 兼容 Windows Terminal / 传统 conhost / Windows PowerShell 5.1 / PowerShell 7+
# 无外部依赖，支持宽屏双列（>=96 列）与窄屏单列自适应回退

$script:UiTheme = @{
    Brand     = 'Cyan'
    Accent    = 'Cyan'
    Primary   = 'White'
    Body      = 'Gray'
    Muted     = 'DarkGray'
    Divider   = 'DarkGray'
    BarFilled = 'Cyan'
    BarEmpty  = 'DarkCyan'
    Ok        = 'Green'
    Warn      = 'Yellow'
    Err       = 'Red'
}

function Get-UiWidth {
    param([int]$ForceWidth = 0)
    if ($ForceWidth -gt 0) {
        return [Math]::Max(64, [Math]::Min(120, $ForceWidth))
    }
    try {
        $w = [int]$Host.UI.RawUI.WindowSize.Width
        if ($w -ge 64) { return [Math]::Min(112, $w - 4) }
    } catch { }
    return 96
}

function Get-DisplayWidth {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return 0 }
    $w = 0
    foreach ($ch in $Text.ToCharArray()) {
        $code = [int]$ch
        if (
            ($code -eq 0x00B7) -or
            ($code -eq 0x25CF) -or
            ($code -eq 0x25CB) -or
            ($code -ge 0x1100 -and $code -le 0x115F) -or
            ($code -ge 0x2E80 -and $code -le 0x303E) -or
            ($code -ge 0x3041 -and $code -le 0x33FF) -or
            ($code -ge 0x3400 -and $code -le 0x4DBF) -or
            ($code -ge 0x4E00 -and $code -le 0xA4CF) -or
            ($code -ge 0xAC00 -and $code -le 0xD7AF) -or
            ($code -ge 0xF900 -and $code -le 0xFAFF) -or
            ($code -ge 0xFE10 -and $code -le 0xFE6F) -or
            ($code -ge 0xFF01 -and $code -le 0xFF60) -or
            ($code -ge 0xFFE0 -and $code -le 0xFFE6)
        ) {
            $w += 2
        } else {
            $w += 1
        }
    }
    return $w
}

function Format-PadRightDisplay {
    param([string]$Text, [int]$TargetWidth)
    $dw = Get-DisplayWidth $Text
    if ($dw -ge $TargetWidth) { return $Text }
    return ($Text + (' ' * ($TargetWidth - $dw)))
}

function Format-TruncateDisplay {
    param([string]$Text, [int]$MaxWidth)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    if ((Get-DisplayWidth $Text) -le $MaxWidth) { return $Text }
    if ($MaxWidth -le 3) { return '...' }
    $sb = New-Object System.Text.StringBuilder
    $w = 0
    $limit = $MaxWidth - 3
    foreach ($ch in $Text.ToCharArray()) {
        $cw = Get-DisplayWidth ([string]$ch)
        if (($w + $cw) -gt $limit) { break }
        [void]$sb.Append($ch)
        $w += $cw
    }
    return ($sb.ToString() + '...')
}

function Format-ShortPath {
    param([string]$PathText, [int]$MaxWidth = 42)
    if ([string]::IsNullOrWhiteSpace($PathText)) { return '' }
    if ((Get-DisplayWidth $PathText) -le $MaxWidth) { return $PathText }
    $parts = $PathText -split '[\\/]'
    if ($parts.Count -ge 3) {
        $head = $parts[0]
        $tail = $parts[$parts.Count - 1]
        $cand = "$head\...\$tail"
        if ((Get-DisplayWidth $cand) -le $MaxWidth) { return $cand }
    }
    return (Format-TruncateDisplay -Text $PathText -MaxWidth $MaxWidth)
}

function Write-UiDivider {
    param([int]$Width = 96, [switch]$Strong)
    $ch = if ($Strong) { '=' } else { '-' }
    Write-Host ('  ' + ($ch * $Width)) -ForegroundColor $script:UiTheme.Divider
}

function Write-UiBrandBar {
    param(
        [string]$BrandLeft = '玩客笔记 · LLM Launcher',
        [string]$RightText = '',
        [string]$Badge = '',
        [int]$Width = 96
    )
    Write-Host ''
    $leftFull = if ($Badge) { "$BrandLeft  $Badge" } else { $BrandLeft }
    $lw = Get-DisplayWidth $leftFull
    $rw = Get-DisplayWidth $RightText
    $gap = [Math]::Max(2, $Width - $lw - $rw)
    Write-Host '  ' -NoNewline
    Write-Host $BrandLeft -ForegroundColor $script:UiTheme.Brand -NoNewline
    if ($Badge) {
        Write-Host ('  ' + $Badge) -ForegroundColor $script:UiTheme.Warn -NoNewline
    }
    if ($RightText) {
        Write-Host ((' ' * $gap) + $RightText) -ForegroundColor $script:UiTheme.Body
    } else {
        Write-Host ''
    }
    Write-UiDivider -Width $Width
}

function Write-UiSectionTitle {
    param([string]$Title)
    Write-Host ''
    Write-Host ('  ' + $Title) -ForegroundColor $script:UiTheme.Brand
}

function Write-UiRowPair {
    param(
        [string]$LeftText,
        [string]$RightText,
        [string]$LeftColor = 'Gray',
        [string]$RightColor = 'White',
        [int]$Width = 96
    )
    $lw = Get-DisplayWidth $LeftText
    $rw = Get-DisplayWidth $RightText
    if (($lw + $rw + 2) -le $Width) {
        $gap = $Width - $lw - $rw
        Write-Host '  ' -NoNewline
        Write-Host $LeftText -ForegroundColor $LeftColor -NoNewline
        Write-Host (' ' * $gap) -NoNewline
        Write-Host $RightText -ForegroundColor $RightColor
    } else {
        Write-Host ('  ' + $LeftText) -ForegroundColor $LeftColor
        Write-Host ('    ' + $RightText) -ForegroundColor $RightColor
    }
}

function Write-UiBarRow {
    param(
        [string]$Label,
        [double]$Used,
        [double]$Total,
        [string]$StatText,
        [int]$Width = 96,
        [int]$BarWidth = 28,
        [string]$FillColor = 'Cyan'
    )
    $effectiveBar = if ($Width -lt 82) { [Math]::Min(16, $BarWidth) } else { $BarWidth }
    $ratio = if ($Total -gt 0) { [Math]::Max(0.0, [Math]::Min(1.0, $Used / $Total)) } else { 0.0 }
    $filled = [int][Math]::Round($ratio * $effectiveBar)
    if ($Used -gt 0 -and $filled -eq 0) { $filled = 1 }
    $empty = [Math]::Max(0, $effectiveBar - $filled)

    $labelPadded = Format-PadRightDisplay -Text $Label -TargetWidth 6
    $leftWidth = (Get-DisplayWidth $labelPadded) + 2 + $effectiveBar
    $statWidth = Get-DisplayWidth $StatText

    Write-Host '  ' -NoNewline
    Write-Host $labelPadded -ForegroundColor $script:UiTheme.Body -NoNewline
    Write-Host '[' -ForegroundColor $script:UiTheme.Muted -NoNewline
    if ($filled -gt 0) { Write-Host ('#' * $filled) -ForegroundColor $FillColor -NoNewline }
    if ($empty -gt 0) { Write-Host ('.' * $empty) -ForegroundColor $script:UiTheme.BarEmpty -NoNewline }
    Write-Host ']' -ForegroundColor $script:UiTheme.Muted -NoNewline

    $gap = $Width - $leftWidth - $statWidth
    if ($gap -ge 2) {
        Write-Host (' ' * $gap) -NoNewline
        Write-Host $StatText -ForegroundColor $script:UiTheme.Primary
    } else {
        Write-Host ''
        Write-Host ('        ' + $StatText) -ForegroundColor $script:UiTheme.Primary
    }
}

function Write-UiTwoColMenu {
    param(
        [string]$LeftTitle,
        [array]$LeftItems,
        [string]$RightTitle,
        [array]$RightItems,
        [int]$Width = 96
    )
    $wide = ($Width -ge 92)
    if ($wide) {
        $colW = [int][Math]::Floor($Width / 2)
        Write-Host ''
        Write-Host '  ' -NoNewline
        Write-Host (Format-PadRightDisplay -Text $LeftTitle -TargetWidth $colW) -ForegroundColor $script:UiTheme.Brand -NoNewline
        Write-Host $RightTitle -ForegroundColor $script:UiTheme.Brand
        Write-Host ''
        $rows = [Math]::Max($LeftItems.Count, $RightItems.Count)
        for ($i = 0; $i -lt $rows; $i++) {
            Write-Host '  ' -NoNewline
            if ($i -lt $LeftItems.Count) {
                $li = $LeftItems[$i]
                $lText = Format-TruncateDisplay -Text ([string]$li.Text) -MaxWidth ($colW - 2)
                $lColor = if ($li.Color) { [string]$li.Color } else { 'White' }
                Write-Host (Format-PadRightDisplay -Text $lText -TargetWidth $colW) -ForegroundColor $lColor -NoNewline
            } else {
                Write-Host (' ' * $colW) -NoNewline
            }
            if ($i -lt $RightItems.Count) {
                $ri = $RightItems[$i]
                $rText = Format-TruncateDisplay -Text ([string]$ri.Text) -MaxWidth ($Width - $colW)
                $rColor = if ($ri.Color) { [string]$ri.Color } else { 'White' }
                Write-Host $rText -ForegroundColor $rColor
            } else {
                Write-Host ''
            }
        }
    } else {
        Write-UiSectionTitle $LeftTitle
        foreach ($li in $LeftItems) {
            $lColor = if ($li.Color) { [string]$li.Color } else { 'White' }
            Write-Host ('  ' + [string]$li.Text) -ForegroundColor $lColor
        }
        Write-UiSectionTitle $RightTitle
        foreach ($ri in $RightItems) {
            $rColor = if ($ri.Color) { [string]$ri.Color } else { 'White' }
            Write-Host ('  ' + [string]$ri.Text) -ForegroundColor $rColor
        }
    }
}
