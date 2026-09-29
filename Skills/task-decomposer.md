---
schema: tic_capability.v1
id: task-decomposer
status: canonical
category: planning
activation:
  when:
    - 用户要求拆解任务或实施计划
    - 工作包含多个相互依赖的交付单元，需要明确顺序或所有权
  not_when:
    - 单一、清晰、可直接完成并验证的局部任务
    - 仅因文件数量、预计耗时或技术栈复杂
side_effects: local-reversible
artifacts:
  default: none
  when_needed:
    - 多人、跨任务或异步执行需要持久计划
requires: []
related:
  - contract-handoff
  - shared-domain-arbiter
---

# Task Decomposer（任务拆解能力）

## 技能用途

把目标拆成可独立推进、可验证、边界清楚的工作单元。拆解围绕依赖和结果，
不预设角色流水线，也不自动调用其他能力。

## 拆解方法

1. 明确目标、不做什么、完成标准、验证方式和已有授权。
   从项目索引读取有效产品基线、架构、计划与最新决定；不要沿旧任务标题缩小总目标。
2. 新产品或重大用户旅程需要产品基线但尚未确认时，只拆调查、PRD、原型和
   可逆技术探针；不生成冻结 API、Schema、菜单、状态或领域模型的正式实现任务。
   基线有效后按 core §1.4 核对 SDD 就绪；缺失设计先拆调查/设计，受影响实现保持待办。
3. 按可独立验收的功能或调查结果切分，每个单元只设一个主要结果和一个
   可验证终点；前端、后端、数据与验证是该结果内部的实现范围。
4. 写清真实依赖和输入输出；并行条件、共享文件 ownership 和整合责任按
   [Workflow Core](../Workflow/core.md) §3.2 判断。
5. 标出仓库与文件写入边界、外部副作用、未知事实与需要用户决策的事项。
6. 根据新证据更新计划；途中纠正、状态询问和恢复按 core §2.1 续接已有工作。
7. 每个可自动验证的行为切片按 core §2.3.2 安排 Red、Green 和适用的 Refactor，
   关联已确认测试边界。执行目录按 [产物规则](../Workflow/artifacts.md) 选一个载体。

## 推荐输出

```yaml
goal: ""
work_items:
  - id: W1
    outcome: ""
    acceptance_refs: []
    design_refs: []
    implementation_refs: []
    test_refs: []
    scope: []
    write_boundary: []
    depends_on: []
    owner: "single accountable owner"
    verification: []
    evidence: []
    remaining_gaps: []
decisions_needed: []
integration_owner: ""
```

- `owner` 可以是人、Agent 或当前任务；不要求固定 PM、前端、后端、QA 角色。
- 计划默认留在当前任务上下文。只有明确消费者需要时才创建文件。
- 已有 AC/任务表时原位维护“需求—任务—实现—证据”，只将有匹配证据的验收项
  标记完成；样本或子任务通过不能关闭父目标。新决定替代旧结论时同步引用，
  重新打开受影响任务/验收项并说明失效证据，保留仍有效部分。
- 共享契约、并发 ownership 冲突、E2E 或发布交接是否需要专门方法，应分别
  根据各自激活条件判断。
