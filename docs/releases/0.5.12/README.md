# TIC 0.5.12

上一正式版本为 [0.5.11](../0.5.11/README.md)。

## Antigravity 钩子适配与偶发通过拦截

将回合验收逻辑收敛到共享内核 `tools/delivery-checks/turn-delivery.mjs`，
新增 [Antigravity 回合验收](../../../tools/delivery-checks/README.md#antigravity-回合验收可选薄适配)
与独立安装器 `install-antigravity.mjs`（管理 `~/.gemini/config/hooks.json` 中的 `tic-delivery` 命名项，
仅在 `PreInvocation` 首轮注入、在 `Stop` 为 `NO_TOOL_CALL` 时核验，不阻塞用户取消、错误或上限）。

验收门禁与修复循环新增偶发通过（flaky）拦截：同一输入摘要下先失败后未做实质改动即通过的检查标记为
`unstable` 并路由至 `diagnose`，不再直接放行。

同时 `tools/resolve-rules.sh` 增加只读 `--explain` 诊断模式，工程基线与安装模板支持 `GEMINI.md`，
并统一 `Skills/agent-session-protocol.md` 与项目模板的状态枚举和写域释放要求。

[使用说明](../../../USAGE.md#7-可选-codex-全局-loader) · [验证边界](evidence.md)
