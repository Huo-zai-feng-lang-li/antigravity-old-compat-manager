#requires -Version 5.1
<#
.SYNOPSIS
  给锁死的旧版 Antigravity（D:\Antigravity）应用/恢复 workbench 补丁（幂等，可重复运行）。

.DESCRIPTION
  一次注入 7 个补丁锚点：
    - 6 处模型/路由放行（内容由 model-unlock\patch-workbench.mjs 顶部 MODELS 决定，
      当前 = Gemini 4 Hydrogen (Fast/High Effort) + Gemini 3 Flash (Fast)）；
    - 2 处官方缺陷修复：合成项贴图 MIME 表、会话 Export 的 Blob 类型。
  打完补丁后同步 bootstrap profile（profiles\local-generated.json），
  让启动器把当前 workbench 认成"已知目标"，避免每次启动多读 23MB 文件。

  前置：稳定层（一键安装稳定模式）必须已就位，workbench 里应含 _agGemini37 标记。
  只打前端补丁会造成"main.js 未补、workbench 补过"的半套状态，脚本会直接拒绝。

  名称说明：本脚本旧名 `放行Claude六档.ps1`（Claude 5.5 六档是 2026-10 的放行对象，已下线）。
  旧文件保留为兼容入口，实际逻辑在本文件。

.PARAMETER ForceKill
  运行前自动关闭 Antigravity 与 language_server（默认检测到进程则中止）。

.PARAMETER SkipProfileSync
  只打补丁，不更新 bootstrap profile（排查 profile 问题时用）。

.PARAMETER ProfileOnly
  不打补丁，只重算并同步 bootstrap profile + 跑启动器判定（改完补丁或排查 KnownTarget 时用）。

.EXAMPLE
  pwsh -File .\应用模型放行.ps1 -ForceKill
#>
[CmdletBinding()]
param(
  [switch]$ForceKill,
  [switch]$SkipProfileSync,
  [switch]$ProfileOnly
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$patch = Join-Path $root "model-unlock\patch-workbench.mjs"
$ideRoot = "D:\Antigravity"
$wb = Join-Path $ideRoot "resources\app\out\vs\workbench\workbench.desktop.main.js"
$mainJs = Join-Path $ideRoot "resources\app\out\main.js"
$extJs = Join-Path $ideRoot "resources\app\extensions\antigravity\dist\extension.js"
$bridge = Join-Path $ideRoot "resources\app\dao-one-ls-agent-pro.cjs"

if (-not (Test-Path $patch)) { throw "找不到补丁脚本：$patch" }
if (-not (Test-Path $wb)) { throw "找不到 workbench：$wb（确认 Antigravity 装在 D:\Antigravity）" }

# 稳定层前置检查：workbench 必须已含 Gemini37 兼容补丁标记
$wbText = [IO.File]::ReadAllText($wb)
if (-not $wbText.Contains('_agGemini37')) {
  throw "当前 workbench 不含稳定层标记 _agGemini37：请先跑「一键安装稳定模式」把兼容层打好，再回来跑本脚本。"
}
$wbText = $null

function Get-AgState {
  $ag = @(Get-Process Antigravity -ErrorAction SilentlyContinue).Count
  $ls = @(Get-Process | Where-Object { $_.ProcessName -match "language_server" -and $_.Path -like "D:\Antigravity\*" }).Count
  return [pscustomobject]@{ Ag = $ag; Ls = $ls }
}

$st = Get-AgState
if (-not $ProfileOnly -and ($st.Ag -gt 0 -or $st.Ls -gt 0)) {
  if (-not $ForceKill) {
    Write-Warning "检测到 Antigravity/language_server 仍在运行（ag=$($st.Ag) ls=$($st.Ls)）。请先完全退出，或用 -ForceKill 由脚本关闭后重试。"
    return
  }
  Write-Host "关闭 Antigravity / language_server ..." -ForegroundColor Yellow
  Get-Process Antigravity -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Get-Process | Where-Object { $_.ProcessName -match "language_server" -and $_.Path -like "D:\Antigravity\*" } | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 7
  $st = Get-AgState
  if ($st.Ag -gt 0) { Get-Process Antigravity -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 5 }
}

$node = (Get-Command node -ErrorAction SilentlyContinue)
if (-not $node) { throw "未找到 node，请先安装 Node.js 或用项目自带环境。" }

if (-not $ProfileOnly) {
  Write-Host "应用 workbench 补丁（幂等：先还原干净基线再注入 7 处补丁）..." -ForegroundColor Cyan
  & node $patch
  if ($LASTEXITCODE -ne 0) { throw "补丁脚本失败（exit=$LASTEXITCODE），workbench 已被还原为干净基线，未注入半成品。" }
}

# 只认 MODELS 数组里真正的条目（注释示例都带 // 前缀，行首是 { 的才是放行项）
$patchText = Get-Content -LiteralPath $patch -Raw
$labels = @()
$modelsStart = $patchText.IndexOf('const MODELS = [')
if ($modelsStart -ge 0) {
  $modelsEnd = $patchText.IndexOf('];', $modelsStart)
  if ($modelsEnd -gt $modelsStart) {
    $block = $patchText.Substring($modelsStart, $modelsEnd - $modelsStart)
    $labels = @([regex]::Matches($block, "(?m)^\s*\{ label: '([^']+)'") | ForEach-Object { $_.Groups[1].Value })
  }
}

function Get-Sha256 {
  param([string]$Path)
  if (-not [string]::IsNullOrWhiteSpace($Path) -and (Test-Path -LiteralPath $Path -PathType Leaf)) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
  }
  return $null
}

function Find-AgentProSource {
  $dir = Join-Path $env:USERPROFILE ".antigravity\extensions"
  if (-not (Test-Path $dir)) { return $null }
  $dirs = Get-ChildItem -LiteralPath $dir -Directory -Filter "zk-agent.zk-proxy-pro-*" -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending
  foreach ($d in $dirs) {
    $p = Join-Path $d.FullName "vendor\bundled-origin\source.js"
    if (Test-Path -LiteralPath $p -PathType Leaf) { return $p }
  }
  return $null
}

function Sync-BootstrapProfile {
  $profileDir = Join-Path $root "profiles"
  New-Item -ItemType Directory -Force -Path $profileDir | Out-Null
  $file = Join-Path $profileDir "local-generated.json"

  $list = @()
  if (Test-Path -LiteralPath $file) {
    try { $list = @(Get-Content -LiteralPath $file -Raw | ConvertFrom-Json) } catch { $list = @() }
    Copy-Item -LiteralPath $file -Destination "$file.bak" -Force
  }

  $bs = Get-Content -LiteralPath (Join-Path $root "StableBootstrap.ps1") -Raw
  $schema = [int]([regex]::Match($bs, "currentSchemaVersion\s*=\s*(\d+)").Groups[1].Value)
  $patchVersion = [regex]::Match($bs, "currentPatchVersion\s*=\s*'([^']+)'").Groups[1].Value

  $agentPro = Find-AgentProSource
  $agentProCompat = if ($agentPro) { Join-Path (Split-Path -Parent $agentPro) "_ag-gemini37-compat.cjs" } else { $null }

  $mainHash = Get-Sha256 $mainJs
  $wbHash = Get-Sha256 $wb
  $extHash = Get-Sha256 $extJs
  $bridgeHash = Get-Sha256 $bridge
  $agentProHash = Get-Sha256 $agentPro
  $agentProCompatHash = Get-Sha256 $agentProCompat

  $entry = [ordered]@{
    schemaVersion              = $schema
    mode                       = "Gemini37"
    patchVersion               = $patchVersion
    createdUtc                 = [DateTime]::UtcNow.ToString("o")
    targetMainSha256           = $mainHash
    targetWorkbenchSha256      = $wbHash
    targetExtensionSha256      = $extHash
    targetBridgeSha256         = $bridgeHash
    targetAgentProSha256       = $agentProHash
    targetAgentProCompatSha256 = $agentProCompatHash
    adapter                    = "catalog-dual-transport-v3"
  }

  # 同一个 main 只保留一条目标记录，避免 profile 无限增长
  $kept = @($list | Where-Object { -not ($_.mode -eq "Gemini37" -and $_.targetMainSha256 -eq $mainHash) })
  $out = @($kept) + @([pscustomobject]$entry)

  $json = $out | ConvertTo-Json -Depth 10
  Set-Content -LiteralPath $file -Value $json -Encoding UTF8
  return [pscustomobject]@{ File = $file; Schema = $schema; PatchVersion = $patchVersion; AgentProFound = [bool]$agentPro }
}

$final = Get-AgState
$verb = if ($ProfileOnly) { "profile 同步" } else { "补丁完成" }
if ($labels.Count -eq 0) {
  Write-Host "$verb。当前 ag=$($final.Ag) ls=$($final.Ls)。MODELS 为空，下拉为官方原生状态。" -ForegroundColor Green
} else {
  Write-Host "$verb。当前 ag=$($final.Ag) ls=$($final.Ls)。放行清单 $($labels.Count) 项：$($labels -join ' / ')。" -ForegroundColor Green
}

if ($SkipProfileSync) {
  Write-Host "已跳过 profile 同步（-SkipProfileSync）。" -ForegroundColor Yellow
  exit 0
}

try {
  $sync = Sync-BootstrapProfile
  Write-Host "profile 已同步：$($sync.File)（schema=$($sync.Schema) patch=$($sync.PatchVersion) agentPro=$($sync.AgentProFound)）" -ForegroundColor Green
} catch {
  Write-Warning "profile 同步失败（不影响补丁本身）：$($_.Exception.Message)"
  exit 0
}

# 用启动器自己的判定做闭环验证：KnownTarget 应为 true
try {
  $pwshExe = (Get-Command pwsh -ErrorAction SilentlyContinue).Source
  if (-not $pwshExe) { $pwshExe = (Get-Command powershell -ErrorAction SilentlyContinue).Source }
  if ($pwshExe) {
    $raw = & $pwshExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root "StableBootstrap.ps1") -CheckOnly 2>$null
    $state = $raw | ConvertFrom-Json
    if ($state.KnownTarget) {
      Write-Host "启动器判定：KnownTarget=true（健康态，启动将跳过补丁）" -ForegroundColor Green
    } else {
      Write-Warning "启动器判定：KnownTarget=false（下次启动会走一次兼容检查，但不会覆盖模型补丁；若反复出现请贴这行输出）"
      Write-Host "  main=$($state.MainSha256) wb=$($state.WorkbenchSha256)" -ForegroundColor DarkGray
    }
  }
} catch {
  Write-Warning "启动器判定读取失败：$($_.Exception.Message)"
}

Write-Host "启动后默认仍是官方模型，手动切到上面的档位即用；贴图与会话 Export 的两处修复同时生效。" -ForegroundColor Green
