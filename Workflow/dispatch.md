# TIC Dispatch

本文件是 Agent 的唯一入口。读完即可开始执行。深水区规则仅在触发时按需读取。

## 默认行为

普通任务直接调查、修改和验证。先明确结果、边界和验收条件，复用当前项目的约定与命令。
每个仓库独立核对适用的 `AGENTS.md` 和 adapter。共用规则源不代表共用项目事实。
保留用户已有改动。只暂停缺少决定或授权的具体动作，其他工作继续。

**每个任务都按结果收尾**。先确定用户要求的终点、需保留的能力、受影响消费者和独立验收依据。
修改后用项目原生检查验证最终版本。缺陷自动修复，漏验或证据过期自动补验，环境问题先排障。
重复失败换方法，按[检查与修复](quality-loop.md)处理预算、未决项与恢复。复验通过后继续已授权
的下一步。简单任务在当前上下文完成，不要求额外建档或安装工具。

**实际发版、上线、热修或续发**（包括 AI 自行执行）先读 [发布流程](release.md)，
先按项目和环境确认发布入口，核对测试映射、制品、运行配置和能力基线。按已授权范围自动完成远端刷新、合入、Tag、部署验证和回灌。普通进度无需逐步确认。
只推分支、只打 Tag 或准备交接材料时不扩展为上线。

## 三取一任务路由

先按动作与影响选路。受保护动作优先，单文件热修上线也走 protected。

| 分支 | 条件 | 动作 |
|------|------|------|
| **quick** | 自足文本、小范围样式或边界清楚的局部修复 | 直接执行并针对性复验，仍适用下方行为变更和界面检查 |
| **standard** | 代码修改涉及模块内部逻辑、API 字段、配置 | 读 [core.md §1.2](core.md#12-编码前的项目上下文)，然后执行 |
| **protected** | 新产品缺少基线、生产/发布/Git 写操作、跨仓契约变更、不可逆操作 | 先按下方条件核对产品决定或已有授权 |

## 两个显式决策

优先判断授权与验证。分支给出默认值，执行权限按具体动作判断，验证强度按待证明的结果选择。

| 维度 | 默认值 | 何时改变 |
|------|--------|----------|
| `execution_authority` | `autonomous` | 不可逆删除、生产环境、Git 写操作、安全/资金边界、记忆写入 |
| `verification_scope` | `targeted` | 跨模块用 `integration`，关键旅程用 `e2e`，部署与恢复用 `operational`。仅推分支或 Tag 核对远端结果 |

- `planning_depth` 视连续性选择，局部任务内联，长任务保留可恢复的进度
- `review_level` 由影响范围决定（共享接口→independent, 否则 self）
- `fact_persistence` 由消费者决定（有长期维护者→prd/openspec, 否则 task-context）

## Skill 速查

能力不自动级联，不扩大授权范围。先排除 `activation.not_when`，按明确请求或适用事实选择。

| 能力 | 用途 | 文件 |
|------|------|------|
| `prd-author` | 新产品缺少目标/范围/验收时形成产品基线 | `Skills/prd-author.md` |
| `code-investigator` | 关键事实缺失阻塞决策时追踪现有行为 | `Skills/code-investigator.md` |
| `contract-handoff` | 跨仓接口变更需要消费者 ACK 时对齐共享契约 | `Skills/contract-handoff.md` |
| `e2e-verification` | 局部测试不足以证明关键旅程时补充端到端证据 | `Skills/e2e-verification.md` |
| `release-handoff` | 实际发布的验证与回执，或有独立消费者的交接 | `Skills/release-handoff.md` |
| `delivery-walkthrough` | 有明确的异步走查需求 | `Skills/delivery-walkthrough.md` |
| `post-dev-prd-sync` | 维护者需要同步已批准且已交付的行为 | `Skills/post-dev-prd-sync.md` |
| `git-flow-operator` | 用户明确授权 Git 写操作时执行分支/提交/发布 | `Skills/git-flow-operator.md` |
| `collaboration-memory-maintainer` | 用户明确要求提取/更新经验时维护记忆 | `Skills/collaboration-memory-maintainer.md` |

其余能力按明确请求或实际缺口从 `Skills/` 选择，见 Core §3。

## 深水区触发条件

以下情况命中时，读取 [core.md](core.md) 对应章节；否则不读。

- 新产品/重大旅程缺少基线 → core.md §1.1
- 编码前按项目索引核对相关架构与验证入口，首次接手或上下文缺失 → core.md §1.2
- 跨模块/跨仓设计决定 → core.md §1.3
- 可测试的行为变更 → core.md §1.4、§2.3.2
- 新增或实质改变界面、交互和旅程 → core.md §1.5。局部修补复用现有设计，按影响检查刷新、重返与失败恢复
- 长任务续接、途中纠正与验收追踪 → core.md §2.1
- 受保护动作先检查并复用已有授权 → core.md §2.2。Git 写操作另查项目约定、
  [Git 规则](../Global-Rules/git-rules.md) 和 [操作要求](../Skills/git-flow-operator.md)
- UI 改动在环境可运行时核对真实界面、交互、控制台和网络请求。运行证据与业务样本 → core.md §2.3–2.3.1
- 外部方法或 Skill 指令冲突 → core.md §3–3.1
- 多 Agent 并行/交接 → core.md §3.2-3.3
- 跨仓、跨端或异步接手 → core.md §3.3，逐消费者验证接入与实际结果
- 项目记忆的读取与授权写入 → core.md §4.1
- 需要创建文档产物 → 先读 [artifacts.md](artifacts.md) 摘要

## 交付

提交结论前逐项对照终点、消费者和有效证据，自审完整 diff，事实源有变化时按 core.md §4.2 同步。以当前证据说明结果、范围、
验证与剩余风险。样本通过不代表全部验收通过。
