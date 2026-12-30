# Team-Intelligence-Center

面向软件项目的轻量 AI 协作规则包：用 Workflow Core 约束动作边界，
用可独立选择的 Capability 承载调查、契约、验证、交接和项目记忆。
人确认重要取舍，AI 连续执行，验收证据驱动自动修复与交付。

> 当前已发布版本为 `0.5.15`。见[版本记录](docs/releases/0.5.15/README.md)。

> 当前工作区版本为 `0.5.15`。使用稳定版本时按已发布 Tag 选择。

## 0.5.15 项目决策原则、验收门槛活文档与坏样本清理

在 `Workflow/core.md` §4.1/§4.2、`Skills/collaboration-memory-maintainer.md` 与 `ai-harness/memory/` 模板中新增两份单页活文档（`design-principles.md` 与 `project-goals.md`），要求在方案取舍、停调投产与发布把关前只读核对，修订时建议经干净子代理盲测校准，并在 Left Shift 纠偏时同步清理或归档误导性旧原型。

## 0.5.14 增量 UI 出图前置基线门禁

在既有产品上新增或调整界面设计图前，要求先核对真实目标前端仓的已实现组件与样式源码（含跨仓端）以及既有设计工具项目（如 Stitch、Figma）的有效画板并优先通过对应 MCP 延展，禁止仅凭过时规划原型脱离真实组件库手绘装饰风草图。

## 0.5.13 修复启动级检查死锁并精确指出阻断项

`turn-delivery.mjs` 在新建检查因命令启动错误或退出码 `126`/`127` 未能运行时自动清理无效回执，避免卡死 `Stop` 钩子；并在 `Stop` 拦截原因中直接列出过期或失败的具体检查名，保留对真实测试失败与偶发通过的严格门禁。

## 0.5.12 Antigravity 钩子适配与偶发通过拦截

Antigravity 与 Codex 共用 `turn-delivery.mjs` 回合验收内核，支持通过 `install-antigravity.mjs` 接入独立命名钩子 `tic-delivery`；相同输入下先失败后通过的偶发检查会被标记为 `unstable` 并路由至诊断；`resolve-rules.sh --explain` 可直接解释命中的规则源与回退链路，工程基线与项目模板同步识别 `GEMINI.md` 并统一多 Agent 状态契约。

## 0.5.11 跨回合续接目标

Codex 可保留尚未完成的目标。中间检查通过后，Agent 继续核对用户要求的最终结果。
当前方法受阻时，在已有授权、预算和约束内改用其他可行方法。需要暂停时，说明原因和恢复条件。

## 0.5.10 在 Codex 中验收任务

已接入 TIC 的项目可启用 [Codex 验收钩子](tools/delivery-checks/README.md)，在回合结束前检查交付证据，
将可恢复的缺口交回当前任务处理。遇到已确认但缺依据的事项，Agent 先补证，集中询问仍需人决定的问题。

## 0.5.9 子模块工作树与自动复验

普通 PR 合入后可以[按合并证据收尾](docs/release-lifecycle.md#普通合并收尾)，无需创建发布 Tag。
仅在未初始化的子模块占位目录通过核对后回收已交接工作树。验收结果过期时自动重验受影响的依赖链。

## 0.5.8 任务登记与发布收尾

- [发布操作指南](docs/release-lifecycle.md)覆盖任务登记、发布前检查、跨仓回灌、资源回收和保留项续查。
- 已接入的项目默认保留工作树中的入口与适配。需要升级入口时只指定该项目。
- [工作区验证记录](docs/releases/0.5.8/evidence.md)说明验证范围及运行边界。

## 0.5.7 自主交付与项目验收策略

- [自主规划](Workflow/core.md#21-planning_depth)从用户结果倒推执行顺序。可恢复问题自动诊断、修复、复验，独立项继续推进。
- [发布证据](docs/automation.md#按单元选择验证路径)由项目明确选择。旧项目继续按原约定核验，允许隔离验证的项目仍需证明候选制品与实际运行一致。
- [工作区验证边界](docs/releases/0.5.7/evidence.md)区分工具回放和真实运行。

## 0.5.6 的主要修订

- 项目可以按环境分别声明测试和生产入口。独立核对测试构建与生产候选的版本映射。
- 声明运行配置策略后，发布检查器校验工具、配置版本、回退依据及各单元业务能力回执。
- [使用说明](docs/automation.md#环境与运行配置)与[验证记录](docs/releases/0.5.6/evidence.md)。

## 0.5.5 的主要修订

- 将验收项、检查、修复与复验放在同一条执行路径，失败后按原因继续，证据过期只重验受影响部分。
- 用项目已有规范与验收入口约束改版、跨仓集成和 UI 状态，保留已有能力与项目自定义配置。
- 发布前刷新权威远端，核对变更范围、Tag、部署版本和回灌。续接先读回真实状态。
- 提供可选的程序化检查与修复接口。普通任务和项目安装无需新建流程文档或安装 Node 依赖。

普通任务直接调查、修改和验证；规划、授权、验证、Review 和事实持久化分别判断。
Skills 按事实选择，工具可以替换，额外产物须有明确消费者。

规则与交付入口：

- [Dispatch（Agent 入口）](Workflow/dispatch.md)：任务路由、决策维度与 Skill 速查；
- [正式发布与热修](Workflow/release.md)和[发布检查器](docs/automation.md#发布检查器)，从刷新权威远端到验证回灌；
- [Workflow Core（深水区参考）](Workflow/core.md)：执行条件与动作边界；
- [产物落档规则](Workflow/artifacts.md)：目录、归属、追溯和归档；
- [Capability Contract](Workflow/capability-schema.md)、[行为场景](Workflow/scenarios.json)；
- [Git 规则](Global-Rules/git-rules.md)；
- [0.5.5 版本记录](docs/releases/0.5.5/README.md)、[执行链路设计](docs/sdd/prd-sdd-tdd-delivery-chain/design.md)；
- [OpenSpec 接合指南](Design/development-paradigm-openspec-guide.md)。
- [产品与界面设计就绪](Workflow/core.md#15-产品与界面设计就绪)、[现成设计方法接入](Design/design-methods.md)：
  按缺口选取 PM Skills、Anthropic 等方法，复用有效设计，以可查看证据判断受影响切片。

## 验收与修复

- [按问题选择下一步](Workflow/quality-loop.md)与[工具选型](Design/delivery-tooling.md)
- [可执行检查与复验](tools/delivery-checks/README.md)与[本次验证](docs/releases/0.5.15/evidence.md)

## 可选检查视角

以下五个视角保留兼容，不要求每次任务输出五维表。

| 维度 | 可选策略 |
| --- | --- |
| 规划深度 | inline / brief / living |
| 执行授权 | autonomous / confirmation-required |
| 验证范围 | targeted / integration / e2e / operational |
| Review | self / independent / user-decision |
| 事实持久化 | task-context / OpenSpec / PRD / Runbook / Release / local candidate |

## Capability 模型

`Skills/` 下每个能力都使用 `tic_capability.v1` 声明：

- 何时使用、何时不使用；
- 是否产生外部副作用；
- 默认是否创建产物；
- 所需前置事实；
- 相关但不会自动调用的能力。

常用能力包括：

| 能力 | 用途 |
| --- | --- |
| `prd-author` | 新产品、重大旅程或显式 PRD 请求需要形成可确认产品基线时使用 |
| `prd-review-checklist` | 产品 owner 审查 PRD 是否足以支持正式实现时使用 |
| `code-investigator` | 用户要求追踪现有行为，或关键未知事实阻塞当前决策时调查 |
| `contract-handoff` | 共享契约跨实现边界且存在独立消费者时对齐语义 |
| `shared-domain-arbiter` | 并发 owner 在同一共享域发生真实冲突时裁决 ownership |
| `e2e-verification` | 局部检查不足以证明关键旅程时补充端到端证据 |
| `delivery-walkthrough` | 为明确的异步 review、QA 或使用者生成走查材料 |
| `post-dev-prd-sync` | 同步已批准且已交付行为；未批准的规格漂移只报告、不反写 PRD |
| `release-handoff` | 实际发版核验与回执，或独立消费者需要部署、验证、监控及恢复信息 |
| `collaboration-memory-maintainer` | 显式维护可确认、可过期、可审计的协作记忆 |

`tic-workflow-orchestrator` 仅保留为复杂规划和旧版迁移的兼容能力，不是普通
任务入口。

## 快速安装

先预览，再应用到业务项目：

```bash
bash /path/to/Team-Intelligence-Center/tools/install.sh \
  --preview \
  --rules-dir /path/to/Team-Intelligence-Center \
  /path/to/project

bash /path/to/Team-Intelligence-Center/tools/install.sh \
  --rules-dir /path/to/Team-Intelligence-Center \
  /path/to/project
```

安装器会生成轻量入口、工具规则、项目适配文件和 memory 骨架。普通刷新会
保留已有 `ai-harness/project-adapter.md`、共享 memory 和项目自定义内容。
只有显式传入 `--regenerate-adapter` 才会备份并重建 adapter。

可选安装 Codex 全局 Loader：

```bash
bash /path/to/Team-Intelligence-Center/tools/install-codex-global.sh \
  --dry-run \
  --rules-dir /path/to/Team-Intelligence-Center
```

Loader 与 `tic-*` wrapper 共用[只读定位脚本](tools/resolve-rules.sh)。未接入的项目
不自动启用 TIC。项目专属要求写在 `AGENTS.md` 的 TIC 标记区外，模块入口、命令和
验证环境记录在本项目的 adapter。多仓任务逐仓解析，具体示例见[使用指南](USAGE.md#5-规则源解析)。

安装 Codex 全局入口时，Shell 加 `--with-delivery` 或 PowerShell 加 `-WithDelivery` 可同时安装验收钩子。
按 [接入说明](tools/delivery-checks/README.md) 准备依赖、核对钩子定义并在 Codex 中信任后生效。

完整安装、更新和目录说明见 [`USAGE.md`](USAGE.md) 与
[`docs/automation.md`](docs/automation.md)。

## 项目接入后的边界

- 项目 `AGENTS.md` 和 `ai-harness/project-adapter.md` 优先于通用模板。
- 普通任务不需要先调用 Orchestrator。
- 普通任务不默认创建 PRD；大型新产品或重大用户旅程缺少产品基线时先生成草稿。
- 不默认创建 SDD、Walkthrough、Release Handoff 或 session artifact。
- 按任务相关性在访问权限内只读查阅项目记忆；维护与写入需明确授权。
- 不默认执行 Git 分支、提交、push、merge、tag 或发布。
- Git 写操作获授权后使用统一类型分支、必填具体 scope 的中文 Conventional
  Commit，并在写入前通过分支名和提交信息校验器。
- 不默认安装 Git hooks、CodeGraph、浏览器 runner 或供应商工具。
- UI 和关键旅程只在结论需要时使用真实界面或 E2E 证据。

## Collaboration Memory

共享事实、决策、runbook 和团队约定位于 `ai-harness/memory/`；个人偏好和
待确认候选位于 gitignored 的 `.tic/local/`。它保存可复用结论，不保存原始
聊天、密钥、认证状态或未经确认的敏感推断。

读取与维护按 [`Workflow/core.md`](Workflow/core.md) §4.1 分别判断。相关项目
记忆可在访问权限内只读查阅；写入候选、修改、晋升和废弃核对明确授权。易变事实
重新核实，过期或冲突条目只作线索，Memory 不替代当前代码、规格和外部状态。

## 发布记录

`0.1.0`、`0.2.0`、`0.2.1` 的历史记录均保存在
[`docs/releases`](docs/releases)。

`0.2.2`、`0.3.0`、`0.5.0`、`0.5.1`、`0.5.2`、`0.5.3`、`0.5.4`、`0.5.5` 已归档。

0.5.6、0.5.8、[0.5.9](docs/releases/0.5.9/README.md)、[0.5.10](docs/releases/0.5.10/README.md)、[0.5.11](docs/releases/0.5.11/README.md)、[0.5.12](docs/releases/0.5.12/README.md)、[0.5.13](docs/releases/0.5.13/README.md) 和 [0.5.14](docs/releases/0.5.14/README.md) 已归档。
0.5.7 为隔离验收候选，改进已纳入 0.5.8。

0.4.0 从未作为公开版本发布；其开发中的 Collaboration Memory 工作已合并
到 0.5.0，不保留虚构的发布记录。

当前版本证据见
[`docs/releases/0.5.15`](docs/releases/0.5.15) 和
[研发链路验证](docs/test-evidence/prd-sdd-tdd-delivery-chain/README.md)。

## 验证

```bash
bash tools/validate-pack.sh
```

验证器覆盖版本一致性、Workflow 场景、Capability 契约、安装幂等、
Project Adapter 与共享 memory 保留、全局 wrapper、Git 建议只读边界及
分支名/提交信息校验器、Shell fixture。若本机存在 PowerShell，也会运行
等价 fixture。

## 开源与贡献

项目使用 Apache-2.0 License。贡献前请阅读
[`CONTRIBUTING.md`](CONTRIBUTING.md) 和 [`SECURITY.md`](SECURITY.md)。

## 工程责任与项目基线

执行责任和交付终点以 Workflow Core §1.0、§2.2、§5 为准，前后端实施要求以
Global-Rules/coding-rules.md §5.1 为准。adapter 工程基线链接已有规范、组件/主题、
后端契约、验证与交付入口；不另立统一技术栈。安装器只发现规范候选，事实与冲突
由 project-adapter-maintainer 按实际项目补齐。项目特有的执行方式与限制写入
adapter“项目专属约定”并链接依据；通用规则与项目事实的边界见 core §1.2。

刷新只更新可识别的 TIC 生成文件；自定义入口或受管块保留并报告，adapter 和
memory 原样保留。已有项目相对规则 fallback 不被本机覆盖抹去；新增本机路径
只放 gitignored 配置。代表项目验证通过后才推广，安装通过不等于业务已验收。
