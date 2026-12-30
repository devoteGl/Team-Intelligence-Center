# TIC 0.5.15

上一正式版本为 [0.5.14](../0.5.14/README.md)。

## 项目决策原则、验收门槛活文档与 Left Shift 坏样本清理

在 [Workflow Core §4.1](../../../Workflow/core.md#41-记忆读取与维护)、[§4.2](../../../Workflow/core.md#42-项目事实与决定同步)、[协作记忆维护能力](../../../Skills/collaboration-memory-maintainer.md) 与 `templates/ai-harness/memory/` 中新增项目级决策与验收层规范：

- **两份单页活文档模板**：新增保留式模板 `ai-harness/memory/design-principles.md`（优先项 > 明确放弃项）与 `ai-harness/memory/project-goals.md`（整盘北极星、子系统合格线/度量/停止条件与跨系统一票否决红线），并接入 `bootstrap-project.sh` / `bootstrap-project.ps1`、`manifest.json` 与 `validate-pack.sh`。
- **只读决策对齐与盲测校准**：明确在方案取舍、停调判定与发版把关前，若项目维护上述两份文件则只读核对；经明确授权起草或修订时保持 ≤1 页篇幅，并建议以零历史上下文的干净子代理对真实取舍场景执行盲测校准。
- **Left Shift 同步清理坏样本**：纠偏或替换过时设计/原型时，不只补充规则约束，同步删除或移入带废弃声明与替代基线说明的 `archive/` 目录，防止后续 Agent 照抄坏样本。

[使用说明](../../../USAGE.md#7-可选-codex-全局-loader) · [验证边界](evidence.md)
