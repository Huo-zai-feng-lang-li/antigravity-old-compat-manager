# 计划：修复「打开 IDE 没有默认模型」

## 现象（2026-12-01 16:12）
- 打开 IDE 后输入框显示 `No Model Selected`，发消息弹 `Select Model to Send Message`。
- 用户判断为「没有获取到模型」。

## 取证
- `_ea_diag.log` 16:13:15 `#54 fetchAvailableModels` → 200；16:14:08 一次 `streamGenerateContent` → 200。链路通。
- 今天响应：`catalog=11`、`defaultAgentModelId=null`、`agentModelSorts` 只有一个 Recommended 组，组内仅 `claude-opus-5-5-disabled` / `claude-sonnet-5-5-disabled`（disabled=true）。
- 对照 `model-unlock/fetchAvailableModels.json`（10-04 快照）：`defaultAgentModelId=gemini-3.8-flash-high`，Recommended 组 10 项。
- 另：`gemini-4-hydrogen-sonar`、`gemini-3.8-flash-tiered` 无 `displayName`，下拉会出现空白行。

根因：官方收窄目录后不再下发默认模型，Recommended 组也只剩禁用占位项；旧客户端靠 `defaultAgentModelId` 初始化 `selectedModel`，拿不到就是空选择。

## 方案
在 zk 代理层改 `_ag-catalog-repair.cjs`（已有改写 fetchAvailableModels 的机制），新增 `ensureCatalogUsable`：
1. 缺 `displayName` 的已知 uid 补名（hydrogen → `Gemini 4 Hydrogen`；3.8 tiered → `Gemini 3.8 Flash (Tiered)`）。
2. `defaultAgentModelId` 缺失/为空/指向不存在或 disabled 的项时，补成 `gemini-4-hydrogen-sonar`（不存在则取首个可用项）。
3. Recommended 组缺失时建组；把 enabled + recommended 且不在下线名单的 uid 并进组（去重、不碰官方已有项）。
4. 幂等：无改动返回 0，`repairAvailableModelsBody` 据此决定是否透传。

## 边界
- 不改 workbench 前端补丁，不动 `MODELS`。
- 3.8 tiered 仍不进下拉（前端 agBlock 已按 label 屏蔽），也不设成默认。
- 任何解析失败仍返回 null，原样透传。

## 验证
1. `node --test test/model-catalog-repair.test.js`（新增 5 条用例）。
2. `node --check` 源文件与部署文件。
3. 备份后覆盖 `%USERPROFILE%\.antigravity\extensions\zk-agent.zk-proxy-pro-9.9.536\vendor\bundled-origin\_ag-catalog-repair.cjs`。
4. 重启 IDE，经 8937 抓 `fetchAvailableModels` 响应，确认 `defaultAgentModelId` 与 `displayName` 已注入。
5. 确认 LS 无 `unknown model key` 报错，GUI 输入框默认带模型（用户复验）。

## 执行结果（2026-12-01 17:00）
- 单测 `node --test test/model-catalog-repair.test.js`：**16/16 pass**；其余套件 48 + 3 全绿。
- 实弹校验：官方实时响应（11 models）喂给部署文件 → `defaultAgentModelId=gemini-4-hydrogen-sonar`，`Gemini 4 Hydrogen` / `Gemini 3.8 Flash (Tiered)` 补名成功，Recommended 组 9 项（氢在首位，无 `tab_*`），二次调用返回 null（幂等）。
- 部署：`%USERPROFILE%\.antigravity\extensions\zk-agent.zk-proxy-pro-9.9.536\...\_ag-catalog-repair.cjs`，hash `35772E5…` 与源一致；备份在 `backups/zk-536-before-default-model-20261201-165145/`。
- IDE 重启后 16:54:06 `fetchAvailableModels` 200，日志无 `unknown model` / 报错。
- 遗留：GUI 复验未完成（CU 截图超时）；修复前 16:49 一次 `streamGenerateContent` 400（142 字节）原因未定位。

## 第二轮（17:00-17:15）：客户端空列表兜底
- 复验发现 zk 注入的 `defaultAgentModelId` 不被旧 LS 消费，GUI 仍 `No Model Selected`。
- 反编译 `dut`：`E` 的合成项被 `clientModelConfigs.length>0` 守卫挡住；官方配置为空时 `E=[]`，下拉空、无默认档。
- 改 `patch-workbench.mjs`：dutE / vKc 无条件 concat；自动选中加 `__agAutoPicked` 只跑一次；verify 断言同步。
- 实测：CDP 打开 Agent 面板 → 默认 `Gemini 4 Hydrogen (Fast)`，下拉 3 项，对话正常回复。**闭环**。
