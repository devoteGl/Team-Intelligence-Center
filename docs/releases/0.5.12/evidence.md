# 0.5.12 验证边界

## 验收依据

- [Antigravity 钩子测试](../../../tools/delivery-checks/antigravity.test.mjs)与[安装器测试](../../../tools/delivery-checks/install-antigravity.test.mjs)核对未接入项目静默返回、首轮注入、编辑后门禁拦截、用户取消放行、共享目标追踪以及保留其他命名钩子。
- [门禁测试](../../../tools/delivery-checks/gate.test.mjs)、[修复循环测试](../../../tools/delivery-checks/loop.test.mjs)与 [Codex 集成测试](../../../tools/delivery-checks/codex.test.mjs)核对相同输入下的偶发通过（flaky）被标记为 `unstable` 并阻止放行。
- [规则发现测试](../../../tools/test-rule-discovery.py)与[工程基线测试](../../../tools/test-engineering-baseline.py)核对 `resolve-rules.sh --explain` 输出与 `GEMINI.md` 规范候选发现及多 Agent 状态契约一致性。
- 完整包验证 `bash tools/validate-pack.sh`（86 项 `delivery-checks` 单测及全部 Python 回归套件）在非交互模式下通过；本机未安装 `pwsh`，PowerShell 运行态校验仅作部分覆盖并保留为长期验证项。
