# antigravity-old-compat-manager

[GitHub 仓库](https://github.com/Huo-zai-feng-lang-li/antigravity-old-compat-manager)

## 项目定位

Antigravity IDE **兼容层管理器**，与 [Antigravity-Injection](https://github.com/Huo-zai-feng-lang-li/Antigravity-Injection) 插件（zk-agent.zk-proxy-pro）配合使用。

- **本项目（兼容层 & 审查工具箱）**：Bridge 修补部署、模型列表过滤、版本伪装、认证时序修复、备份恢复、**独立 API 驱动代码审查子代理 MCP（Subagent MCP）**
- **插件（注入层）**：提示词注入、会话标题简体中文、文件上下文元信息、历史摘要剔除、模型解锁（全量模型目录，v9.9.528+ 默认禁用、保留手动恢复）、流式响应结束保险、模型改写/动态映射、**推理强度 High 提升（v9.9.529+：主对话 thinkingBudget 1024→-1）**、**新模型放行（v9.9.529+：前端 model-unlock 注入 + zk `/__agtarget` 选择旁路，当前为 Gemini 4 Hydrogen 两档 + Gemini 3 Flash）**、本地 HTTP 代理

两个项目功能零重叠，必须同时运行才能获得完整功能。

> 注：模型改写/动态映射已于 v9.9.524 从本项目移入插件源码。本项目不再负责模型改写注入。

## 当前可用交付

- 推荐双击桌面的 `Antigravity 稳定版.lnk`；健康时无黑窗快速启动，IDE 更新后自动检查并在结构兼容时自愈。
- 提供两种可持久模式（**模式名是历史标识，与当前在用的模型无关**）：
  - `Stable`：白名单更窄，仅保留 Claude 系
  - `Gemini37`：白名单 = Claude + Gemini 3.8 Flash (High)
  - 2026-11 起官方目录已下架 Gemini 3.8 与 Claude 4.6，这两套白名单的实际可用模型来自 `model-unlock/` 的放行项（Gemini 4 Hydrogen / Gemini 3 Flash）
- 两种模式都排除 Low、GPT 及未来未知模型，防止未知模型 ID 导致 IDE 前端死循环卡死。
- 发布者统一为 `zk-agent`，与插件完全匹配。
- 模型改写/动态映射已移入插件（v9.9.524+），本项目不再负责。

### 新模型放行（当前：Gemini 4 Hydrogen 两档 + Gemini 3 Flash）

- 在基础稳定层之上另有一层"新模型放行"：`MODELS` 表里列出的档位会出现在下拉中，启动不强选合成模型、IDE 不卡死。
- 当前放行 **Gemini 4 Hydrogen (Fast / High Effort)** 与 **Gemini 3 Flash (Fast)**；Claude 5.5 六档（2026-10）和 Gemini 3.8 三档（2026-11-30 官方下线）均已退出列表，不要再加回。
- 同一脚本还附带两处官方缺陷修复：合成项贴图 MIME 表（修 `Invalid Media`）、会话 `… → Export` 的 Blob 类型（修"点了没反应"）。
- 前端工具链在随仓库入库的 **`model-unlock/`**（补丁生成器、只读校验、官方 uid 快照与干净基线），一键入口 **`应用模型放行.ps1 -ForceKill`**（旧名 `放行Claude六档.ps1` 保留为自动转发）；后端改道在 zk 插件的 `/__agtarget` 选择旁路。
- 以后官方发布新模型通常只需改 `model-unlock/patch-workbench.mjs` 顶部一张映射表，后端零改动；完整步骤见 **`SOP-新模型放行.md`**。

### 子代理独立代码审查 MCP（Subagent Reviewer v2.0）

- 位于 **`tools/antigravity-subagent-mcp.js`**，专为反重力 IDE 打造的独立上下文代码审查与安全审计服务。
- **独立 API 驱动引擎**：告别外部 CLI 进程依赖，直接对接独立大模型 API 端点，支持深度推理链（`reasoning_content`）完整提取与格式化输出。
- **物理磁盘多文件装配**：原生支持 `files` 绝对路径数组，自动读取本地源码并注入带行号的代码上下文，告别手动复制代码的繁琐。
- **双代理互检架构**：主代理编写核心代码后，调用 `invoke_subagent` 在全新干净上下文进行独立代码审计，结论置顶前置，由主代理复查闭环后方可交付。
- **环境隔离脱敏**：敏感 API Key 与端点全量收口于 IDE 的 `mcp_config.json` 环境变量，实现源码级安全防泄漏。

## 项目导航

- **子代理审查引擎说明**：`tools/README.md`
- **新模型放行 SOP（当前 Gemini 4 / 未来模型）**：`SOP-新模型放行.md`
- **前端放行工具链**：`model-unlock/README.md`
- 重装到启动全流程（同一台机器覆盖重装）：`Antigravity重装到启动使用流程.md`
- **一条命令装完**（稳定层 + 模型放行 + 两处修复 + 验收）：`新环境一键装好.cmd`（实调 `Install-All.ps1`，支持 `-CheckEnv` / `-ForceKill` / `-SkipModelUnlock` / `-Launch`）
- **新电脑从零安装**（空机、无历史备份）：`新电脑从零安装.md`
- 基础稳定层使用说明：`README-稳定模式.md`
- 项目规则：`.agents/rules/README.md`
- 跨会话续接：`.agents/handoff.md`
- 历史取证笔记：`notes.md`

## 日常怎么用（装好之后只记这 5 条）

1. **启动**：点桌面 `Antigravity` 图标（已改写为 `Launch-StableHidden.vbs` → `StableBootstrap`）。**别直接双击 `D:\Antigravity\Antigravity.exe`**——那条路不走兼容层，会闪退或退回官方模型。
2. **选模型**：Agent 面板底部下拉，当前三档——`Gemini 4 Hydrogen (Fast)` 日常、`(High Effort)` 难题、`Gemini 3 Flash (Fast)` 便宜快。贴图/文件直接贴，不用再管 `Invalid Media`。
3. **导出对话**：`… → Export` 生成 `<会话标题>.md`，**无保存框、无提示**；文件落在 IDE 启动目录（实测 `D:\Desktop` 一带），按文件名搜最快。
4. **出问题 / 重装 IDE 都只有一条命令**：`.\新环境一键装好.cmd`（重装完先别启动 IDE；先 `-CheckEnv` 看环境）。旧名 `一键装好.cmd` 仍可用，会自动转发。它幂等，重复跑不会更坏；只想修「启动变慢/KnownTarget=false」用 `pwsh -File .\应用模型放行.ps1 -ProfileOnly`。
5. **别手改 `D:\Antigravity` 里的文件**：workbench/main.js 由脚本从基线重打，手改会被覆盖或触发校验失败。回滚用 `pwsh -File .\Antigravity稳定模式.ps1 -Mode Restore`（取 `backups\` 最新一份）。

- 以后加/换模型：改 `model-unlock\patch-workbench.mjs` 顶部 `MODELS` → 跑 `应用模型放行.ps1`，细节见 `SOP-新模型放行.md` 第三节；模型下线用 `model-health.json` 屏蔽。
- zk 插件升级：新版本目录丢进 `%USERPROFILE%\.antigravity\extensions\` 即可，`新环境一键装好.cmd` 自动取最高版并校验 `__agtarget` 旁路；旧目录留着无妨。
- IDE 自动更新/换大版本：7 个锚点会失配，脚本会拒绝写入（`ANCHOR CHECK FAILED`），需按 SOP 第四节重采基线。

## 获取项目

```powershell
git clone https://github.com/Huo-zai-feng-lang-li/antigravity-old-compat-manager.git
cd antigravity-old-compat-manager
```

---

## 🔗 反重力 IDE 配套项目与推荐生态

### ⚡ 核心基建（互相引用 · 必须一块使用）

> ⚠️ **核心强依赖说明**：本项目与 `Antigravity-Injection` 插件处于强绑定的孪生架构关系，**二者互相引用，必须同时运行才能获得完整功能**。本项目负责宿主环境兼容、防卡死修补与独立代码审查，运行时注入与模型改写由插件接管。

| 核心组件 | GitHub 仓库 | 定位 | 职责分工 |
| :--- | :--- | :--- | :--- |
| 🛡️ **antigravity-old-compat-manager**<br>*(当前仓库)* | [antigravity-old-compat-manager](https://github.com/Huo-zai-feng-lang-li/antigravity-old-compat-manager) | 宿主端 / 兼容层 & 审查引擎 | Bridge 修补部署、版本伪装 2.5.5、模型列表过滤防卡死、启动自愈、以及专属 API 驱动的子代理代码审查引擎 (Subagent MCP)。 |
| 💉 **Antigravity-Injection** | [Antigravity-Injection](https://github.com/Huo-zai-feng-lang-li/Antigravity-Injection) | 插件端 / 注入层 | 全局 System Prompt 注入、标题简体中文规范、动态模型改写映射、流式结束保险、High 思考强度提升。 |

### 🌟 推荐周边生态工具（按需选用）

| 周边工具 / 资源 | GitHub 链接 | 功能说明 |
| :--- | :--- | :--- |
| 🏛 **Antigravity 历史版本库** | [Antigravity-ide-history](https://github.com/Huo-zai-feng-lang-li/Antigravity-ide-history) | 收集 Antigravity IDE 历史版本（如 `Antigravity-1.20.6.exe`），方便版本回退与特定环境测试。 |
| ⚡ **Antigravity-Power-Pro** | [Antigravity-Power-Pro](https://github.com/Huo-zai-feng-lang-li/Antigravity-Power-Pro) | 支持自定义提示词增强、一键快速滚动、侧边栏自由调整大小等。 |
| 🤖 **Auto-Agent-AntiGravity** | [Auto-Agent-AntiGravity](https://github.com/Huo-zai-feng-lang-li/Auto-Agent-AntiGravity) | Agent 自动点击工具：支持自动点击接受（Auto-Accept）、自动点击重试（Auto-Retry），实现全自动协同。 |
| 🔌 **vscode-antigravity-cockpit** | [vscode-antigravity-cockpit](https://github.com/Huo-zai-feng-lang-li/vscode-antigravity-cockpit) | 插件版切号：配合桌面端实现无感换号与配额监控。 |
| 🧰 **cockpit-tools** | [cockpit-tools](https://github.com/Huo-zai-feng-lang-li/cockpit-tools) | 桌面端切号工具：无感切号桌面端配套组件，支持多账号多实例并行。 |
