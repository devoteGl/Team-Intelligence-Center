# Team-Intelligence-Center 使用指南

本指南面向规则包维护者和接入业务项目的团队。当前工作区采用
“人决定重要取舍、AI 连续执行、证据驱动修复与交付”的模型；当前已发布版本为 0.5.15。
新增机制见 [自动检查与修复](Workflow/quality-loop.md)，选型见
[工具与 Skill](Design/delivery-tooling.md)。可选可执行验收接合器见
[delivery-checks](tools/delivery-checks/README.md)，安装 TIC 不自动安装其 Node 依赖。

## 1. 先理解三个对象

### Workflow Core

Agent 入口为 [`Workflow/dispatch.md`](Workflow/dispatch.md)，读完即可
开始执行；深水区规则查阅 [`Workflow/core.md`](Workflow/core.md)，回答：

- 需要多深的计划？
- 哪个具体动作需要确认？
- 什么结论需要什么验证与 Review？
- 是否真的需要持久化 artifact？

### Capability

`Skills/*.md` 是可独立选择的能力。每个文件使用
[`Workflow/capability-schema.md`](Workflow/capability-schema.md) 定义的
`tic_capability.v1` 契约。

相关能力不会因为被列在 metadata 中而自动串联。调用一个 Capability 也
不会自动授权另一个 Capability 的副作用。

### Project Adapter

`ai-harness/project-adapter.md` 保存当前项目的事实和治理配置，例如项目
边界、测试命令、E2E 环境、证据根、发布归属和 memory 根。普通安装、刷新
和升级逐字节保留已有 adapter。

编码前必须从 adapter 的项目上下文索引读取已有架构、模块边界、计划、契约和
验证入口（core §1.2）。首次接入的 discovery-required 占位只表示入口已创建。
缺失或过期的确定性结构事实由 Agent 做字段级维护；配置、源码和当前证据优先
于旧索引，未知归属保留待核实。普通安装器仍不整份覆盖项目资产。

实现前说明代码落点、复用/扩展选择、上下游与兼容影响（§1.3）；已有验收编号时
贯通任务、实现与证据（§2.1）。跨仓交接区分提交/送达、接收、ACK、集成和验收
（§3.3）；业务样本须有独立预期，首次接线尽早在获准环境跑通最小完整链路
（§2.3.1）。交付前同步受影响的结构、命令、决定与状态来源（§4.2）。

## 2. 五个维度如何选择

研发主原则与就绪条件见 [Core §1.4](Workflow/core.md#14-prd--sdd--tdd-的就绪条件)，
测试先行与例外见 §2.3.2。五维是兼容的检查视角，无需强制输出五维摘要；
实际进度取决于用户结果及其证据，不取决于是否经过全部方法。
落档时读取 [产物目录](Workflow/artifacts.md)，复用已有 adapter 的路径；
OpenSpec 与 docs/sdd 只选一个 SDD 主载体。可选适配及真实 CLI 验证入口见
[接合指南](Design/development-paradigm-openspec-guide.md)。

| 维度 | 选择 |
| --- | --- | --- |
| 规划深度 | 内联 / 简短 / Living ExecPlan |
| 执行授权 | 自主 / 受保护动作检查已有授权 |
| 验证范围 | 针对性 / 集成 / E2E / 运行态 |
| Review | diff 自审 / 独立 Review / 用户决策 |
| 事实持久化 | 当前任务 / OpenSpec / PRD / Runbook / Release / 本地候选 |

这些维度不能互相替代。大型本地重构可以需要 Living ExecPlan 但无需额外
授权；一个很小的生产写入仍然需要明确授权。已有授权是否足够按
`Workflow/core.md` §2.2 判断。

可以只描述目标或症状。[默认执行](Workflow/dispatch.md#默认行为)由 Agent 查背景、补齐
验收依据、验证和修复。纠正一次后，Agent 自查同因影响，继续完成其余目标。只集中询问仍需
人决定或提供的事项。长任务按 Core §2.1 维护可见计划和恢复点，跨任务接手需要时才创建快照。

多 Agent 协作按 core §3.2 判断是否获准及能否独立推进，以功能结果分工。
每个 owner 对结果所需的前端、后端、数据和验证负责，共享文件明确唯一写入
owner；主 Agent 核验子任务证据并负责整合与整体结果验收，验证范围按 core §2.3 判断。

## 3. 受保护动作

完整动作范围、授权复用与再次询问条件见 [Workflow Core](Workflow/core.md)
§2.2。`confirmation-required` 表示动作需要明确授权；用户已在当前任务明确
要求该结果、目标唯一且影响仍在授权内时，执行前核对事实后继续。

例如，用户已指定仓库、远端和分支并要求推送，后续“继续”沿用该授权；新增
另一个仓库或改到生产环境需重新核对授权。等待决定时，先完成其他已授权的
安全准备，让用户审阅具体结果和待执行动作。

Skill 引起额外确认或暂停时，按 core §3.1 指出文件、具体条款及适用事实。
验证按 core §2.3 核对覆盖、复用与停止条件；覆盖最终状态且仍有效的证据可
复用，代码或环境变化、失败或覆盖不足时再补充验证。

`Workflow/scenarios.json` 保存上述规则的正反例，`tools/validate-pack.sh` 做
静态一致性与安装 fixture 校验。这些通过不代表模型在真实任务中已经遵循规则；
评估实际效果时应观察重复询问、授权扩域、验证范围和完成声明对应的执行证据。

## 4. 安装到项目

### 4.1 Shell

先预览：

```bash
bash /path/to/Team-Intelligence-Center/tools/install.sh \
  --preview \
  --rules-dir /path/to/Team-Intelligence-Center \
  /path/to/project
```

确认后应用：

```bash
bash /path/to/Team-Intelligence-Center/tools/install.sh \
  --rules-dir /path/to/Team-Intelligence-Center \
  /path/to/project
```

刷新生成入口：

```bash
bash /path/to/Team-Intelligence-Center/tools/install.sh \
  --refresh \
  --rules-dir /path/to/Team-Intelligence-Center \
  /path/to/project
```

仅在明确希望重新探测项目结构时重建 adapter：

```bash
bash /path/to/Team-Intelligence-Center/tools/install.sh \
  --refresh \
  --regenerate-adapter \
  --rules-dir /path/to/Team-Intelligence-Center \
  /path/to/project
```

重建前会备份原文件。普通 `--refresh` 不会覆盖 adapter。

### 4.2 PowerShell

```powershell
powershell -ExecutionPolicy Bypass -File `
  C:\path\to\Team-Intelligence-Center\tools\install.ps1 `
  -Preview `
  -RulesDir C:\path\to\Team-Intelligence-Center `
  -ProjectRoot C:\path\to\project
```

移除 `-Preview` 后应用；显式重建 adapter 使用
`-RegenerateAdapter`。

### 4.3 生成内容

安装器按需生成：

```text
AGENTS.md
.tic-rules.lock
.tic-rules.local                  # 只在需要本机绝对路径时生成，不提交
.cursorrules
.windsurfrules
.rules/team-intelligence-center.md
docs/ai-rules-usage.md
ai-harness/project-adapter.md
ai-harness/agent-session-protocol.md
ai-harness/memory/
```

`.tic/local/` 只用于个人偏好和待确认 memory 候选，默认加入
`.gitignore`，安装器不会自动创建其中的个人文件。

## 5. 规则源解析

同一台机器可以共用 TIC。全局 `AGENTS.md` 保留个人偏好和发现入口，每个项目分别维护
以下内容，普通刷新时保留。

| 位置 | 适合存放的内容 | 示例 |
| --- | --- | --- |
| 项目 `AGENTS.md` 的 `TIC_LIGHT_AUTOMATION_BEGIN` 和 `TIC_LIGHT_AUTOMATION_END` 区间之外 | 团队约定、业务约束 | 字幕时间轴改动必须跑音画同步回归 |
| 子目录 `AGENTS.md` | 仅对该目录适用的规则 | 导出模块还要验证长视频样例 |
| `ai-harness/project-adapter.md` | 模块地图、命令、环境与项目事实 | 回归命令、测试样例位置和通过标准 |

另一个项目即使使用相同规则源，也只读取自己的项目约定与适配文件。不要将本机绝对
路径、凭据或其他项目的业务要求写进共享模板。

### 定位步骤

未接入项目且用户未明确调用 TIC 时跳过发现。其余情况按目标项目分别运行本机工具目录
中的只读脚本。Git 仓库内可传子目录，非 Git 项目直接传项目根。

```bash
bash /path/to/Team-Intelligence-Center/tools/resolve-rules.sh /path/to/project
```

成功时输出规则源绝对路径，先读该目录的 `Workflow/dispatch.md`。退出码 1 表示未找到
配置指向的有效规则源，继续第 4 步。参数或目录无效时退出码为 2，先核对目标。需要查看
实际命中来源、版本号和回退原因时，可附加只读参数 `--explain`（保持相同退出码）。
没有 Bash 或脚本时按下面的顺序解析。每个候选都须包含可读的 `Workflow/dispatch.md` 与
`Workflow/core.md`。若 dispatch 引用 `quality-loop.md` 或 `release.md`，对应文件也须可读且非空。
不完整的来源按顺序回退，不能仅凭 VERSION 认定已升级。向上查找止于当前仓库根，不跨越子仓边界。

1. 优先使用 Git 忽略且明确声明 `rules_source=local_config` 的 `.tic-rules.local` 中
   的 `rules_dir=` 绝对路径。仅当 linked worktree 完全没有本机文件或链接时，才允许
   从主工作树读取满足相同条件的配置，校验方法见下文。
2. 使用 `.tic-rules.lock` 的非空 `rules_path=`，相对当前项目根解析。
3. 读取当前工作树 `.tic-rules.local` 的非空 `rules_dir=`。相对路径以项目根为准。
4. 查看本项目 `AGENTS.md` 中自定义的规则源说明。
5. 仅在用户明确调用 TIC 能力且项目没有可用规则源时，才用全局 Loader 的工具目录兜底。
   无可用来源时按项目约定继续，不推断额外授权。

主工作树校验从 `git worktree list --porcelain -z` 的首条记录取候选目录，排除裸仓后
在该目录用 `git rev-parse --show-toplevel` 定位实际根目录（子模块的首条记录可能是 Git
元数据目录）。两边的 `git rev-parse --path-format=absolute --git-common-dir` 必须相同。
当前工作树有失效链接时也不继承。禁止从父仓或其他克隆继承，不复制配置。

## 6. 更新

默认稳定通道选择最高 SemVer release tag：

```bash
bash /path/to/Team-Intelligence-Center/tools/update.sh \
  --preview \
  --project /path/to/project

bash /path/to/Team-Intelligence-Center/tools/update.sh \
  --project /path/to/project
```

跟随当前检出分支：

```bash
bash /path/to/Team-Intelligence-Center/tools/update.sh \
  --channel current \
  --project /path/to/project
```

固定到已发布的 0.5.15：

```bash
bash /path/to/Team-Intelligence-Center/tools/update.sh \
  --ref 0.5.15 \
  --project /path/to/project
```

旧版本可能不包含 dispatch 或新版发布检查器，切换前核对所需能力。

`--no-pull`、`--no-global` 和 `--no-project` 可分别关闭规则源更新、Codex
全局 wrapper 刷新和项目入口刷新。

更新命令先更新规则源、运行验证和刷新全局入口。已接入的项目默认不重写入口、版本锁或适配；
另选规则源的项目仍按原配置解析。仅在需要迁移该入口时显式使用 `--refresh-entry` 或 `-RefreshEntry`。
操作后用 `tools/resolve-rules.sh` 核对实际生效来源及该目录的 VERSION。不要遍历历史工作树重装。
Project Adapter 和 shared memory 仍按保留优先策略处理。

## 7. 可选 Codex 全局 Loader

在安装或更新命令上加 `--with-delivery`（PowerShell 为 `-WithDelivery`）可启用
[Codex 回合验收](tools/delivery-checks/README.md#codex-回合验收)。先准备依赖，安装后在 Codex 核对
并信任两条命令。更新到新路径后重新检查信任状态。已注册的钩子独立于规则入口，普通更新保留其路径。

从 0.5.11 起，启用回合验收后可跨回合续接未完成目标。Agent 对照最新要求复查剩余工作，
在原授权、预算和约束内切换方法。单项检查通过后仍有待办时继续执行，暂停时说明原因和恢复条件。

预览安装：

```bash
bash /path/to/Team-Intelligence-Center/tools/install-codex-global.sh \
  --dry-run \
  --rules-dir /path/to/Team-Intelligence-Center
```

应用：

```bash
bash /path/to/Team-Intelligence-Center/tools/install-codex-global.sh \
  --yes \
  --rules-dir /path/to/Team-Intelligence-Center
```

Loader 只做规则发现和 wrapper 路由：

- 项目规则优先；
- 不复制完整 Skills；
- 不覆盖个人全局规则；
- 不让 Orchestrator 成为所有任务的入口；
- 不扩大任何 Capability 的授权。

## 8. Capability 选择

| 需要解决的问题 | 选择的 Capability |
| --- | --- |
| 新产品或重大用户旅程缺少已确认产品基线 | `prd-author` |
| 需要审查 PRD 或决定是否可进入正式实现 | `prd-review-checklist` |
| 用户要求追踪现有行为，或关键实现事实阻塞决策 | `code-investigator` |
| 需要把复杂目标拆成独立结果和 ownership | `task-decomposer` |
| 共享契约跨实现边界，独立消费者需要兼容语义 | `contract-handoff` |
| 并发 owner 修改同一共享域且发生 ownership 冲突 | `shared-domain-arbiter` |
| 当前验证不足以证明关键用户旅程 | `e2e-verification` |
| 跨任务、跨工具、长时异步或审计交接 | `agent-session-protocol` |
| 明确消费者需要异步交付说明 | `delivery-walkthrough` |
| 产品维护者需要同步已变更行为 | `post-dev-prd-sync` |
| 实际发版核验与回执，或需要独立运维交接 | `release-handoff` |
| 用户明确要求 Git Flow 建议或操作 | `git-flow-operator` |
| 用户要求维护可复用协作事实 | `collaboration-memory-maintainer` |
| 明确要求治理审计或受保护动作的决策摘要 | `tic-workflow-orchestrator` |

普通本地任务不需要调用 `tic-workflow-orchestrator`。UI 实现和设计工具按
[Core 的 UI 选择规则](Workflow/core.md#ui-设计与工具选择)判断；Figma 接入及
具体用法见[工具指南](Design/figma-mcp-skills-guide.md)。

## 9. 规格、验证和产物是三件事

### 规格

只有行为需要长期契约、多方对齐或项目本身要求时，才创建或更新 OpenSpec、
SDD、PRD。项目已有事实源时继续使用该事实源。

大型新产品、业务域或重大用户旅程是例外：当持久实现会冻结产品行为且产品基线
尚未确认时，先使用 `prd-author` 明确 owner、用户、结果、主旅程、范围、非目标
和验收。确认前只允许调查、原型和可逆技术探针。用户可见产品还应先明确角色、
信息架构和关键状态。稳定产品的局部 Bug、UI 修复和纯重构不进入该门禁。

PRD Review 判断产品基线是否足以支持实现。已授权修复且预期明确时，按有效基线纠偏并复验。
涉及改变产品预期的分歧才请求裁决。开发后 PRD Sync 只同步已有批准证据的交付。

### 验证

验证回答“什么证据足以支持当前结论”。它与规划、授权和 Review 分别判断：

- 纯文档改动可以只做结构和链接检查；
- 单点代码修复应运行相关单元或集成测试；
- UI 结论在环境可运行时应核对真实界面；
- 用户旅程、跨层流程、认证、权限、资金、隐私或迁移可能需要 E2E；
- 无法完成必要验证时记录 `partial`、`blocked` 或经责任人确认的
  `waived`，不能写成通过。

优先使用项目原生、可重复的测试套件。Browser、Chrome、Computer Use、
截图和 trace 是可替换的观察适配，不是强制依赖。

界面探索工具与可重复 runner 分别在 adapter 中记录；新增稳定旅程按需留为
原生回归，已有测试优先复用。具体方法见 [E2E Verification](Skills/e2e-verification.md)，
项目配置与 CI 接入见 [自动化说明](docs/automation.md#界面探索与可重复回归接入)。

### 产物

创建额外 artifact 前必须回答：

1. 谁会读取？
2. 用于什么决定或后续动作？
3. 不创建会丢失什么重要信息？

没有明确答案时，不创建 Walkthrough、PRD 草稿、Release Handoff、
session manifest 或 memory 候选。

## 10. Collaboration Memory

记忆读取与维护按 [Workflow Core](Workflow/core.md) §4.1 分别判断。任务依赖
既有项目决策或约定时，可在访问权限内只读查阅相关项目记忆；自足的局部任务
跳过检索，读取不自动触发维护 Capability。

共享范围：

```text
ai-harness/memory/design-principles.md
ai-harness/memory/project-goals.md
ai-harness/memory/project-context.md
ai-harness/memory/decision-log.md
ai-harness/memory/runbooks.md
ai-harness/memory/team-collaboration.md
```

个人范围：

```text
.tic/local/collaboration-profile.md
.tic/local/memory-candidates.md
```

允许保存：

- 已确认且有来源的项目事实；
- 明确决策及其适用范围；
- 可复现 runbook；
- 团队确认的协作约定。

禁止保存：

- 原始聊天；
- 密钥、token、认证状态；
- 个人敏感信息；
- 未经确认的推断；
- 已过期但仍被当作当前事实的条目。

提取、review、reconcile 和 audit 只在用户明确请求维护时启用。写入候选、修改、
promote 和 deprecate 核对针对目标和内容范围的明确授权；发现冲突先报告，不
自动写回。读取权限不扩展到其他聊天或私密数据，易变事实在使用前重新核实。

## 11. Git 与发布

TIC 不默认执行 Git 写操作。用户明确要求具体 Git 结果时：

1. 读取 `Global-Rules/git-rules.md`、`Skills/git-flow-operator.md` 和项目
   adapter，解析分支、commit、版本和 tag 策略；
2. 对权威远端运行 `git fetch <authoritative-remote> --prune --tags`；
3. 检查基线同步和本地/远端同名分支；
4. 使用 `tools/validate-branch-name.*` 和 `tools/validate-commit-msg.*` 校验；
5. 核对候选命令、目标和证据；普通任务不直接在长期分支提交或推送；
6. 当前任务已经明确授权且目标唯一时直接执行；歧义、覆盖风险或范围扩大时
   再等待确认。

实际发布或接手续发按[发布流程](Workflow/release.md)自动推进。明确授权完整发版后，
用户无需另行提醒合入、推送 Tag、验证部署或回灌。正常过程简短收尾，异常才需要介入。
在选基线和关键操作前分别刷新，默认用[发布检查器](docs/automation.md#发布检查器)验证。
只授权推送分支或 Tag 时，核对自动触发的副作用，禁止扩大为未授权部署。

0.5.9 增加[普通合并收尾](docs/release-lifecycle.md#普通合并收尾)，使用 close-merge 复验已合入的任务。
工作区 0.5.15 按[任务登记与收尾指南](docs/release-lifecycle.md)管理分支和工作树。沿用 0.5.7 的[自主推进](Workflow/quality-loop.md#连续推进与恢复)。
任务开始就列出关键依赖、风险与验收依据，执行已就绪的步骤，修复后按受影响范围复验。
使用旧版发布策略时原检查保持不变。需要隔离验证的项目按[证据契约](docs/automation.md#按单元选择验证路径)显式启用并测试自己的执行器。

0.5.6 支持在项目的 `ai-harness/release-policy.json` 按环境声明交付入口、
测试来源和能力验收要求。[运行配置检查](docs/automation.md#环境与运行配置)说明放行材料、
回退和缺失证据的处理。已有项目按各自策略启用。

项目 adapter 的 `release_target` 是稳定分支，`back_merge_target` 是回灌目标。
`deployment_source` 指定制品来自哪个版本，默认使用 Tag。`deployment_trigger` 指定如何
启动部署，需从 CI 配置或运行手册核实。手工触发的流水线也可以选择 Tag。
刷新不重建已有 adapter，缺字段时沿用已确认的项目策略与 GitFlow 默认约定。

## 12. 跨任务协作

同一任务内优先使用宿主线程、当前计划和工具状态。只有跨独立任务、跨
工具、长时异步或需要审计时，才创建 session manifest、status、outbox 和
evidence。

启用多个执行方时必须明确：

- 每个执行方的结果责任；
- 可写文件域；
- 共享契约；
- 检查点；
- 验证证据；
- 主执行方如何收口。

artifact 不是跨任务协作本身；它只在接手者确实需要时存在。

## 13. 从旧配置迁移

旧版任务档位和流程下限不再控制 0.5.5 的执行。迁移时：

1. 把旧档位拆成规划、授权、验证、Review 和事实持久化五个独立判断；
2. 把原来的全局最小流程约束改写成具体受保护动作；
3. 删除 Skill metadata 中的路由和自动调用关系；
4. 将 Orchestrator 改为显式规划或兼容用途；
5. 将自动产物改为有消费者时创建；
6. 按任务相关性和访问权限读取项目记忆，维护与写入核对明确授权。

旧 `.tic-rules.lock` 中未知字段会在普通刷新时保留，便于团队逐步迁移，
但不再作为 Workflow Core 的决策源。

## 14. 维护者验证

```bash
bash -n tools/*.sh
jq empty manifest.json Workflow/scenarios.json
bash tools/validate-pack.sh
git diff --check
```

验证器会创建隔离 fixture，不修改业务项目。若系统安装 `pwsh`，还会运行
PowerShell 创建与保留性 fixture；否则输出明确 warning。

## 工程责任与项目基线

执行责任和交付终点以 Workflow Core §1.0、§2.2、§5 为准，前后端实施要求以
Global-Rules/coding-rules.md §5.1 为准。adapter 工程基线链接已有规范、组件/主题、
后端契约、验证与交付入口；不另立统一技术栈。安装器只发现规范候选，事实与冲突
由 project-adapter-maintainer 按实际项目补齐。

刷新只更新可识别的 TIC 生成文件；自定义入口或受管块保留并报告，adapter 和
memory 原样保留。已有项目相对规则 fallback 不被本机覆盖抹去；新增本机路径
只放 gitignored 配置。代表项目验证通过后才推广，安装通过不等于业务已验收。
