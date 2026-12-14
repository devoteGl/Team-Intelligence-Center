---
schema: tic_capability.v1
id: contract-handoff
status: canonical
category: coordination
activation:
  when:
    - 共享契约跨越实现边界，且存在两个或更多独立消费者或实现者
    - 契约变更需要兼容性、版本或迁移决策
  not_when:
    - 单个内部实现可以在同一变更中原子完成
    - 只出现 API、字段、类型、枚举或权限等关键词但没有协调边界
side_effects: local-reversible
artifacts:
  default: none
  when_needed:
    - 独立消费者需要冻结、版本化或异步交接的契约
requires: []
related:
  - shared-domain-arbiter
  - e2e-verification
---
# Contract Handoff（共享契约交接能力）

## 技能用途

只有共享契约跨越实现边界，并需要独立消费者据此工作时，才冻结可验证的
语义。它不限于前后端，也适用于事件、Schema、CLI、SDK、配置和文件格式。

## 方法

1. 标出契约 owner、消费者、版本边界和事实源。
2. 定义输入、输出、约束、错误语义、权限、兼容性与废弃策略。
3. 写清未决问题；存在实质选择时由有权决策者确认。
4. 提供消费者可运行的示例、fixture、schema 或 contract test。
5. 变更后以真实实现和验证证据核对契约，避免文档漂移。
6. 按 [Workflow Core](../Workflow/core.md) §3.3 记录消费者读回的 SHA、ACK 范围、
   依赖缺口及集成证据。区分语义确认和运行接口交付，有效 ACK 不重复等待。
7. 对每个适用消费者分别核对当前版本的实际请求、响应与最终效果。任一项缺失时按
   [自动检查与修复](../Workflow/quality-loop.md)继续，不能把单端通过升级为整体通过。
   在机器验收中每个消费者分配独立检查 ID，绑定其契约版本和构建输入。

## 最小契约卡

```yaml
contract: ""
owner: ""
consumers: []
source_of_truth: ""
versioning: ""
behavior: []
errors: []
compatibility: []
verification: []
open_decisions: []
delivery_refs: []
consumer_ack: []
integration_evidence: []
remaining_dependencies: []
```

- 默认在当前任务上下文中表达；异步消费者存在时再落盘。
- 单个内部实现、同一 owner 的顺序修改或可原子提交的重命名不需要本能力。
- 契约冻结不等于禁止变更；后续变更要显式说明消费者影响和迁移路径。
