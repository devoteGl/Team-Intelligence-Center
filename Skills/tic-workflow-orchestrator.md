---
schema: tic_capability.v1
id: tic-workflow-orchestrator
status: compatibility
category: planning
activation:
  when:
    - 用户明确要求 workflow 治理审计或复杂受保护操作的决策摘要
  not_when:
    - 普通任务可以在授权范围内直接调查、修改和验证
side_effects: none
artifacts:
  default: workflow-decision-summary
  when_needed:
    - 用户或审计方需要可引用的五维决策说明
requires: []
related:
  - task-decomposer
  - prd-author
  - prd-review-checklist
  - contract-handoff
  - e2e-verification
  - release-handoff
  - project-adapter-maintainer
---

# TIC Workflow Orchestrator（治理审计兼容入口）

## 技能用途

用户显式请求治理分析时，依据目标、实际证据和授权给出决定摘要。待审规则是
改造对象，不得用旧规则否定用户已确认的新方向。普通执行直接使用宿主能力。
运行边界见 `Workflow/core.md`，检查与修复见 [quality-loop](../Workflow/quality-loop.md)。

## 决定摘要

默认说明用户结果、现状证据、选定方案、自动执行范围、需要人的具体决定和验收。
新产品或重大业务变化需要说明 product_baseline: 来源、owner、已确认及尚缺的决定。
已确认决定直接复用；AI 准备技术与设计方案，普通修复不增加人工检查点。

旧五维字段可供兼容消费者引用，不强制逐项填表。PRD、SDD、TDD 和外部 Skill
是方法选择，不作为固定调用链；依赖事实不足时只限制相关部分，继续调查和原型。

## 自主执行

按已授权目标倒排验收、实现、取证和依赖。先运行能提前发现问题的检查，再连续推进就绪项。
在每个检查结果后选择修复、复验、继续或按具体原因挂起。复用已确认的决定，独立任务不随阻塞项暂停。
续接前读回所有结果未知的外部操作。使用已有计划和证据记录保持可恢复性。

## 能力选择与交付

以实际缺口选择现成工具和 Skill，比较优点、限制、接入成本与可验证增益。
`related` 仅供发现；多 Agent 服从宿主权限，角色数量不代表质量。
额外材料有明确消费者并复用主事实源。交付报告区分规则/安装检查、fixture 回放、
Agent 行为对照及真实业务结果；未执行的层级不写成通过。

进入多仓或临时工作树任务时按[任务登记](../docs/release-lifecycle.md)建立或续用归属记录。
明确交接点。独立可执行项继续，未收尾项按阻塞原因重新核验。
