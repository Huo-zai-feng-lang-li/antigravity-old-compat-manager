# Antigravity IDE 重装到启动使用流程

> 适用：IDE 版本 2.5.5，compat 管理器已含「证书绕过」+「自动接管图标」+「健康态跳过补丁」功能。
> **换新电脑（空机、没有旧环境和历史备份）请看 `新电脑从零安装.md`，本文只覆盖同机覆盖重装。**
> 本流程目标：重装后从 0 到能正常发消息对话。
> 启动性能：桌面双击到 IDE 窗口出现约 **3.7 秒**（2026-09-11 优化后，最初 20.8 秒）。首次重装后打补丁需几秒，后续启动健康态自动跳过。

---

## 一、重装前确认（必做）

确认以下文件都在 `D:\Desktop\脚本\` 里，缺了先找回来：

| 文件 | 作用 | 备注 |
|---|---|---|
| `version.dll` | 劫持走 dotsvpn 代理出墙 | 必须放在 IDE 安装根目录，与 Antigravity.exe 同级 |
| `config.json` | version.dll 的配置（代理 127.0.0.1:51081） | 与 version.dll 同目录 |
| `extension.js.可用LF版-20260910` | 应急备份 | extension.js 被改坏换行符时用它覆盖 |

两个项目路径（不要动）：
- 兼容管理器：`D:\Desktop\Super-File\AI-IDE\AI\反重力\antigravity-old-compat-manager`
- 注入项目：`D:\Desktop\Super-File\AI-IDE\AI\反重力\Antigravity-Injection`

---

## 二、重装步骤

### 第 1 步：安装 IDE

正常运行安装包，装到目标盘（例如 `D:\Antigravity`）。装完**先不要启动**。

### 第 2 步：放入 version.dll 和 config.json

把 `D:\Desktop\脚本\` 里的这两个文件复制到 IDE 安装根目录（和 `Antigravity.exe` 同一个文件夹）：

```
D:\Antigravity\
├── Antigravity.exe
├── version.dll        ← 复制到这里
├── config.json        ← 复制到这里
└── ...
```

> 重要：version.dll 只在进程启动的瞬间被加载，IDE 运行中再放进去无效。所以必须先放好再启动。

### 第 3 步：确认 dotsvpn 代理在运行

dotsvpn 必须监听 `127.0.0.1:51081`，否则 IDE 连不上 Google。
打开 dotsvpn 客户端，确认已连接。

### 第 4 步：跑一键安装稳定模式

进入兼容管理器目录，双击运行：

```
D:\Desktop\Super-File\AI-IDE\AI\反重力\antigravity-old-compat-manager\一键安装稳定模式.cmd
```

它会自动完成：
1. 检测 IDE 安装目录（自动回退，不用手动指定路径）
2. 给 IDE 打兼容补丁（兼容模式，首次重装后需几秒）
3. **自动把桌面和开始菜单的 Antigravity 图标改写成兼容启动**（原始图标自动备份到项目 `backups\shortcuts\` 下，可逆）
4. 启动 IDE

> 如果弹出 GUI 窗口，选「应用」即可。
> 补丁打完后，后续每次启动会自动检测文件哈希，已匹配当前版本则跳过补丁，1.2 秒内启动 IDE。只有重装/更新 IDE 后才会重新打补丁。

### 第 4.5 步：打「模型放行 + 缺陷修复」补丁（必做）

第 4 步只负责基础稳定层（启动器白名单 / 证书绕过 / 图标接管），**不含**模型放行，也不含下面两处官方缺陷修复；重装后 workbench 是全新官方文件，所以必须再跑一次：

```
pwsh -NoProfile -ExecutionPolicy Bypass -File .\应用模型放行.ps1 -ForceKill
```

**重装完（装完别启动）直接跑 `.\新环境一键装好.cmd` 即可，它等价于这一步 + 上一步的稳定层**：它把"稳定层 + 模型放行 + 两处修复 + profile 同步 + 验收"串成一条命令，还有 `-CheckEnv`（只体检）、`-SkipModelUnlock`（不放行）、`-Launch`（装完拉起 IDE）。

（旧名 `放行Claude六档.ps1` 仍可用，会自动转发；它早就不放行 Claude 了，别被文件名误导。）

脚本从 `model-unlock\assets\prod-wb-pre-claude.js` 还原后，一次注入 **7 个补丁锚点**（6 处模型/路由 + 1 处会话导出；贴图 MIME 表随模型项一起写入）：

| 类别 | 补丁 | 解决什么 |
|---|---|---|
| 模型放行（5 处） | 下拉 / 可见列表 / store / 回显 / 选择回调 | 让下拉出现 Gemini 4 Hydrogen 两档 + Gemini 3 Flash，并把真实 uid 经 zk 旁路改道 |
| 贴图 | `supportedMimeTypes` 注入官方 51 项 MIME | 合成项贴图不再弹 `Invalid Media / Selected model does not support this media type` |
| 导出 | `export blob type`（text/plain → application/octet-stream） | 会话面板「… → Export」不再静默失败 |

期望输出：7 个 `<name> anchor count = 1` → `SYNTAX OK` → `product.json checksum synced`。

### 第 5 步：启动使用

直接点**桌面的 Antigravity 图标**（已被自动改写成兼容启动），或点开始菜单里的 Antigravity。

> 不要直接双击 `D:\Antigravity\Antigravity.exe`——直连 exe 不带证书绕过，会导致扩展宿主崩溃、点发送闪一下回弹。

### 第 6 步：验证

在对话框发一条消息，确认模型能正常出字。

再补两项实测（`node model-unlock\verify-workbench.mjs` 输出 `ALL-MODELS OK` 只证明注入在，不证明行为对）：

1. **贴图**：选中合成档（如 Gemini 4 Hydrogen (High Effort)）→ 贴一张 PNG → 不应再出现 `Invalid Media` 红条。
2. **导出**：会话面板右上 `…` → Export → 生成 `<会话标题>.md`。该功能**没有保存框、也没有成功提示**，文件出现即成功。落点不是系统「下载」文件夹，而是 **IDE 进程的当前工作目录**（从桌面图标启动时通常就在启动目录，本项目实测出现在 `D:\Desktop`、`D:\Desktop\脚本\uu`）；找不到就按文件名全盘搜一下。

---

## 三、启动后会看到的正常现象

- **启动时间**：桌面双击到 IDE 窗口出现约 3.7 秒（健康态跳过补丁）。首次重装后启动需几秒（打补丁），后续自动加速。
- **启动瞬间可能黑一下/崩一次**：这是旧版 version.dll 与 2.5.5 网络进程的已知兼容问题，Electron 会自动重启恢复，**不影响使用**。
- 任务管理器里 Antigravity 进程约 20 个，其中大部分加载了 version.dll。
- 本地语言服务器证书已于 2026-09-05 过期，启动器已自动双覆盖绕过（`NODE_TLS_REJECT_UNAUTHORIZED=0` + `--ignore-certificate-errors`），无需手动处理。

---

## 四、常见问题排查

### Q1：点发送，输入框闪一下回弹，消息发不出去

**99% 是没走兼容快捷方式。** 检查桌面图标：
- 右键桌面 Antigravity 图标 → 属性 → 目标
- 正常应为：`C:\Windows\System32\wscript.exe "D:\...\antigravity-old-compat-manager\Launch-StableHidden.vbs"`
- 如果目标是 `D:\Antigravity\Antigravity.exe`，说明图标没被接管，重新跑一次「一键安装稳定模式」即可自动接管。

### Q2：模型一直转圈不响应

按顺序检查：
1. dotsvpn 是否连接、`127.0.0.1:51081` 是否在监听
2. version.dll 和 config.json 是否在 IDE 安装根目录（不是子目录）
3. 任务管理器 → Antigravity 进程 → 详细信息/模块，确认加载了 version.dll
4. 如果是放 DLL 之前启动的 IDE，完全关闭后重启（DLL 只在启动时加载）

### Q2.5：新会话首次发送不响应（消息已发出但模型不回）

> 2026-10 首次复现于 Gemini 3.8；3.8 已于 2026-11-30 下线，本节保留作同类问题的排查参考（3.8 相关字样请替换成你当前在用的档位）。

**现象**：新建对话后选 Gemini 3.8 Flash（High）发消息，消息能提交、界面不弹错，但模型一直不回字。此时**换成 Claude 等非 Gemini 模型发送一句**，能正常回；再切换回 Gemini 3.8，也恢复正常可用。

**这不是兼容层/代理/LS 挂了**，是 IDE 前端的已知缺陷：新会话首次发送时，cascade 配置里的 `planModel` / `requestedModel` 为空，语言服务器拿不到模型 ID 直接拒绝。日志特征（`%APPDATA%\Antigravity\logs\<最新目录>\window1\exthost\google.antigravity\Antigravity.log`）：

```
SendUserCascadeMessage (unknown): neither PlanModel nor RequestedModel specified. You must specify a valid model.
```

**处理**：切一次模型再切回来即可（切换动作会强制前端重新解析并回写模型配置）。想彻底摆脱，按顺序试：

1. 命令面板（`Ctrl+Shift+P`）→ `Antigravity: Reset onboarding` → 重新走一遍设置/登录；
2. **新建对话**再发（不要续用旧会话，旧会话缓存里模型配置是空的）；
3. 仍然复现：命令面板 → `Manage MCP Servers` → 全部禁用 → 重启 IDE → 新建对话测试；
4. 如果开着全局 VPN/代理，临时切直连对照一次（该缺陷在代理环境下更容易触发）。

> 该报错是**瞬态**的，同一会话里只出现一次，切模型后不再复现，不影响后续使用。
> 2026-10-22 实际案例：本机 1.107.0（伪装 2.5.5）干净基线，新会话首次发 3.8 无响应，切 Claude 后正常，切回 3.8 也恢复。

### Q3：补丁报错「请先关闭 Antigravity 和语言服务器」

IDE 正在运行时不能打补丁。完全关闭所有 Antigravity 进程后再跑一键安装。
（图标接管不受影响，即使补丁被拦，桌面图标也已经自动改好了。）

### Q4：extension.js 被改坏换行符（历史问题）

如果出现 `xoe depends on UNKNOWN service agentSessions` 或聊天功能异常，用备份覆盖：
```
复制 D:\Desktop\脚本\extension.js.可用LF版-20260910
到   D:\Antigravity\resources\app\extensions\antigravity\dist\extension.js
```
（compat 项目已加四层防护防止换行符再被改坏，正常不会遇到。）

### Q5：想还原成原始直连图标

兼容管理器项目下 `backups\shortcuts\<时间戳>\` 里有原始图标备份，复制回桌面/开始菜单覆盖即可。

### Q6：只有某个项目提示 `Authentication Required / Please sign in.`（其他项目正常）

**这是项目级配置冲突，不是 IDE 坏了，也不是证书问题。** 排查顺序：

1. 确认该项目的 `.vscode/settings.json` 里**没有** `"codeiumDev.useOneLS": true` 这一行。
   - 该配置让 Codeium 系列扩展抢占单一语言服务器，与 Antigravity 自己的 LS 冲突，导致**只有这个项目**的认证链路断开（切到别的项目却正常）。
   - 修复：完全关闭 Antigravity → 打开出问题项目的 `.vscode/settings.json` → 删掉这行 → 重新打开项目。
2. 如果删了还是不行，用二分法定位：把 `.vscode/settings.json` 临时清空为 `{}` 重启，若恢复则是配置项问题；再逐项加回，复现的那一行就是元凶。

> 2026-10-14 实际案例：`security-management-platform` 项目因 `"codeiumDev.useOneLS": true` 登录不上，其他项目均正常；删掉该行后立即恢复。

### Q7：所有项目全局登录不上，日志报 `certificate has expired`

说明**没走兼容启动器**，证书绕过未生效。排查：

1. 看 `%APPDATA%\Antigravity\logs\<最新目录>\window1\renderer.log`，是否有 `[Auth] Error identifying user ConnectError: [internal] certificate has expired`。
2. 任务管理器 → Antigravity 主进程 → 命令行，**必须**含 `--remote-debugging-port=9000 --ignore-certificate-errors`；若只有 `--reuse-window` 说明被旧实例复用（旧实例无证书绕过）。
3. 修复：彻底关闭所有 Antigravity + `language_server_windows_x64`（任务管理器确认无残留），再双击**桌面兼容图标**启动。切勿直接双击 `D:\Antigravity\Antigravity.exe`。

### Q8：重装 IDE 后，贴图和「… → Export」是不是又坏了？

分开看，两件事的成因不一样：

| 现象 | 重装后 | 原因 |
|---|---|---|
| 合成档贴图弹 `Invalid Media` | 默认不出现（因为压根没有合成档可选）；重新放行后也不会复发 | `patch-workbench.mjs` 现在给合成项注入官方 51 项 MIME 表 |
| 点 Export 无反应、无文件 | **一定会坏，直到跑过第 4.5 步** | 官方原版 bug：导出用 `text/plain` Blob，被 `l4e()` 的类型白名单拒绝并 `throw new Error("")`，外层 catch 只写 DevTools |

判断补丁在不在：

```
node model-unlock\verify-workbench.mjs     # 期望 ALL-MODELS OK
```

再实测两项最稳：合成档贴一张 PNG（不弹红条）；会话 `… → Export`（出现 `<会话标题>.md` 即成功；无保存框无提示，落点是 IDE 进程工作目录，不在「下载」文件夹）。

> 若 verify 报 `MISMATCH` 或锚点失配：说明 workbench 被 IDE 更新/重装覆盖，或换了不同版本安装包（基线只对应伪装 2.5.5 那套），按第 4.5 步重跑，仍失败则见 SOP 第四节。

---

## 五、关键路径速查

| 项目 | 路径 |
|---|---|
| IDE 安装目录 | `D:\Antigravity\`（示例，按实际安装盘） |
| 脚本/备份目录 | `D:\Desktop\脚本\` |
| 兼容管理器 | `D:\Desktop\Super-File\AI-IDE\AI\反重力\antigravity-old-compat-manager\` |
| 注入项目 | `D:\Desktop\Super-File\AI-IDE\AI\反重力\Antigravity-Injection\` |
| 新模型放行工具链 | `...\antigravity-old-compat-manager\model-unlock\`（补丁/校验/干净基线） |
| 新模型放行 SOP | `...\antigravity-old-compat-manager\SOP-新模型放行.md` |
| IDE 日志 | `%APPDATA%\Antigravity\logs\` |
| 崩溃 dump | `%APPDATA%\Antigravity\Crashpad\reports\` |
| 扩展目录 | `C:\Users\Administrator\.antigravity\extensions\` |
| dotsvpn 代理 | `127.0.0.1:51081` |

---

## 六、模型放行叠加层（当前 = Gemini 4 Hydrogen 两档 + Gemini 3 Flash）

一到五节让 IDE 能稳定启动并发消息（基础稳定层）。第 4.5 步打的就是这一层，内容随 `model-unlock\patch-workbench.mjs` 顶部的 `MODELS` 表变化，当前三项：

| 下拉显示名 | uid |
|---|---|
| Gemini 4 Hydrogen (Fast) | `gemini-4-hydrogen-sonar` |
| Gemini 4 Hydrogen (High Effort) | `gemini-4-hydrogen-sonar-high` |
| Gemini 3 Flash (Fast) | `gemini-3-flash` |

同一脚本还附带两处官方缺陷修复（贴图 MIME 表、会话 Export 的 Blob 类型），所以**重装后即使只要官方模型，也建议跑一次**，否则 Export 一直是坏的。

- IDE 自动更新/重装覆盖 workbench 后，重跑该脚本即可恢复（脚本幂等，可重复运行；`StableBootstrap` 检测到 `_agGemini37` + `__agUid` 双标记时不会再覆盖它）。
- 以后发布新模型（Gemini 新版、Claude 新版）：改 `MODELS` 一行后重跑；原理与步骤见 `SOP-新模型放行.md`、`model-unlock/README.md`。
- **版本前提**：补丁基线 `model-unlock\assets\prod-wb-pre-claude.js` 是这套安装包（伪装 2.5.5 / 真实 1.20.6）的 Gemini37 态快照。换**不同版本**安装包重装时锚点会失配——脚本打印 `ANCHOR CHECK FAILED — 不写入` 并退出，不会写坏文件；此时要么换回同版本安装包，要么按 SOP 第四节重新采基线/重定位锚点。

## 七、一句话总结

> 装 IDE → 把 version.dll + config.json 复制到 IDE 根目录 → 跑「一键安装稳定模式」（自动打补丁+自动接管图标）→ **再跑一次 `应用模型放行.ps1 -ForceKill`（模型放行 + 贴图/导出两处修复）** → 点桌面图标用。
