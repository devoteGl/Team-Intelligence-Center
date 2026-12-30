---
schema: tic_capability.v1
id: collaboration-memory-maintainer
status: canonical
category: persistence
activation:
  when:
    - 用户明确要求提取、审查、提升、协调、审计或废弃协作记忆
  not_when:
    - 仅只读查阅当前任务相关的既有项目记忆
    - 普通任务或单次偏好没有长期复用价值
    - 需要扫描其他聊天、私密记录或未授权历史
side_effects: local-reversible
artifacts:
  default: none
  when_needed:
    - 本地候选、项目共享记忆或审计记录
requires: []
related:
  - project-adapter-maintainer
---

# Collaboration Memory Maintainer（协作记忆维护能力）

## 技能用途

以明确授权、可追溯证据和生命周期控制维护协作记忆。读取与写入的授权边界
遵守 [Workflow Core](../Workflow/core.md) §4.1；只读查阅不自动触发本能力。
不保存原始聊天、推理链、secret、PII 或与项目无关的个人信息。

## 模式

- `mode=extract`：从当前获准上下文提取 0～5 条候选，不写正式记忆。
- `mode=review`：核对证据、复用价值、作用域、敏感度和冲突。
- `mode=promote`：经明确授权后，将确认候选写入个人或项目事实源。
- `mode=reconcile`：处理重复、冲突、过期与作用域重叠。
- `mode=audit`：检查来源、使用记录、`review_after`、敏感度和所有者。
- `mode=deprecate`：标记失效原因与替代项，不静默删除审计事实。

## 候选结构

```yaml
id: ""
statement: ""
scope: personal | project | team
kind: preference | decision | convention | runbook | constraint
evidence: []
confidence: high | medium | low
sensitivity: public | internal | restricted
owner: ""
review_after: ""
conflicts_with: []
status: candidate | confirmed | deprecated
```

## 边界

- 写入个人偏好或未确认候选同样需要明确授权，获准后只写入 gitignored 本地目录；
  宿主规定写入路径与方式时优先遵守。
- 项目共享记忆必须有明确授权、项目关联证据和维护 owner。
- 作为正式事实复用时，只采用与当前任务直接相关、已确认、未过期且作用域允许
  的条目；其他条目按 core §4.1 仅作调查线索。
- 新证据与记忆冲突时先报告差异，以当前事实为准；有明确维护请求时才进入
  `mode=reconcile`，写回另行核对已有授权。旧记忆不能覆盖当前代码、CI、政策
  或用户决定，也不授予新的执行权限。
- 每条记忆可被追溯、纠正、导出和废弃；无期限、无 owner 的约定不自动晋升。

## 单页决策与验收活文档（`design-principles.md` / `project-goals.md`）

- 经明确授权在 `ai-harness/memory/` 维护 `design-principles.md`（优先项 > 明确放弃项）
  与 `project-goals.md`（整盘北极星、子系统合格线/度量/停止条件与跨系统红线）时，
  各自控制在约 1 页内，拒绝空泛口号与长篇散文。
- 初次定稿或重大修订后，建议用零历史上下文的干净子代理对 3～5 个真实项目决策场景
  执行盲测校准，消除歧义与和稀泥空间后再正式合入。
- 纠偏后若仓库内存在会误导后续 Agent 的过时原型或坏示例，在授权范围内同步删除或
  归档至带废弃说明的 `archive/` 目录。
