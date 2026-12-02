#requires -Version 5.1
<#
.SYNOPSIS
  新机/重装后一条命令装完：稳定层（兼容补丁）+ 模型放行（Gemini 4 两档 + Gemini 3 Flash）+ 两处官方缺陷修复。

.DESCRIPTION
  把原来要手跑的两条命令合成一条，并在每一步前后做前置检查与结果断言：

    1. 环境自检：IDE 目录、version.dll/config.json（缺了从仓库根自动补）、zk 插件 9.9.537、node、代理端口
    2. 稳定层：StableBootstrap -Mode Gemini37 -NoLaunch（关掉 IDE 后打兼容补丁，不自动拉起）
    3. 模型放行：应用模型放行.ps1（7 个补丁锚点 + 贴图 MIME + Export Blob + profile 同步）
    4. 验收：StableBootstrap -CheckOnly 必须 KnownTarget=true，并打印实际放行清单

  幂等：重复运行结果一致；已就位的步骤会很快跳过。

.PARAMETER InstallRoot
  IDE 安装目录，默认 D:\Antigravity。模型放行脚本目前只认 D:\Antigravity。

.PARAMETER ForceKill
  IDE 正在运行时直接关闭（不弹确认）。不加这个参数时脚本会停下来问你。

.PARAMETER SkipModelUnlock
  只打稳定层，不放行新模型（此时贴图/Export 两个官方 bug 仍在）。

.PARAMETER CheckEnv
  只做第 1 步环境自检并退出，不修改任何文件。

.PARAMETER Launch
  收尾时用兼容启动器把 IDE 拉起来。

.EXAMPLE
  .\一键装好.cmd
  .\一键装好.cmd -ForceKill -Launch
#>
[CmdletBinding()]
param(
    [string]$InstallRoot = 'D:\Antigravity',
    [switch]$ForceKill,
    [switch]$SkipModelUnlock,
    [switch]$CheckEnv,
    [switch]$Launch
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$problems = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]

function Write-Step {
    param([string]$Text)
    Write-Host ''
    Write-Host "== $Text" -ForegroundColor Cyan
}

function Write-Ok { param([string]$Text) Write-Host "   OK  $Text" -ForegroundColor Green }
function Write-Warn { param([string]$Text) Write-Host "   !   $Text" -ForegroundColor Yellow }
function Write-Bad { param([string]$Text) Write-Host "   X   $Text" -ForegroundColor Red }

# ---------- 1. 环境自检 ----------
Write-Step '1/4 环境自检'

$ideExe = Join-Path $InstallRoot 'Antigravity.exe'
if (Test-Path -LiteralPath $ideExe) { Write-Ok "IDE：$InstallRoot" } else { Write-Bad "找不到 $ideExe"; $problems.Add('装 IDE 到 D:\Antigravity（版本必须 1.20.6）') }

foreach ($name in @('version.dll', 'config.json')) {
    $dst = Join-Path $InstallRoot $name
    $src = Join-Path $repoRoot $name
    if (Test-Path -LiteralPath $dst) { Write-Ok "$name 已在位" }
    elseif (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination $dst -Force
        Write-Ok "$name 已从仓库复制到 IDE 根目录"
    }
    else { Write-Bad "缺少 $name（IDE 根和仓库根都没有）"; $problems.Add("补 $name 到 $InstallRoot") }
}

$extRoot = Join-Path $env:USERPROFILE '.antigravity\extensions'
$extDir = Join-Path $extRoot 'zk-agent.zk-proxy-pro-9.9.537'
if (Test-Path -LiteralPath (Join-Path $extDir 'package.json')) { Write-Ok 'zk 插件 9.9.537 已在位' }
else {
    $others = @(Get-ChildItem -LiteralPath $extRoot -Directory -Filter 'zk-agent.zk-proxy-pro-*' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
    if ($others.Count -gt 0) { Write-Bad "插件版本不对：$($others -join ', ')，需要 zk-agent.zk-proxy-pro-9.9.537" }
    else { Write-Bad "缺少插件目录 $extDir" }
    $problems.Add('把 zk-agent.zk-proxy-pro-9.9.537 整个目录放进 %USERPROFILE%\.antigravity\extensions\')
}

if (Get-Command node -ErrorAction SilentlyContinue) { Write-Ok "node $(node -v)" } else { Write-Bad '找不到 node（补丁脚本要用）'; $problems.Add('安装 Node.js 18+') }

$proxyOk = $false
try {
    $client = [System.Net.Sockets.TcpClient]::new()
    $proxyOk = $client.ConnectAsync('127.0.0.1', 51081).Wait(1500) -and $client.Connected
    $client.Dispose()
} catch { $proxyOk = $false }
if ($proxyOk) { Write-Ok '代理 127.0.0.1:51081 可达' } else { Write-Warn '代理 127.0.0.1:51081 不可达（不阻断安装，但 IDE 登录/请求会失败）'; $warnings.Add('先把 dotsvpn 起在 51081') }

foreach ($file in @('Antigravity稳定模式.ps1', 'StableBootstrap.ps1', '应用模型放行.ps1', 'model-unlock\patch-workbench.mjs')) {
    if (-not (Test-Path -LiteralPath (Join-Path $repoRoot $file))) { $problems.Add("仓库缺文件：$file") }
}

if ($problems.Count -gt 0) {
    Write-Host ''
    Write-Host '环境自检未通过，先补齐下面几项再跑：' -ForegroundColor Red
    $problems | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    exit 1
}
Write-Ok '环境自检通过'
if ($CheckEnv) { exit 0 }

# ---------- 2. 稳定层 ----------
Write-Step "2/4 稳定层（兼容补丁）→ $InstallRoot"

$agCount = @(Get-Process Antigravity -ErrorAction SilentlyContinue).Count
if ($agCount -gt 0) {
    if ($ForceKill) { Write-Warn "IDE 正在运行（$agCount 进程），按 -ForceKill 关闭" }
    else {
        Write-Warn "IDE 正在运行（$agCount 进程），继续会关闭它——未保存的编辑内容会丢失"
        $answer = Read-Host '   输入 y 继续，其他键退出'
        if ($answer -notmatch '^(y|Y|yes)$') { Write-Host '已取消。关掉 IDE 后重跑，或加 -ForceKill。' -ForegroundColor Yellow; exit 3 }
    }
}

# 直接用 Bootstrap 的 Apply 路径：-NoLaunch 不拉 IDE，-StopRunningProcesses 负责关干净
$bootstrapArgs = @(
    '-NoProfile', '-File', (Join-Path $repoRoot 'StableBootstrap.ps1'),
    '-InstallRoot', $InstallRoot,
    '-StateRoot', $repoRoot,
    '-Mode', 'Gemini37',
    '-NoLaunch',
    '-SuppressErrorDialog'
)
if ($agCount -gt 0) { $bootstrapArgs += '-StopRunningProcesses' }
elseif (@(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match 'language_server' -and $_.Path -like "$InstallRoot\*" }).Count -gt 0) {
    Write-Warn '检测到残留 language_server，一并关闭'
    $bootstrapArgs += '-StopRunningProcesses'
}
& pwsh @bootstrapArgs
if ($LASTEXITCODE -ne 0) { Write-Bad "稳定层失败（exit $LASTEXITCODE）"; exit 2 }

$workbench = Join-Path $InstallRoot 'resources\app\out\vs\workbench\workbench.desktop.main.js'
$wbText = [IO.File]::ReadAllText($workbench)
if (-not $wbText.Contains('_agGemini37')) { $wbText = $null; Write-Bad '稳定层跑完但 workbench 里没有 _agGemini37 标记，补丁没生效'; exit 2 }
$wbText = $null
Write-Ok 'workbench 已带兼容标记'

if ($SkipModelUnlock) {
    Write-Warn '已跳过模型放行（-SkipModelUnlock）：贴图 / Export 两个官方 bug 仍存在'
    exit 0
}

# ---------- 3. 模型放行 ----------
Write-Step '3/4 模型放行 + 两处官方缺陷修复'
& pwsh -NoProfile -File (Join-Path $repoRoot '应用模型放行.ps1') -ForceKill
if ($LASTEXITCODE -ne 0) { Write-Bad "模型放行失败（exit $LASTEXITCODE）"; exit 4 }

# ---------- 4. 验收 ----------
Write-Step '4/4 验收'
$state = & pwsh -NoProfile -File (Join-Path $repoRoot 'StableBootstrap.ps1') -CheckOnly | ConvertFrom-Json
if (-not $state.KnownTarget) {
    Write-Bad 'KnownTarget=false：启动器不认当前目标，会每次重打补丁'
    Write-Host '   补救：pwsh -File .\应用模型放行.ps1 -ProfileOnly' -ForegroundColor Yellow
    exit 5
}
Write-Ok "KnownTarget=true（模式 $($state.SelectedModeLabel) / $($state.SelectedMode)）"
Write-Ok "main   $($state.MainSha256.Substring(0,16))..."
Write-Ok "wb     $($state.WorkbenchSha256.Substring(0,16))..."

$patchText = [IO.File]::ReadAllText((Join-Path $repoRoot 'model-unlock\patch-workbench.mjs'))
$labels = [regex]::Matches($patchText, "(?m)^\s*\{\s*label:\s*'([^']+)'") | ForEach-Object { $_.Groups[1].Value }
if ($labels.Count -gt 0) { Write-Ok "放行清单（$($labels.Count) 项）：$($labels -join ' / ')" }
if ($warnings.Count -gt 0) { $warnings | ForEach-Object { Write-Warn $_ } }

Write-Host ''
Write-Host '装完了。验收三件事：下拉有 Gemini 4 Hydrogen 两档 → 贴张 PNG 不报错 → … → Export 出 .md' -ForegroundColor Green
Write-Host '日常只点桌面图标（已被改写成兼容启动）。' -ForegroundColor Green

if ($Launch) {
    $vbs = Join-Path $repoRoot 'Launch-StableHidden.vbs'
    if (Test-Path -LiteralPath $vbs) { Start-Process -FilePath 'wscript.exe' -ArgumentList "`"$vbs`""; Write-Ok '已通过兼容启动器拉起 IDE' }
    else { Write-Warn '找不到 Launch-StableHidden.vbs，请手动点桌面图标' }
}
exit 0
