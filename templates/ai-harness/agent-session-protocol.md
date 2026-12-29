# Agent Session Protocol

本文件定义项目内跨任务、跨工具、长时异步或需要审计的多 agent 运行态约定。它是项目适配层，不替代 `Workflow/core.md`、`contract-handoff` 或 `shared-domain-arbiter`。

同一宿主任务内的原生 subagent（如 Codex、Antigravity、Claude Code）默认使用宿主线程、权限继承和主 Agent 汇总，不需要创建本协议文件。

## 何时启用

只在协作跨越当前宿主可可靠保存的原生线程边界，或明确需要审计时启用，并且必须满足：

- 子任务可独立验证。
- 按规则源 `Workflow/core.md` §3.2 划分功能结果，写清负责人、仓库、任务范围、可读域、可写域、禁止动作和证据要求。
- 多个独立消费者依赖的共享契约在相关实现并行前已对齐；不依赖该契约的工作可继续。
- 共享文件有明确写入 owner；出现实际 ownership 冲突时再仲裁。
- 主 Agent 负责最终收口，不把子 agent 输出直接当完成态。

同一任务内可由宿主线程可靠承载的工作保持轻量，不创建本协议 artifact。

## 目录约定

```text
.tic/agent-runs/
  INDEX.md
  CURRENT.md
  20260630-1405-任务短标题/
    README.md
    manifest.json
    decisions.md
    evidence/
    agents/
      01-中文角色-本次职责/
        inbox.md
        outbox.md
        status.json
```

命名规则：

- run 目录使用 `YYYYMMDD-HHMM-任务短标题`，短标题使用用户和业务都能理解的中文。
- agent 目录使用 `序号-中文角色-本次职责`。
- `run_id`、`agent_id`、`session_id` 写入 `manifest.json` 或 `status.json`，不要暴露成主要浏览入口。
- `session_id` 只做追踪，不做事实源；事实源是契约、决策、证据和 outbox。

## Inbox

每个 agent 的 `inbox.md` 必须包含：

- 任务 ID、基线 commit SHA、功能结果、任务目标与非目标。
- 验收标准。
- 仓库、可读文件域与可写文件域。
- 禁止动作。
- 存在共享依赖时的契约版本、文件 owner 与待决冲突。
- 预期输出 schema。
- 证据要求和停止条件。

## Outbox

每个 agent 的 `outbox.md` 必须包含：

- Summary：做了什么 / 没做什么。
- Evidence：命令、文件、截图、日志或只读调查依据。
- Changes：建议改动或已授权改动摘要。
- Risks：未测项、假设、冲突和剩余风险。
- Decision needed：需要主 Agent 或用户裁决的事项。
- Next action：建议下一步。

## Status

`status.json` 的状态只允许（与规则源 `Skills/agent-session-protocol.md` 保持一致）：

- `queued`
- `working`
- `needs-input`
- `blocked`
- `ready_for_review`
- `completed`
- `failed`
- `cancelled`

每次状态更新至少包含任务 ID、基线 commit SHA、当前结果、证据链接、剩余事项与是否需要外部决定。取消、超时或撤销授权时，须先确认旧执行者已停止占用写域（或改用隔离工作树），未确认停止前不得将同一写域转交给新执行者。

## 收敛规则

途中纠正、状态询问、取消和恢复按规则源 `Workflow/core.md` §2.1 处理，将变化
传达给受影响执行者；核对其状态后再整合，保留仍有效的产物和证据。

以下情况必须停止 fan-out，并由主 Agent 收敛：

- agent 对契约、业务事实或共享文件 ownership 给出冲突结论。
- 子 agent 请求越权动作或修改未授权文件域。
- 任务范围扩张到新的业务目标或受保护动作。
- 同一阻塞连续出现两次。
- 证据不足以支持继续并行。
- 用户要求暂停、改方向或单线执行。

收敛输出至少包含：当前 run、参与 agent、已采纳结论、未采纳原因、冲突点、下一步和剩余风险。
