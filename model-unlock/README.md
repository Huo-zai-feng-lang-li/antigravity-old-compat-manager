# model-unlock・旧版 Antigravity 新模型放行工具链（正式、随仓库入库）

旧版 Antigravity（锁死 1.20.6，装在 `D:\Antigravity`）的语言服务器模型表是 2026-03 冻结的，

官方新模型（当前是 Gemini 4 Hydrogen、Gemini 3 Flash；历史上曾是 Claude 5.5 六档）在下拉里不存在。本目录是**前端放行的正式工具链**，

与 zk 插件后端改道（`Antigravity-Injection` 项目里的 `__agtarget` 旁路）配合，把新模型放行出来。

> 后端原理、唯一映射表、加模型完整步骤见仓库根目录 
>
> `SOP-新模型放行.md`
>
> （权威操作手册）。
> 历史一次性取证脚本仍留在 
>
> `evidence/`
>
> （已被 .gitignore 忽略，不入库）；本目录是入库的权威版本。

## 文件清单



| 文件                             | 作用                                                                                                               |
| ------------------------------ | ---------------------------------------------------------------------------------------------------------------- |
| `patch-workbench.mjs`          | 前端补丁生成器。从干净基线还原 workbench 后注入放行模型；7 锚点计数校验（6 处模型/路由注入 + 会话导出 1 处；贴图 MIME 随模型项字面量注入）、注入后 `node --check`、失败自动回滚。**当前 `MODELS` 为 Gemini 4 Hydrogen 两档 + Gemini 3 Flash（2026-11-24 起）**；空表时直接还原干净基线。**三处 concat 前都先按 label 剔除官方同名牌**（官方 Recommended 组会滚动下发同名模型，2026-11-13 修复"偶发下拉重复"）。以后加新模型只改它顶部的 `MODELS` 映射表（**必须先按《说明书》两验 uid 存在性 + 账号权限**） |
| `verify-workbench.mjs`         | 只读校验当前运行态 workbench：每个放行 uid 应出现 3 次（下拉 / 可见列表 /store），核对旁路与启动守卫，并断言 3 处同名去重守卫（`agDedup` 计数 = 3）。IDE 开着也能跑                                      |
| `list-official-uids.mjs`       | 从 `fetchAvailableModels.json` 列出官方全部 Claude/Gemini uid，加模型前用来取真实 uid                                             |
| `capture-official-catalog.mjs` | **新模型发布后取真实 uid 的护栏脚本**：临时让 zk 落盘官方 `fetchAvailableModels` 响应；`check`/`install`/`restore` 三态，自动备份 + 锚点自检 + `node --check` 失败回滚。详见《说明书-以后加新模型看这里.md》 |
| `decode-official-models.mjs`   | 辅助：从 zk 诊断日志 `_ea_diag.log` 的 `OFFICIAL-BODY-HEX` 解出模型目录（一般用 capture 即可，此为备用）|
| `说明书-以后加新模型看这里.md` | **下次官方发新模型（Gemini 3.9/4.x、Claude 5.6+）的傻瓜操作清单**：6 步流程 + 报错对照 + 锚点失配处理 + 信心边界 |
| `fetchAvailableModels.json`    | 官方 `fetchAvailableModels` 响应快照（2026-10-04），新模型 uid 的权威来源；加模型前先更新它                                                |
| `assets/prod-wb-pre-claude.js` | 干净 Gemini37 态 workbench 基线（约 23.8 MB），补丁的幂等还原源；**勿删**，删了无法还原 / 重打                                                |
| `assets/prod-main-pre-tpe.js`  | 干净 main.js 基线（约 8.4 MB，tPe 补丁前），仅手动回滚 main.js 时用。注意：**不入公开 git**（含 IDE 官方内置 OAuth client_id/secret），仅存本机/私有备份，换机需自行复制                                                            |

## 一键使用（日常）

关闭 Antigravity 后，在仓库根目录运行：



```
# -ForceKill：自动关闭 D:\Antigravity 的 Antigravity / language_server 后再打补丁
.\应用模型放行.ps1 -ForceKill
```

脚本会调用本目录的 `patch-workbench.mjs`，完成后双击桌面彩色 A（wscript 启动器）启动 IDE。

手动等价流程：



```
# 1) 彻底关 IDE（ag=0、ls=0）  2) 打补丁  3) 校验
node model-unlock/patch-workbench.mjs
node model-unlock/verify-workbench.mjs
# 当前 MODELS 为 3 项（Gemini 4 Hydrogen Fast/High Effort + Gemini 3 Flash）→ 期望每个 uid 各 3 次 + "ALL-MODELS OK (each uid x3, routes/echo/guard verified)"
# 若 MODELS 清空 → 期望 "MODELS 为空 → 已还原干净基线" + "CLEAN OK (无合成 uid / 无旁路残留，下拉仅官方原生)"
```

## 以后发布新模型（如 Gemini 3.9 Flash / 4.0 Pro、Claude 5.6）

> **完整傻瓜步骤、报错对照、锚点失配处理，一律看同目录《说明书-以后加新模型看这里.md》；下面只是速记。**



1. **取真实 uid**：`node model-unlock/capture-official-catalog.mjs check`→`install`，重启 IDE 抓到官方目录覆盖 `fetchAvailableModels.json`，`restore` 撤探针，再 `node model-unlock/list-official-uids.mjs` 列 uid（详见《说明书》）。
   **必须确认该 uid 出现在实时目录里 + 账号 tier 能访问**（看 `_agcap/_ag-models-loadcodeassist.json` 的 `currentTier.id` 与模型 `tagDescription`）——2026-10-18 事故就是因为跳过了这一步。

2. 编辑 `patch-workbench.mjs` 顶部 `MODELS`：加 / 改一行 `{ label, uid }`（uid 必须与官方逐字一致，注意 `medium` 不是 `med`）。

3. 关 IDE，跑 `.\应用模型放行.ps1 -ForceKill`，重启。

4. 下拉选新档发一句话，网络层确认 200 且 `modelVersion` = 该 uid（SOP 第三节）。

* 后端**通常零改动**：zk 旁路对任何非白名单 uid 都按 body.model 透传，新 uid 自动随网关路由。

## 注意



* IDE 安装路径写死 `D:\Antigravity`（patch/verify 顶部常量）；换盘符需同步修改。

* 本地旁路端口 `8937` 按 Windows 用户名 FNV 派生（当前 Administrator=8937）；换用户需改 `patch-workbench.mjs`

  里 `fetch("http://127.0.0.1:8937/__agtarget...")` 的端口。

* 打补丁前必须彻底关 IDE（含 language\_server），否则 workbench 文件被占用、写入不完整。

* **合成项要能贴图/传文件，`supportedMimeTypes` 不能是空 Map**：界面用 `JEo()` 逐条查 `get(mime) === true`，空表直接弹 `Invalid Media / Selected model does not support this media type`（发送前 `HYc()` 还会把媒体静默丢掉）。`patch-workbench.mjs` 现用 `MIME`（官方 Gemini 全系 51 项）统一注入，2026-12-01 修。

* **会话「… → Export」点了没反应是官方 bug，不是操作问题**：`w$c()` 造的是 `text/plain` Blob，而 `l4e()` 的类型白名单只认 `application/octet-stream` 和 image/video/audio/font，其余直接 `throw new Error("")`，错误被 catch 吞进 DevTools。`patch-workbench.mjs` 的 `export blob type` 补丁改成 octet-stream，导出即 `<会话标题>.md` 静默落到 IDE 进程的当前工作目录（无保存框无提示；2026-12-02 修）。

* **同名去重方向不能反**：官方 Recommended 组里已经会出现同名项（2026-11 时是 Claude 5.5 六档、Gemini 3.8 Medium/Low），但它们**没有 `__agUid`**，选中会被 `/__agtarget` 回退上报成默认档（当时是 `gemini-3.8-flash-high`，界面选 Claude、实际跑 3.8）。所以去重一律"留合成项、剔官方同名牌"，三处 concat 前都用 `LABELS` 过滤（`agDedup` 标记，`verify-workbench.mjs` 断言计数 = 3）。