# 0.5.13 验证边界

## 验收依据

- [Antigravity 钩子测试](../../../tools/delivery-checks/antigravity.test.mjs)新增用例验证新建检查在 `127` 启动失败后不残留死锁回执，且 `Stop` 阻断原因明确列出过期（stale）与失败（failed）的具体检查名。
- [Codex 集成测试](../../../tools/delivery-checks/codex.test.mjs)既有防绕过用例（如 `a passing check cannot replace a failed check with another name`）继续全绿，确认真实业务测试失败仍无法被改名绕过。
- 完整包验证 `bash tools/validate-pack.sh`（87 项 `delivery-checks` 单测及全部 Python 回归套件）在非交互模式下通过；本机未安装 `pwsh`，PowerShell 运行态校验仅作部分覆盖并保留为长期验证项。
