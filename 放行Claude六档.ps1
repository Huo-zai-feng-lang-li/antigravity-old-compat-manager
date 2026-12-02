#requires -Version 5.1
<#
.SYNOPSIS
  【已更名，保留为兼容入口】实际逻辑在 `应用模型放行.ps1`。

.DESCRIPTION
  2026-12-02 更名原因：脚本早就不是"Claude 六档"了——Claude 5.5 六档已随账号档位收窄下线，
  当前放行的是 Gemini 4 Hydrogen (Fast / High Effort) 与 Gemini 3 Flash，具体清单由
  model-unlock\patch-workbench.mjs 顶部 MODELS 决定。

  本文件只做参数转发，行为与 `应用模型放行.ps1` 完全一致；新脚本名请用后者。

.EXAMPLE
  pwsh -File .\放行Claude六档.ps1 -ForceKill
#>
[CmdletBinding()]
param(
  [switch]$ForceKill
)

$target = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) '应用模型放行.ps1'
if (-not (Test-Path -LiteralPath $target)) { throw "找不到 $target" }

Write-Host "提示：放行Claude六档.ps1 已更名为 应用模型放行.ps1（当前放行对象是 Gemini 4，不是 Claude 六档），本次自动转发。" -ForegroundColor Yellow
& $target @PSBoundParameters
exit $LASTEXITCODE
