#requires -Version 5.1

<#
    Clash Verge Rev - ChatGPT 固定美国线路安装脚本

    这个脚本会：
      1. 备份目标电脑现有的 profiles\Script.js 和 verge.yaml；
      2. 把 Script.js 安装为 Clash Verge 的全局扩展脚本；
      3. 在 verge.yaml 中开启系统代理 / PAC 模式，并写入 pac.js 的内容；
      4. 不修改任何订阅，也不会下载或包含订阅地址。

    用法：
      powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-ChatGPT-US.ps1
      powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-ChatGPT-US.ps1 -Force
#>

[CmdletBinding()]
param(
    [string]$ConfigDir,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Write-Info {
    param([string]$Message)
    Write-Host "[*] $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host "[+] $Message" -ForegroundColor Green
}

function Write-WarnLine {
    param([string]$Message)
    Write-Host "[!] $Message" -ForegroundColor Yellow
}

function Fail {
    param([string]$Message)
    Write-Host "[x] $Message" -ForegroundColor Red
    exit 1
}

function Read-Utf8 {
    param([string]$Path)
    return [System.IO.File]::ReadAllText($Path, $utf8)
}

function Write-Utf8 {
    param([string]$Path, [string]$Text)
    [System.IO.File]::WriteAllText($Path, $Text, $utf8)
}

function Get-CompactCode {
    param([string]$Text)
    $noBlockComments = [regex]::Replace($Text, '(?s)/\*.*?\*/', '')
    $noLineComments = [regex]::Replace($noBlockComments, '(?m)//.*$', '')
    return ($noLineComments -replace '\s+', '')
}

function Test-EmptyGlobalScript {
    param([string]$Text)
    $compact = Get-CompactCode $Text
    return ($compact -eq '' -or
        $compact -eq 'functionmain(config,profileName){returnconfig;}' -or
        $compact -eq 'functionmain(config){returnconfig;}')
}

function Test-DefaultPac {
    param([string]$Text)
    $compact = ($Text -replace '\s+', '')
    if ($compact -eq '') {
        return $true
    }
    $pattern = '^functionFindProxyForURL\(url,host\)\{return"PROXY127\.0\.0\.1:(?:%mixed-port%|\d+);SOCKS5127\.0\.0\.1:(?:%mixed-port%|\d+);DIRECT;"\}$'
    return ($compact -match $pattern)
}

function Get-TopLevelBlockRange {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        [string]$Key
    )

    $start = -1
    $pattern = '^' + [regex]::Escape($Key) + ':\s*'
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match $pattern) {
            $start = $i
            break
        }
    }
    if ($start -lt 0) {
        return $null
    }

    $end = $Lines.Count
    for ($j = $start + 1; $j -lt $Lines.Count; $j++) {
        if ($Lines[$j] -match '^\S') {
            $end = $j
            break
        }
    }

    return [pscustomobject]@{ Start = $start; End = $end }
}

function Get-PacTextFromYaml {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        $Range
    )

    if (-not $Range) {
        return $null
    }

    $first = $Lines[$Range.Start]
    if ($first -match '^pac_file_content:\s*[|>]') {
        if ($Range.End -le $Range.Start + 1) {
            return ''
        }
        $parts = New-Object System.Collections.Generic.List[string]
        for ($i = $Range.Start + 1; $i -lt $Range.End; $i++) {
            $parts.Add($Lines[$i])
        }
        return ($parts -join "`n")
    }

    if ($first -match '^pac_file_content:\s*(.*)$') {
        $value = $Matches[1].Trim()
        if ($value.Length -ge 2) {
            $quote = $value.Substring(0, 1)
            if (($quote -eq '"' -or $quote -eq "'") -and $value.Substring($value.Length - 1) -eq $quote) {
                $value = $value.Substring(1, $value.Length - 2)
            }
        }
        return $value
    }

    return ''
}

function Set-TopLevelScalar {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        [string]$Key,
        [string]$Value
    )

    $pattern = '^' + [regex]::Escape($Key) + ':\s*'
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match $pattern) {
            $Lines[$i] = $Key + ': ' + $Value
            return
        }
    }
    $Lines.Add($Key + ': ' + $Value)
}

try {
    $candidates = @(
        (Join-Path $env:APPDATA 'io.github.clash-verge-rev.clash-verge-rev'),
        (Join-Path $env:APPDATA 'clash-verge')
    )

    if ([string]::IsNullOrWhiteSpace($ConfigDir)) {
        foreach ($candidate in $candidates) {
            if (Test-Path -LiteralPath (Join-Path $candidate 'verge.yaml')) {
                $ConfigDir = $candidate
                break
            }
        }
    }

    if ([string]::IsNullOrWhiteSpace($ConfigDir)) {
        Fail '没有找到 Clash Verge 配置目录。请先安装并运行 Clash Verge Rev。'
    }
    if (-not (Test-Path -LiteralPath $ConfigDir)) {
        Fail "配置目录不存在: $ConfigDir"
    }
    $ConfigDir = (Resolve-Path -LiteralPath $ConfigDir).Path

    if (Get-Process -Name 'clash-verge' -ErrorAction SilentlyContinue) {
        Fail 'Clash Verge 正在运行。请先从托盘完全退出 Clash Verge，再重新运行本脚本。'
    }

    $sourceScript = Join-Path $PSScriptRoot 'Script.js'
    $sourcePac = Join-Path $PSScriptRoot 'pac.js'
    if (-not (Test-Path -LiteralPath $sourceScript)) {
        Fail "缺少文件: $sourceScript"
    }
    if (-not (Test-Path -LiteralPath $sourcePac)) {
        Fail "缺少文件: $sourcePac"
    }

    $sourceScriptText = Read-Utf8 $sourceScript
    $sourcePacText = Read-Utf8 $sourcePac
    if ($sourcePacText -notmatch '127\.0\.0\.1:7901') {
        Fail 'pac.js 中没有找到专用端口 127.0.0.1:7901，拒绝安装。'
    }

    $vergePath = Join-Path $ConfigDir 'verge.yaml'
    if (-not (Test-Path -LiteralPath $vergePath)) {
        Fail "找不到配置文件: $vergePath。请先启动 Clash Verge Rev 并导入订阅后再运行本脚本。"
    }

    $profilesDir = Join-Path $ConfigDir 'profiles'
    $scriptDest = Join-Path $profilesDir 'Script.js'

    $existingScript = ''
    if (Test-Path -LiteralPath $scriptDest) {
        $existingScript = Read-Utf8 $scriptDest
    }
    $scriptCompactSource = Get-CompactCode $sourceScriptText
    $scriptCompactExisting = Get-CompactCode $existingScript
    $scriptIsEmpty = Test-EmptyGlobalScript $existingScript
    $scriptIsOurs = ($scriptCompactExisting -eq $scriptCompactSource)
    $scriptIsCustom = -not ($scriptIsEmpty -or $scriptIsOurs)

    $vergeText = Read-Utf8 $vergePath
    $newline = "`n"
    if ($vergeText.Contains("`r`n")) {
        $newline = "`r`n"
    }

    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($line in ($vergeText -split '\r?\n')) {
        $lines.Add($line)
    }

    $pacRange = Get-TopLevelBlockRange -Lines $lines -Key 'pac_file_content'
    $existingPac = Get-PacTextFromYaml -Lines $lines -Range $pacRange
    if ($null -eq $existingPac) {
        $existingPac = ''
    }
    $pacCompactSource = ($sourcePacText -replace '\s+', '')
    $pacCompactExisting = ($existingPac -replace '\s+', '')
    $pacIsOurs = ($pacCompactExisting -eq $pacCompactSource)
    $pacIsDefault = Test-DefaultPac $existingPac
    $pacIsCustom = -not ($pacIsOurs -or $pacIsDefault)

    if ($scriptIsCustom -or $pacIsCustom) {
        $problem = @()
        if ($scriptIsCustom) {
            $problem += "已有自定义全局脚本: $scriptDest"
        }
        if ($pacIsCustom) {
            $problem += "已有自定义 PAC: $vergePath"
        }
        $message = "检测到以下已有自定义内容：`n  - " + ($problem -join "`n  - ")
        if (-not $Force) {
            Fail ($message + "`n为避免覆盖，本次没有做任何修改。请先备份/合并，或确认后用 -Force 重新运行（仍会先备份原文件）。")
        }
        Write-WarnLine ($message + "`n已指定 -Force，将备份后覆盖。")
    }

    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $baseStamp = $stamp
    $counter = 1
    while ((Test-Path -LiteralPath ($vergePath + '.bak-' + $stamp)) -or
           (Test-Path -LiteralPath ($scriptDest + '.bak-' + $stamp))) {
        $stamp = $baseStamp + '-' + $counter
        $counter++
    }

    Copy-Item -LiteralPath $vergePath -Destination ($vergePath + '.bak-' + $stamp) -Force
    $scriptBackup = ''
    if (Test-Path -LiteralPath $scriptDest) {
        $scriptBackup = $scriptDest + '.bak-' + $stamp
        Copy-Item -LiteralPath $scriptDest -Destination $scriptBackup -Force
    }

    $pacBody = New-Object System.Collections.Generic.List[string]
    $pacBody.Add('pac_file_content: |')
    $pacNormalized = ($sourcePacText -replace "`r`n", "`n").TrimEnd()
    foreach ($pacLine in ($pacNormalized -split "`n")) {
        if ($pacLine -eq '') {
            $pacBody.Add('')
        } else {
            $pacBody.Add('  ' + $pacLine)
        }
    }

    if ($pacRange) {
        if ($lines[$pacRange.Start] -match '^pac_file_content:\s*[|>]') {
            $lines.RemoveRange($pacRange.Start, $pacRange.End - $pacRange.Start)
        } else {
            $lines.RemoveAt($pacRange.Start)
        }
        $lines.InsertRange($pacRange.Start, $pacBody)
    } else {
        if ($lines.Count -gt 0 -and $lines[$lines.Count - 1] -ne '') {
            $lines.Add('')
        }
        $lines.AddRange($pacBody)
    }

    Set-TopLevelScalar -Lines $lines -Key 'proxy_auto_config' -Value 'true'
    Set-TopLevelScalar -Lines $lines -Key 'enable_system_proxy' -Value 'true'

    $newVergeText = ($lines -join $newline)
    if ($newVergeText -notmatch '(?m)^proxy_auto_config:\s*true\s*$' -or
        $newVergeText -notmatch '(?m)^enable_system_proxy:\s*true\s*$' -or
        $newVergeText -notmatch '127\.0\.0\.1:7901') {
        Fail '写入前的自检失败：verge.yaml 结果不完整。原文件未改动。'
    }

    Write-Utf8 -Path $vergePath -Text $newVergeText

    if (-not (Test-Path -LiteralPath $profilesDir)) {
        New-Item -ItemType Directory -Path $profilesDir -Force | Out-Null
    }
    Copy-Item -LiteralPath $sourceScript -Destination $scriptDest -Force

    Write-Ok '安装完成。'
    Write-Host ('配置目录: ' + $ConfigDir)
    Write-Host ('verge.yaml 备份: ' + $vergePath + '.bak-' + $stamp)
    if ($scriptBackup -ne '') {
        Write-Host ('Script.js 备份: ' + $scriptBackup)
    }
    Write-Host ''
    Write-Host '下一步:'
    Write-Host '  1. 启动 Clash Verge Rev。'
    Write-Host '  2. 确认已经导入并选中你的订阅。'
    Write-Host '  3. 确认“系统代理”为开启状态（当前应为 PAC 模式）。'
    Write-Host '  4. 启动或重启 ChatGPT。'
    Write-Host '  5. 打开 Clash Verge 的“连接”页面，确认 chatgpt.com 走 ChatGPT-US。'
    exit 0
}
catch {
    Fail ('脚本执行失败: ' + $_.Exception.Message)
}
