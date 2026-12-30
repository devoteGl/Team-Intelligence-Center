# 0.5.15 验证边界

## 验收依据

- [工作流完整性测试](../../../tools/test-workflow-integrity.py)核对 `Workflow/core.md` §4.1/§4.2、`Skills/collaboration-memory-maintainer.md`、`templates/ai-harness/memory/` 模板及链接锚点完整性。
- 完整包验证 `bash tools/validate-pack.sh`（含 `bootstrap-project.sh` 生成并保留 `design-principles.md` / `project-goals.md`、全部 `delivery-checks` 单测及 Python 回归套件）在非交互模式下通过；本机未安装 `pwsh`，PowerShell 运行态校验仅作部分覆盖并保留为长期验证项。
