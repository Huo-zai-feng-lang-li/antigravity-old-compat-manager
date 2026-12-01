# 旧版模型不回复 · 外壳模型目录修复

状态：已修复并装机验证（2026-11-26）

## 现象

旧 Antigravity（`D:\Antigravity`）发送任意消息无回复，`google.antigravity/Antigravity.log` 每次发送都报：

```
SendUserCascadeMessage (unknown): unknown model key MODEL_GOOGLE_GEMINI_2_5_PRO: model not found
```

## 根因

- 旧 LS 主对话固定用占位符外壳模型 `MODEL_GOOGLE_GEMINI_2_5_PRO`（`gemini-2.5-pro`）发请求，与前端下拉选择无关（失败时用户选的是 Gemini 3 Flash）。
- 官方 `fetchAvailableModels` 已下架 2.5 Pro，当天实测仅 14 个模型（见 `%TEMP%\ag-fetchmodels.json`）。
- zk 的全量目录注入只改写 `GetUserStatus`（前端下拉），未改写 LS 自己消费的 `fetchAvailableModels`，LS 注册表缺该模型 → 本地校验即拒，请求从未发出。

## 修复

新增 `plugins/zk-proxy-pro/vendor/bundled-origin/_ag-catalog-repair.cjs`：

- `buildShellEntry(models)` 以目录中真实存在的模型为模板深拷贝，生成 `gemini-2.5-pro` / `MODEL_GOOGLE_GEMINI_2_5_PRO` 外壳项（`recommended=false`、`remainingFraction=1`）。
- `ensureLegacyShellModels(parsed)` 仅在缺失时注入 1 条，幂等，不写 `agentModelSorts`（不影响下拉）。
- `repairAvailableModelsBody(bodyBuf, contentEncoding)` 按 gzip 魔数解压→注入→按原编码回压，异常返回 `null` 原样透传。

`source.js` 在 h2 上游响应钩子中接管 `fetchAvailableModels` 的 200 JSON 响应，重写 content-length / content-encoding（最多缓冲 8MB）；`_test` 导出三个函数。

版本 9.9.535 → 9.9.536，产物 `dist/zk-proxy-pro-9.9.536.vsix` 已安装。

## 验证

- 单测 7 例 + 四个测试文件 58 pass / 0 fail；`node --check` 通过；`antigravity-target-check ok`。
- 真实官方快照（82,761 B）跑补丁：gzip 19,885 → 18,640 B，`added=1`，模型数 14 → 15，`agentModelSorts` 未污染，外壳项字段完整。
- 装机后（扩展日志 `zk-proxy-pro v9.9.536 activate`）：16:44 会话起 LS 正常拉目录、用户发 "hi" 收到流式回复；`unknown model key` 错误最后出现时间为 16:29:34（536 生效前），此后无新增。

## 残留风险

- 官方目录若再删别的旧模型，同一套机制需按需扩展外壳清单。
- 已提交并推送：`e8185cc`（origin/main 同步，工作区 clean）；`package.json` 的 `npm test` 仍引用两个不存在的测试文件，需单独清理。
