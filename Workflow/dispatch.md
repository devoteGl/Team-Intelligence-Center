# TIC Dispatch

本文件是 Agent 的唯一入口。读完即可开始执行。深水区规则仅在触发时按需读取。

## 默认行为

直接调查、修改和验证。在任务授权范围内，只读、本地可逆、非破坏性操作
皆为自主执行。Agent 优先理解结果和边界，在授权范围内持续推进。

## 三取一任务路由

读到此处先选一条，然后执行。不确定时看影响范围：单文件→quick，单模块→standard，跨模块/跨仓→protected。

| 分支 | 条件 | 动作 |
|------|------|------|
| **quick** | 文本/样式修正、局部 Bug、已有测试覆盖 | 直接执行，不读深水区规则 |
| **standard** | 代码修改涉及模块内部逻辑、API 字段、配置 | 读 [core.md §1.2](core.md#12-编码前的项目上下文)，然后执行 |
| **protected** | 新产品缺少基线、生产/发布/Git 写操作、跨仓契约变更、不可逆操作 | 暂停，按下方"深水区触发条件"读对应章节 |

## 两个显式决策

Agent 每次任务只显式判断这两个维度。其余自动推导。

| 维度 | 默认值 | 何时改变 |
|------|--------|----------|
| `execution_authority` | `autonomous` | 不可逆删除、生产环境、Git 写操作、安全/资金边界、记忆写入 |
| `verification_scope` | `targeted` | standard 分支默认 `integration`；protected 分支取 `e2e`/`operational` |

- `planning_depth` 由分支决定（quick→inline, standard→brief, protected→living）
- `review_level` 由影响范围决定（共享接口→independent, 否则 self）
- `fact_persistence` 由消费者决定（有长期维护者→prd/openspec, 否则 task-context）

## Skill 速查

能力不自动级联，不扩大授权范围。仅在用户明确要求或深水区规则引用时调用。

| 能力 | 用途 | 文件 |
|------|------|------|
| `prd-author` | 新产品缺少目标/范围/验收时形成产品基线 | `Skills/prd-author.md` |
| `code-investigator` | 关键事实缺失阻塞决策时追踪现有行为 | `Skills/code-investigator.md` |
| `contract-handoff` | 跨仓接口变更需要消费者 ACK 时对齐共享契约 | `Skills/contract-handoff.md` |
| `e2e-verification` | 局部测试不足以证明关键旅程时补充端到端证据 | `Skills/e2e-verification.md` |
| `release-handoff` | 独立部署/运维消费者需要信息时交接 | `Skills/release-handoff.md` |
| `git-flow-operator` | 用户明确授权 Git 写操作时执行分支/提交/发布 | `Skills/git-flow-operator.md` |
| `collaboration-memory-maintainer` | 用户明确要求提取/更新经验时维护记忆 | `Skills/collaboration-memory-maintainer.md` |

其余能力在用户明确要求时调用；完整列表见 `Skills/` 目录。

## 深水区触发条件

以下情况命中时，读取 [core.md](core.md) 对应章节；否则不读。

- 新产品/重大旅程缺少基线 → core.md §1.1
- 首次接手项目/上下文缺失 → core.md §1.2
- 跨模块/跨仓设计决定 → core.md §1.3
- 涉及 TDD 的行为变更 → core.md §2.3.2
- 多 Agent 并行/交接 → core.md §3.2-3.3
- 需要创建文档产物 → 先读 [artifacts.md](artifacts.md) 摘要

## 交付

完成时说明：结果、范围、验证、剩余风险。不得用流程名称代替事实。