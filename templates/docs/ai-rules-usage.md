# AI 规则使用说明

本项目以轻量方式接入 Team-Intelligence-Center。

将本项目特有的业务约束和必跑回归写在 `AGENTS.md` 的 TIC 自动维护区块之外，
局部约定放在适用的子目录。命令、模块地图和环境由本项目的 adapter 维护。
通用工作流程从解析出的规则源 `Workflow/dispatch.md` 开始。

## 已安装内容

- `AGENTS.md`：项目级协作入口。
- `.tic-rules.lock`：规则版本和项目相对来源。
- `.tic-rules.local`：gitignored 的个人本机规则源。
- `.cursorrules`、`.windsurfrules`、`.rules/team-intelligence-center.md`：
  其他 AI 工具的项目入口。
- `ai-harness/project-adapter.md`：项目命令、拓扑、归属和治理事实；普通安装与升级不会覆盖。
- `ai-harness/memory/`：经确认的项目事实、决策、runbook 和协作约定；
  普通安装与升级逐文件保留。

## 如何描述任务

编码前 AI 会按规则源 `Workflow/core.md` §1.2 读取项目上下文索引和相关架构，
核对本次功能位置、既有实现、复用能力、边界与上下游；索引缺失或过期时先补足
相关结构事实。§1.3 要求实现前说明代码落点和兼容影响，已有可靠上下文可复用。

直接告诉 AI：

- 想得到什么结果；
- 哪些范围不能碰；
- 怎样算完成；
- 用什么证据证明；
- 哪些动作可以自主执行。

信息能够从项目中确认时，AI 会先调查。低影响、可回滚的细节可以采用合理
假设并在交付时说明。只有无法消解的产品方向分歧或尚无有效授权的受保护动作
需要询问；授权复用与再次询问条件见规则源 `Workflow/core.md` §2.2。

## 五个独立判断

规划、授权、验证、Review 和持久化分别判断：

| 维度 | 选择 |
| --- | --- |
| 规划 | 内联判断 / 简短计划 / Living ExecPlan |
| 授权 | 自主执行 / 受保护动作检查已有授权 |
| 验证 | 针对性 / 集成 / E2E / 运行态 |
| Review | diff 自审 / 独立 Review / 用户决策 |
| 持久化 | 当前任务 / OpenSpec / PRD / Runbook / Release / 本地候选 |

大型本地重构可以使用 Living ExecPlan 但继续自主执行；很小的生产写入可以
不写长计划但仍需明确授权。文件数、技术关键词和测试需求不能替代分别判断。

长任务用用户可见计划保留目标、修正、证据和剩余工作。询问进度后继续原任务，
明确取消或替换目标时停止对应旧工作；续接规则见 `Workflow/core.md` §2.1。
获准的多 Agent 协作按可独立验收的功能分工，主 Agent 负责整合，条件见 §3.2。

## Capability

研发围绕用户结果、候选实现、验收证据和修复循环；PRD、SDD、TDD 是可复用方法，
条件见 `Workflow/core.md` §1.4 和 §2.3.2。五个判断视角按需使用，不要求每次填表。
人机分工、逐环节检查、修复与停止见 `Workflow/quality-loop.md`；工具和 Skill 的
优缺点及选择理由见 `Design/delivery-tooling.md`。技术失败由 AI 先诊断和修复，
只有新的重要决定、权限或外部条件才需要你介入。
目录见规则源 `Workflow/artifacts.md`：PRD 按产品，SDD/任务按 change-id，证据
按 change-id/runs/run-id，发布按版本；项目 adapter 中的已有位置优先。
OpenSpec 可选适配见规则源 `Design/development-paradigm-openspec-guide.md`；接入
TIC 不会自动安装该工具或覆盖其配置。

Skills 默认从解析出的规则源读取，不自动差量复制到项目本地 skills 或
开发者全局 skills。

普通任务不需要先调用 Orchestrator。需要某项专业能力时，AI 根据用户明确
要求或该能力的 `activation.when` 直接选择：

- 新产品或重大旅程产品基线：`prd-author`
- PRD 就绪审查：`prd-review-checklist`
- 调查：`code-investigator`
- 计划：`task-decomposer`
- 公共契约：`contract-handoff`
- 并发 ownership：`shared-domain-arbiter`
- 跨任务或跨工具 Agent 协作：`agent-session-protocol`
- 关键旅程验证：`e2e-verification`
- 异步交付说明：`delivery-walkthrough`
- 维护中 PRD 同步：`post-dev-prd-sync`
- 发布交接：`release-handoff`
- 协作记忆：`collaboration-memory-maintainer`
- Git 生命周期：`git-flow-operator`

一个 capability 提到另一个 capability，不代表自动授权调用。
Skill 的适用和冲突处理见规则源 `Workflow/core.md` §3.1；若 Skill 导致暂停，
AI 会指出实际文件、具体条款和适用事实，说明哪些决定仍然缺失。

大型新产品或重大用户旅程确认产品基线前，只进行调查、原型和可逆技术探针；
用户可见产品先明确角色、主旅程、信息架构和关键状态。开发后同步不能用代码
反向改写未经批准的产品意图。

Superpowers 等外部 Skills 是按需方法库，不是默认总控。OpenSpec 是需要跨
任务、跨项目或多人长期维护时使用的长期规格载体，不是普通任务入口。

## 验证与交付

已有需求/AC 的任务关联实现与证据；仅将已证明的部分标为完成。重要业务样本
需有独立预期，首次集成尽早在获准环境跑通最小完整链路。完整要求见 core
§2.1、§2.3.1。契约 ACK、代码交付、集成及业务验收按 §3.3 分开记录。

优先运行项目已有、可重复且与验收标准直接相关的验证。局部测试不足以证明
关键用户或系统旅程时使用 E2E。无法执行理想验证时，AI 必须说明替代证据、
未测项和剩余风险。

验证贯穿实现；交付前按规则源 `Workflow/core.md` §2.3 核对证据是否覆盖最终
代码、相关环境和输入。符合复用条件时不重复运行，变化或证据缺口出现时再补充
验证。每次交付做完整 diff 自审；公共契约、跨项目、高后果或复杂实现按需使用
独立 Review。

当前任务摘要是默认交付。只有明确消费者存在时才创建额外 artifact：

- Reviewer / QA：Walkthrough 或验证证据；
- 产品维护者：PRD 更新草稿；
- 发布 / 运维：Changelog 或 Release Handoff；
- 后续协作者：经确认的事实、决策或 runbook。

结构、入口、命令、决定或任务状态变化时，按 core §4.2 更新对应现有事实源，
索引引用原文并记录替代关系，不复制进度和规格，不把未测项自动改为通过。

## Memory

读取与维护按规则源 `Workflow/core.md` §4.1 分别判断。任务依赖既有项目约定时，
AI 可在访问权限内只读查阅相关项目记忆；自足的局部任务跳过检索。易变事实
重新核实，未确认、过期或冲突的条目只作调查线索。

- 跨任务读取历史对话必须得到用户明确授权。
- 当前用户指令、代码、运行时和正式规格优先。
- 个人偏好和候选保存在 gitignored 的 `.tic/local/`。
- 团队和项目记忆写入 `ai-harness/memory/` 前需要证据与确认。
- 写入候选和更新原条目同样需要明确授权；发现冲突可以先报告，不自动维护。
- 不保存原始聊天、密钥、认证状态、个人敏感信息或未确认推断。

## Git 与发布

实际发版、上线、热修和续发按规则源 `Workflow/release.md` 执行。先刷新权威远端，
关键操作前再次核对。默认从已验证的远端 Tag 发布，核对实际运行版本并完成回灌。
发布来源与触发方式分别看项目 adapter 和实际流水线，已完成步骤不重复执行。

AI 不默认执行分支、提交、推送、合并、tag 或发布。明确要求后，AI 应读取
`Global-Rules/git-rules.md`、`Skills/git-flow-operator.md` 和项目 adapter，
刷新远端引用并检查基线、同名分支与影响。目标已由当前请求唯一授权时不重复
确认；只有歧义、覆盖风险或范围扩大时暂停。

新提交使用 `tic-gitflow-v1`：普通任务进入类型分支，长期分支不直接提交或
推送；commit message 使用必填具体 scope 的中文 Conventional Commits，并在
写入前通过规则源中的分支和提交信息校验脚本。

创建发布材料不等于已经授权发布。生产、迁移、回滚和 Git 状态变更必须保留
原生或可审计的原始输出。

## 规则来源

在 linked worktree 中，若本工作树没有 `.tic-rules.local`，从
`git worktree list --porcelain -z` 的首条记录取得主工作树候选目录；先确认
它不是裸仓，再用该目录的 `git rev-parse --show-toplevel` 取得真实根目录
（submodule 的首条记录可能是 Git 元数据目录）。核对两者的
`git rev-parse --path-format=absolute --git-common-dir` 相同。仅当主工作树的
`.tic-rules.local` 被 Git 忽略、明确声明 `rules_source=local_config`，且
`rules_dir=` 是包含 `Workflow/core.md` 的可访问绝对路径时，将它作为下述
本机配置来源。已有本机配置（包括失效链接）保留原解析；不从父仓、兄弟仓或
裸仓继承，也不复制规则文件。

可提交文件不保存个人绝对路径。若 gitignored `.tic-rules.local` 明确声明
`rules_source=local_config`，且非空 `rules_dir=` 可访问并包含
`Workflow/core.md`（以及 `Workflow/dispatch.md` 作为入口），优先使用该分支无关的本机规则源；否则读取
`.tic-rules.lock` 的非空 `rules_path=`，再回退到 `.tic-rules.local` 的
`rules_dir=`。

项目完整决策规则：Agent 先读规则源的 `Workflow/dispatch.md`，
深水区规则查阅 `Workflow/core.md`；capability metadata
位于 `Workflow/capability-schema.md`。

工程实现先读取项目已有规范和 adapter 的工程基线，遵守规则源
`Global-Rules/coding-rules.md` §5.1；执行者负责范围内设计、验证、自审及收尾，
按 `Workflow/core.md` §1.0、§2.2 确认交付终点并复用有效授权。
