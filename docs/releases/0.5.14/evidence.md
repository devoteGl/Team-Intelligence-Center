# 0.5.14 验证边界

## 验收依据

- [设计就绪测试](../../../tools/test-design-readiness.py)核对 `Workflow/core.md` §1.5 与 `Design/design-methods.md` 均声明增量出图前须核对真实目标前端实现（含跨仓端）与既有设计工具画板、并优先使用已接入的设计工具 MCP。
- 完整包验证 `bash tools/validate-pack.sh`（含 87 项 `delivery-checks` 单测及全部 Python 回归套件）在非交互模式下通过；本机未安装 `pwsh`，PowerShell 运行态校验仅作部分覆盖并保留为长期验证项。
