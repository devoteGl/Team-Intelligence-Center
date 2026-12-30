# Team-Intelligence-Center 0.5.15 轻量自动化设计

## 目标

自动化层负责安装、更新、发现规则源和验证规则包。Codex 可按需启用任务验收和目标续接。

0.5.9 的[任务登记与发布收尾](release-lifecycle.md)按项目声明启用。
更新共用规则时保留已接入项目的文件，只有显式迁移才刷新指定入口。职责分工如下。

- `Workflow/core.md` 提供 outcome-driven 的五维独立决策；
- `Skills/*.md` 提供可独立选择的 Capability；
- Codex wrapper 的 description 只镜像精确激活事实，不编码前后阶段；
- `ai-harness/project-adapter.md` 保存项目事实和治理配置；
- 脚本保证生成、刷新和保留行为可重复；
- Git、发布、生产写入和正式晋升仍需要显式授权。

## 包内资产

| 资产 | 用途 |
| --- | --- |
| `VERSION` / `manifest.json` | 版本、策略、生命周期和安装产物 |
| `Workflow/dispatch.md` | 任务入口与按需查阅的章节 |
| `Workflow/core.md` | 任务契约、五维判断、受保护动作和证据边界 |
| `Workflow/capability-schema.md` | `tic_capability.v1` 契约 |
| `Workflow/scenarios.json` | 可执行的行为场景基线 |
| `Global-Rules/coding-rules.md` | 工程行为和安全边界 |
| `Global-Rules/git-rules.md` | Git 分支、提交、版本、tag 与回灌标准 |
| `Skills/` | 可独立选择的能力 |
| `templates/` | 项目入口、adapter、memory 和 wrapper |
| `tools/` | 安装、更新、建议和验证脚本 |

## 非目标

本包不自动：

- 为每个任务调用 Orchestrator；
- 串联 Capability；
- 为普通任务创建 PRD、SDD、Walkthrough、Release Handoff 或 session artifact；
- 在产品基线确认前自动开始会冻结产品行为的持久实现；
- 检索或提取 Collaboration Memory；
- 安装 Git hooks、CodeGraph、Playwright 或供应商工具；
- 执行分支、提交、push、merge、tag、发布或生产操作；
- 覆盖现有 Project Adapter、共享 memory 或项目自定义内容。

## 安装模型

### 项目入口

```bash
bash /path/to/Team-Intelligence-Center/tools/install.sh \
  --preview \
  --rules-dir /path/to/Team-Intelligence-Center \
  /path/to/project

bash /path/to/Team-Intelligence-Center/tools/install.sh \
  --rules-dir /path/to/Team-Intelligence-Center \
  /path/to/project
```

脚本先解析目标路径，再生成 marker-bounded `AGENTS.md`、锁文件、工具入口、
规则使用说明、adapter、session protocol 和共享 memory 骨架。

### 刷新

```bash
bash /path/to/Team-Intelligence-Center/tools/install.sh \
  --refresh \
  --rules-dir /path/to/Team-Intelligence-Center \
  /path/to/project
```

普通刷新：

- 只更新与当前模板或已知历史指纹相符的入口。自定义文件、异常标记和共享入口链接保持原样，
  按刷新计划检查保留原因。新增项目约定写在 TIC 标记区外；
- 保留相对路径回退、lock 扩展字段和本机配置中的项目字段。共享配置指向不同来源时，在写入前停止；
- 逐字节保留已有 `ai-harness/project-adapter.md`；
- 逐文件保留 `ai-harness/memory/`；
- 不创建 `.tic/local/` 中的个人文件。

显式 `--regenerate-adapter` 才会备份并重建 adapter。

### Codex 全局 Loader

可显式选择[回合验收](../tools/delivery-checks/README.md#codex-回合验收)。Shell 与 PowerShell 共用
同一个安装器，保留其他钩子与已有信任。只有经 Codex 核准的钩子才能在新会话中执行。

```bash
bash /path/to/Team-Intelligence-Center/tools/install-codex-global.sh \
  --dry-run \
  --rules-dir /path/to/Team-Intelligence-Center
```

全局安装默认只写轻量 Loader 和 `tic-*` wrapper，按项目优先顺序解析规则源。
启用回合验收后，Codex 可跨回合保留未完成目标。中间检查用于判断当前进度，最终交付仍需
核对用户要求的结果。切换方法或从暂停状态恢复时，沿用有效授权和剩余预算。

## 更新模型

稳定通道：

```bash
bash /path/to/Team-Intelligence-Center/tools/update.sh \
  --project /path/to/project
```

当前分支：

```bash
bash /path/to/Team-Intelligence-Center/tools/update.sh \
  --channel current \
  --project /path/to/project
```

指定版本：

```bash
bash /path/to/Team-Intelligence-Center/tools/update.sh \
  --ref 0.5.15 \
  --project /path/to/project
```

更新器按顺序：

1. 选择 stable、current 或显式 ref；
2. 更新规则源；
3. 执行 `tools/validate-pack.sh`；
4. 刷新 Codex 全局 Loader；
5. 已接入项目默认保留文件。显式迁移入口使用 `--refresh-entry` 或 `-RefreshEntry`。

`--preview` 只显示计划；`--no-pull`、`--no-global`、`--no-project` 可关闭
对应步骤。

## 规则源解析

全局入口和所有 `tic-*` wrapper 使用 [同一只读脚本](../tools/resolve-rules.sh)。
安装器把 `templates/codex-global/resolve.md` 渲染到各 wrapper 的 `{{TIC_RESOLVE}}`
位置。脚本只输出项目配置指向的有效规则目录。项目模板保留无全局安装时的定位说明，
可提交的文件不写本机绝对路径。解析顺序、Worktree 继承条件和项目个性化示例见
[使用指南 §5](../USAGE.md#5-规则源解析)。

## Workflow 自动化边界

### 五维决策

```text
planning_depth       inline / brief / living
execution_authority  autonomous / confirmation-required
verification_scope   targeted / integration / e2e / operational
review_level         self / independent / user-decision
fact_persistence     task-context / openspec / prd / runbook / release-record
```

五个维度分别判断。脚本不为任务选择等级；普通任务不需要调用 Orchestrator。

### Capability 激活

脚本不负责为任务选择 Skill。执行方根据每个 `tic_capability.v1` 头部的
`activation.when`、`activation.not_when`、`side_effects`、`artifacts` 和
`requires` 独立选择能力。

`related` 只表示可发现关系，不表示调用顺序。

### Artifact 激活

额外 artifact 必须有明确消费者和用途：

- 异步 reviewer 或 QA 需要复核时生成 Walkthrough；
- 大型新产品或重大用户旅程缺少已确认基线时生成 PRD 草稿；
- 产品 owner 需要判断基线是否可实现时执行 PRD Review；
- 产品维护者需要同步长期行为事实时生成 PRD 草稿；
- 发布 owner 需要部署和回滚材料时生成 Release Handoff；
- 跨任务或审计接力确实需要时生成 session artifacts；
- 用户明确要求维护长期经验时生成 memory 候选。

没有消费者时不创建。

## 验证模型

验证与动作模式分别判断：

- 静态文档结论使用结构、链接和 schema 检查；
- 代码行为结论使用项目原生测试；
- UI 结论在可运行时使用真实界面证据；
- 用户可见新产品在实现前明确角色、主旅程、信息架构和关键状态；
- 局部测试不足以证明关键旅程时启用 `e2e-verification`；
- 认证、权限、资金、隐私、迁移和跨服务关键链路需要相称的高置信证据。

项目 adapter 的 `verification.e2e` 声明 runner、环境、认证状态路径、数据
策略、清理命令、核心旅程和 evidence root。认证状态保持本地，只清理本次
验证拥有的数据。

verdict 使用：

- `passed`
- `failed`
- `partial`
- `blocked`
- `waived`

禁用某个 runner 不等于验证通过。

### 界面探索与可重复回归接入

执行条件以 core §2.3 为准，工具选择和探索转回归方法见
[E2E Verification](../Skills/e2e-verification.md)。项目 adapter 分别记录
`exploration_provider` 与 `runner`：前者服务开发中的观察和排查，后者运行可重复
套件。宿主原生工具、CLI/Skills 与 MCP 可替换；TIC 安装器只生成配置入口。

业务项目接入时核实以下事实，再保护性补齐 adapter：

1. 现有测试、服务启动和就绪入口；已有套件完整覆盖时直接复用。
2. 角色与登录方式、隔离数据和清理入口；认证状态保留在本地受控路径。
3. 实际环境、浏览器/视口配置路径和 mock 范围；配置保留在项目原生位置。
4. 核心旅程、针对性回归与冒烟命令、报告路径；声明命令与运行通过分别记录。

Web 新增套件优先考虑 Playwright Test，开发探索可选择 Playwright CLI/Skills
或宿主已有浏览器工具。Midscene 用于需要视觉定位的场景；模型接入与用量按
项目需要配置，当前支持方式从其官方文档核实，不把特定供应商或订阅写成前置。
其他 AI coding agent 复用相同项目命令与证据契约，不为宿主复制一份 workflow。

CI 复用已经跑通的项目 `smoke_command`，失败时保留报告、截图与 trace，并记录
首次和重试结果。是否阻止交付由该命令覆盖的验收和项目必需检查决定；大范围
回归按影响在既有 CI/发版入口执行，不由 TIC 额外建立定时任务。报告脱敏后按
既有 evidence root 引用，原始认证状态及敏感记录保持本地受控。

接入完成须实际跑通至少一条所选链路，并披露真实服务与 mock 边界。TIC 包校验
和临时 bootstrap fixture 只证明规则与配置生成，业务项目的界面、授权、持久化
和跨服务结果由业务项目证据证明。

## Collaboration Memory 自动化边界

bootstrap 首次创建：

```text
ai-harness/memory/README.md
ai-harness/memory/design-principles.md
ai-harness/memory/project-goals.md
ai-harness/memory/project-context.md
ai-harness/memory/decision-log.md
ai-harness/memory/runbooks.md
ai-harness/memory/team-collaboration.md
```

这些文件只是可用存储，不代表每个任务自动读取或写入。读取、提取、review、
promote、reconcile、audit 和 deprecate 由用户明确要求或已确认项目约定
触发。

`.tic/local/` 保持 gitignored。脚本不把个人偏好、原始聊天、密钥、认证
状态或未经确认的敏感推断写入共享 memory。

## Git 自动化边界

`tools/git-advice.sh` 和 `tools/git-advice.ps1` 只读：

- 解析项目声明的基线、分支、版本和 tag 策略；
- 报告 remote fetch 状态；
- 报告基线同步差距；
- 检查本地和远端同名分支；
- 扫描默认和项目声明的 release registry root；
- 输出建议命令。

`tools/validate-branch-name.*` 和 `tools/validate-commit-msg.*` 分别校验
`tic-gitflow-v1` 分支名与 `conventional-chinese-v1` 提交信息。校验器只读，
可以由 Agent、commit-msg hook 或 CI 调用；TIC 默认不自动安装 Git hook。

它们不执行 `git fetch, switch, add, commit, push, merge, tag`。

实际发版按[发布流程](../Workflow/release.md)推进，复用有效授权，保留项目例外。

### 发布检查器

[`tools/release-check.py`](../tools/release-check.py) 支持 Python 3.9+ 与原生 Git。
在目标仓库中用规则源里的脚本执行。它会联系指定远端、刷新远端跟踪分支和 Tag，写入
本次快照及发布 Tag 观测记录。默认仅检查。启用[任务登记与收尾](release-lifecycle.md)后，
只有新鲜授权与明确的写参数同时存在时才能快进回灌或回收本任务临时对象。
它不创建 Tag、不发起部署、不切换现有工作树，不能替代内容审查或平台审批。

以下示例使用默认 GitFlow。确保 Python 解释器能实际运行并返回检查器的 JSON。
空输出、异常或仅进程退出码为零都不代表通过。启动器失效时使用本机可用解释器。
先刷新权威远端再选基线，送达获准的发布源分支。
从 adapter 与实际任务确定参数，`RULES_DIR` 为已解析的规则源，`RUN_DIR` 为当前任务
私有的已存在目录（例如项目忽略的 `.tic/agent-runs/<run-id>/`），不得由多个发布任务共用。

```bash
python3 "$RULES_DIR/tools/release-check.py" start --plan "$RUN_DIR/plan.json" \
  --remote origin --source release/1.2.003 --target master --integration develop \
  --tag 1.2.003 --environment prod --unit api --scope full

python3 "$RULES_DIR/tools/release-check.py" check --plan "$RUN_DIR/plan.json" \
  --candidate "$TESTED_SHA"

python3 "$RULES_DIR/tools/release-check.py" check --plan "$RUN_DIR/plan.json" \
  --candidate "$TESTED_SHA" --receipt "$RUN_DIR/deployment.json"
```

- `start` 固定远端身份、三个分支的 SHA、版本、环境与单元。每个单元重复传入 `--unit`。
  默认 `full` 需要包含集成基线。仅对已确认的热修或选发，分别用 `hotfix`、`selected`
  以及对应的独立源分支。两者仍须保留稳定基线并核对源分支的全部变更。
- `check` 输入已验证候选的完整 commit SHA。每次检查重新 fetch 并通过 ls-remote
  交叉核对。合入后使用实测的最终候选。Tag 必须指向该提交。保留快照与相邻的
  `plan.json.tag`，后者记录发布后观察到的 Tag 对象和稳定、集成分支最新提交。后续读回必须
  保留已观察到的历史，不依赖可能被 IDE 刷新的跟踪引用。恢复执行时复用原记录。
  新版本或因基线变化重新准备候选时使用新路径，
  原有版本先查已发布 Tag 和运行记录。禁止通过改快照或重复启动绕过检查。
- 检查与写入之间仍可能发生竞争。写入时依赖服务端分支保护与非强制更新，
  遇到拒绝或未知结果先查远端、已有任务和线上状态，禁止自动覆盖或重复部署。

| 输出 state | 退出码 | Agent 在授权内的下一步 |
| --- | --- | --- |
| `snapshot` | 0 | 仅表示快照已创建，准备并验证候选 |
| `merge` | 3 | 最新稳定分支尚未纳入该候选，按项目流程合入再查 |
| `tag` | 3 | 合入已核实，检查触发副作用后创建并推送 Tag，已有相同本地 Tag 就复用 |
| `verify_deployment` | 3 | 已核实远端 Tag。先查在途和已完成任务，必要时才触发部署，读回后传入回执 |
| `back_merge` | 3 | 部署证据匹配，向最新集成分支回灌，保留新提交，读回后带回执复查 |
| `closeout_pending` | 3 | 已验收，继续核实关联仓库和冻结资源 |
| `completed` | 0 | 已核对回灌、移交和明确保留项，按回执续查 |
| `verified` | 0 | 远端历史与传入回执一致，继续核对有效内容、跨仓同步和本项目收尾要求 |
| `blocked` | 2 | 暂停受影响的写入，按原因刷新、补验、恢复或处理范围冲突，不能报完成 |

`deployment.json` 由执行者根据本次原生 CI 和目标环境真实读回整理，以下字段值仅为格式示意。
构建和运行 SHA 都填完整值。所有发布单元都要提供真实运行 ID、探针证据、制品标识和状态。

```json
{
  "environment": "prod",
  "units": {
    "api": {
      "tag": "1.2.003",
      "build_sha": "<构建来源 SHA>",
      "runtime_sha": "<运行版本 SHA>",
      "artifact": "<不可变制品标识>",
      "running_artifact": "<线上读回的制品标识>",
      "run": "<构建或部署运行 ID>",
      "probe": "<健康检查记录>",
      "status": "passed"
    }
  }
}
```

工具核对来源、字段和对应关系，不能自行证明回执真实性或业务验收。发布源已被平台删除、
历史压缩、单分支、非 Git 制品、异构远端、环境无法提供这些字段、没有 Python 时，使用
平台原生记录证明同等事实并写明差异。若是远端漂移、同名 Tag 冲突、缺少部署或回灌证据，
不得借替代路径忽略失败。

## 可恢复的自动检查

入口为 [dispatch](../Workflow/dispatch.md) 和 [quality-loop](../Workflow/quality-loop.md)。
已有 runner 和项目策略优先。需要机器检查时，参考 [接口与示例](../tools/delivery-checks/README.md)。
触发了修复动作后必须再次核对真实结果，检查器通过只证明声明的范围。

### 环境与运行配置

0.5.6 的 GitFlow 检查器在目标仓库根自动发现项目自有的 `ai-harness/release-policy.json`。
未声明时沿用既有校验。安装器不创建或覆盖策略。一个最小示例为

```json
{
  "schema_version": 1,
  "environments": {
    "test": {"provider": "team-ci", "tagged_release": false},
    "production": {
      "provider": "direct-server",
      "units": {"api": {"test_job": "api-test", "capabilities": ["catalog-read"]}}
    }
  }
}
```

`start` 固定当前环境策略，`check` 在刷新远端前检查策略未丢失或改变。
`tagged_release: false` 的环境交由其项目原生测试流程处理。对已发布 Tag 的生产部署，
在实际部署之前和读回后使用同一份独立核验的 `--approval approved.json`，后一次同时提供
`--receipt deployment.json`。Tag 自动触发的项目应在平台真正放量前执行，不能绕过授权。
策略、批准清单和实际回执分开维护。

- 批准清单包含 `environment`、`provider`、`tag`、`tag_object`、`source_commit`、
  `tool_sha256`、`config_revision`、`previous_revision` 和本次 `units`。后面三个指纹使用
  64 位小写十六进制。每个单元的独立测试证据包含 `job`、`run`、`mapped_sha`、
  `tested_sha`、`runtime_sha`、`mapping`、`probe`、整数 `deploy_exit` 和 `status`。
  受测、运行及映射提交必须一致，部署退出码为零且状态为 passed。声明
  `require_core_sha: true` 时还要匹配 `core_sha` 与 `tested_core_sha`。
- 回执沿用上述部署格式，另含 `provider`、三个指纹及 `approval_sha256`。批准文件用 Python
  的 `json.dumps(obj, sort_keys=True, separators=(',', ':')).encode()` 规范化再计算 SHA-256。
  每个单元另含 `running_config_revision` 和 `capabilities`，后者逐能力记录 passed。
- 只有原生部署工具可以读回真实容器和业务探针。检查器验证给定证据的一致性，不能判断
  人工编造的回执。生产批准清单放在独立受控位置，不在代码仓内保存私有配置。

## 验证器

```bash
bash tools/validate-pack.sh
```

验证器覆盖：

- `VERSION` 与 manifest 一致；
- Workflow Core 保持规划、授权、验证、Review 和事实持久化五维独立；
- 场景 fixture 覆盖普通修改、共享契约、关键旅程、生产迁移、memory 和
  Git 写入；
- 全部 Skills 满足 `tic_capability.v1`；
- Orchestrator 保持有界兼容能力；
- bootstrap 幂等且保留 lock、adapter 和 shared memory；
- Codex 全局安装能渲染当前版本 Loader 和 wrapper；
- Shell 更新兼容 Bash 3.2 的空参数路径；
- Git 建议脚本保持只读，分支名和提交信息校验器覆盖统一策略。
- 检查本次版本元数据、安装后实际规则路径、内部引用、关键章节和历史模板升级。
- 可选验收工具的 Node 依赖可用时运行指纹、证据及自动修复测试。浏览器回放单独运行
  `npm run replay`，具体步骤见[验收工具说明](../tools/delivery-checks/README.md)。

PowerShell 存在时运行等价 fixture；不存在时输出 warning，不把静态检查
写成 runtime 通过。

## 工程责任与项目基线

执行责任和交付终点以 Workflow Core §1.0、§2.2、§5 为准，前后端实施要求以
Global-Rules/coding-rules.md §5.1 为准。adapter 工程基线链接已有规范、组件/主题、
后端契约、验证与交付入口；不另立统一技术栈。安装器只发现规范候选，事实与冲突
由 project-adapter-maintainer 按实际项目补齐。

刷新只更新可识别的 TIC 生成文件；自定义入口或受管块保留并报告，adapter 和
memory 原样保留。已有项目相对规则 fallback 不被本机覆盖抹去；新增本机路径
只放 gitignored 配置。代表项目验证通过后才推广，安装通过不等于业务已验收。

### 按单元选择验证路径

0.5.7 仅在项目采用 `schema_version: 2` 并在单元声明 `evidence_modes` 后增加新的可选路径。
未声明时仍须 `test_job`。旧版本和没有策略的项目维持既有行为。以下为可独立验证制品的单元示例。

```json
{
  "capabilities": ["catalog-read"],
  "evidence_modes": ["isolated", "test_job"],
  "test_job": "api-test",
  "isolated_checks": ["regression"],
  "candidate_checks": ["startup"]
}
```

- 采用原路径时保留上一节中的真实测试部署证据。不要伪造退出码。不同单元可以有不同策略。
- 隔离验证在批准单的单元记录中声明 `evidence_type=isolated`，要求 `status=passed`、非空的
  `run`、`mapping`、`probe`、映射提交 `mapped_sha` 和与发布提交一致的 `tested_sha`。
  单元 `checks` 以检查名称为键。每份原始报告有 `sha256`，摘要记录
  `base_revision`、`result=passed`、正整数 `tests` 及值为整数零的 `exit_code`、`errors`、
  `failures` 和 `skipped`。必需检查一项也不能缺，额外检查失败同样阻断。共享依赖仍需单独核实。
- `report_sha256` 是数组 `[scope, unit_name, record]` 的规范 JSON 摘要，编码与批准单相同。
  scope 取批准单的 environment、provider、tag、tag_object、source_commit、tool_sha256、
  config_revision、previous_revision。record 为去除 report_sha256 的单元记录。
- 运行回执的对应单元附带 `candidate_verification`，其 artifact、source_commit 和 report_sha256
  须绑定本次运行制品、发布提交和冻结的报告。checks 须逐项覆盖 candidate_checks 并记录 passed。
  实际环境的能力探针、配置、回滚、Git 终点校验继续执行。工具不代签，不能凭摘要证明报告来源。
