# 验收证据接合器

将原生测试/审查报告接入“覆盖与版本核对 → 修复或交付”循环。Ajv 负责结构，
Playwright Test 负责历史机制的真实浏览器回放，axe-core 负责样例可访问性检查。
运行规则见 [quality-loop](../../Workflow/quality-loop.md)。这是可选工具，不是 TIC 安装前置。

## 安装与运行

在本目录执行（Node 20 或以上）：

```bash
npm ci --ignore-scripts
npm test
npx playwright install chromium
npm run replay
```

已有适用的 Chromium/Chrome 时，可用 `TIC_CHROMIUM_PATH` 指定可执行文件，省去
浏览器下载。本轮使用该方式；路径属于本机环境，不写入项目默认配置。
`npm run replay -- <输出父目录>` 可以指定证据位置，每次创建新目录，不覆盖旧运行。
回放只访问 loopback，测试服务及临时业务数据在每例后清理，保留原始报告和截图。

## Codex 回合验收

从可信的固定版本安装，要求 Node.js 20+、Git 和支持钩子的 Codex。在规则包根目录执行：

```sh
npm ci --ignore-scripts --prefix tools/delivery-checks
bash tools/install-codex-global.sh --with-delivery --dry-run
bash tools/install-codex-global.sh --with-delivery
```

PowerShell 对应 `./tools/install-codex-global.ps1 -WithDelivery`，预览加 `-DryRun`。
通过 Codex 的 `/hooks` 核对并信任用户层新增的两条命令，再启动新回合。更新规则目录时
显式带上相同选项以更新钩子。卸载这两项可用
`node tools/delivery-checks/install-codex.mjs --remove --codex-home <Codex目录>`。
安装器保留其他钩子，遇到手改或重复定义会停止。信任由 Codex 管理。

1. `UserPromptSubmit` 在接入 TIC 的目录记录工作区指纹，并将本轮验证命令前缀交给 Agent。
   使用 Codex 提供的启动目录，遇到子仓边界停止查找。既有脏改属于起始基线。
2. 改动后 Agent 在普通工具权限内运行 `node <codex.mjs> verify <本轮ID> [检查名] -- 程序 参数`，
   例如在前缀后接 `unit -- node --test tests/price.test.mjs`。每项使用独立名称，重试保留目录和命令。
   钩子不执行项目提供的测试脚本。涉及多个仓库时逐仓验收，先在相应项目根启动任务。
3. `Stop` 核对指纹、退出码和已登记目标。单步检查最多自动续做两次，已登记目标最多八次。
   同一缺口连续两次没有新证据会停止并报告未完成。只读问答无需登记。

### 自主任务如何收尾

Agent 从钩子取得本轮 ID，用 `node <codex.mjs> goal <本轮ID> start` 从标准输入接收 JSON。
先从用户要求和外部验收依据确定终点。以下示例要求检查下载内容与显示结果：

```json
{"outcome":"导出完整记录并核对下载内容","scope":"本地测试数据","checks":["download","display"],"targets":{"download":{"missing":{"max":0}}},"budget":{"unit":"分","limit":500,"spent":120}}
```

用同一 ID 执行 `verify`。每个最终检查名必须有本阶段的新鲜成功回执。阶段检查另取名。
可选的 `targets` 按检查名定义指标上下界，原生检查程序把实测值（如 `{"missing":2}`）
写到进程环境变量 `TIC_METRICS_FILE` 指定的临时文件。缺值要求补验，越界要求调整方案。

换方法时，`goal <本轮ID> step` 接收以下结构，路线按优先级排列：

```json
{"method":"单页导出","finding":"超过一页时丢行","spent":120,"routes":[{"name":"逐页核对","allowed":true,"cost":0}]}
```

程序跳过未授权、未知费用、超额和已尝试的方法。Agent 复核实际权限后执行返回的路线，更新累计
支出并重跑终验。金额采用同一整数最小单位，计入已承诺费用。未登记预算只选择零成本路线。
钩子读取声明和回执，不能代替平台的真实扣费限制。状态、方案和目标只作为数据，不作为执行授权。

确无可执行动作时，传空 `routes` 和 `stop`，含 `kind`、`reason` 和 `evidence`。类型支持
`decision`、`permission`、`external`、`budget`、`exhausted`。最后一种还要给 `stop.check`，
用该名称验证排除依据。仍有独立路线时先做，阻塞消除后在后续 step 给出 `resolvedBy`。
暂停和达到上限都保留未完成状态。后续同会话同项目用 `status` 查看，`resume` 接续并复核范围；
明确继续的短指令可自动接续，查询进度不重启。用户明确取消时用 `cancel`。目标、范围、预算和
简短进展保存在本机临时目录，避免填写凭据或原始素材。清理临时目录后按原计划重新取证。

回执在系统临时目录按会话、回合与目录隔离，记录路径、指纹、退出码和重试状态。测试进程可将
临时报告写到环境变量 `TIC_EVIDENCE_DIR` 指向的目录。下次同会话提交时清理上次已判定的回合，
以便其他钩子要求续做时仍能复核。需要保留的运行证据另用项目约定的路径。
Git 项目检查已跟踪和未忽略的新文件，普通目录递归检查，跳过常见依赖和缓存；使用文件元数据检测
变化。并发编辑和测试写入源码会触发重验。子模块内部、忽略文件、其他工作树、外部服务和业务语义
仍需独立证据。运行器只证明指定命令在对应状态上执行成功，不能判定命令是否足以证明目标。
宿主故障、禁用、尚未信任或不支持钩子时，按项目原生流程验收。参阅 [Codex 钩子](https://learn.chatgpt.com/docs/hooks)。

## Antigravity 回合验收（可选薄适配）

Antigravity 与 Codex 共用 `turn-delivery.mjs`、`goals.mjs` 和 `gate.mjs` 共享内核，
仅通过 `antigravity.mjs` 适配 `PreInvocation`（仅在 `invocationNum == 0` 触发）和
`Stop`（仅在 `NO_TOOL_CALL` 时校验，返回严格 protojson，不阻塞用户取消、错误或调用上限）。
安装或卸载 `~/.gemini/config/hooks.json` 中的独立命名钩子 `tic-delivery`（保留其他命名钩子，遇到手改会停止）：

```sh
node tools/delivery-checks/install-antigravity.mjs --dry-run
node tools/delivery-checks/install-antigravity.mjs
node tools/delivery-checks/install-antigravity.mjs --remove
```

可用 `--config-dir PATH` 指定其他配置目录；`verify` 与 `goal` 用法与 Codex 回合验收一致。

## 接入实际项目

1. 宿主/CI 从已有需求和项目约定生成 contract，固定本次必需检查、验收编号及
   证据边界；`protected_inputs` 绑定需求/测试入口等独立预期，`inputs` 列出相关代码、
   配置、资源及依赖输入。文件范围要通过影响分析核实，指纹工具无法发现漏列文件。
   有独立的验收编号时，直接用原清单填入可选的 `required_coverage`，例如 `["AC-1", "AC-2"]`。
   由工具核对每项是否落在某个 `checks[].covers` 中。此清单从原始要求取得，由检查自身反推会漏检。
2. 测试开始前取得输入指纹。执行原生 runner，从真实报告导出各项结果、覆盖与
   证据文件。`replay.mjs` 演示 Playwright JSON 接合；它不是任意项目的自动发现器。
3. 在同一受控 workspace 中核对最终状态：

```bash
node /path/to/TIC/tools/delivery-checks/gate.mjs contract.json report.json /path/to/workspace
```

退出码 0 表示列明验收在记录范围内通过，1 表示未通过，2 表示调用/文件解析失败。
可选第四个参数是按时间排列的既往 verdict 数组，用于重复失败和预算路由。
JSON 格式见 [schemas.json](schemas.json)，完整样例由回放在输出目录生成。

4. 宿主读取 `next_action`：`repair`、`reverify`、`resolve-environment`、`request-decision`、
   `diagnose`、`stop-and-report` 或 `deliver`。它负责实际执行、状态续接和预算；
   此 CLI 不启动 Agent、不修改业务代码、不执行报告内命令、不授予发布权限。

checks 均为本次必需项，不适用检查在 contract 确定时说明并排除。跳过、缺项、
重复 ID、缺证据、边界不符、版本变化均不能通过。同一检查在同一输入指纹上先失败、
未改输入而重跑变绿时，记为 `unstable` 并路由至 `diagnose`（不放行 `deliver`），
须定位根因并修改代码形成新指纹后复验；环境恢复（`blocked` → `passed`）不受此限。
`fixture`、`service`、`cross-service`、`target-environment` 是不同证明边界，必须与 contract 一致，
不按数字高低推定某种检查可以替代另一种。

## 自动修复与续接

普通任务由 Agent 直接执行[检查与修复](../../Workflow/quality-loop.md)。有原生 runner 的项目可以
在可信宿主中调用 [runDelivery](loop.mjs)，不需要另起服务。每个任务或独立切片使用自己的
contract，跨端用独立的检查 ID，输入包括受影响的契约、客户端与服务端版本。

```js
import { runDelivery } from './loop.mjs';

const verdict = await runDelivery({
  root, contract, history,
  verify: runNativeChecks,
  record: saveAttempt,
  actions: {
    repair: fixLocalDefect,
    diagnose: investigateDifferentCause,
    'resolve-environment': recoverTestEnvironment
  }
});
```

上面的函数由调用方提供，参见[可运行测试](loop.test.mjs)。每轮先核对独立预期和源文件，
再将 `{attempt, inputs, contract_sha256}` 交给 `verify`。它执行真实检查并返回符合
`schemas.json` 的报告，保留原生证据，不能使用执行结束后重算的版本冒充测试起点。
`record` 在任何修复前保存判定、尝试序号与指纹。续接时传入同一 contract 的有序记录，
重验实际状态。不同目标、验收基线或预算变化要独立确认来源，旧记录保留。

未注册处理器时把缺口交还调用者，只有 `reverify` 可以直接重跑。检查器不会执行报告内命令。
验收前一次列出契约缺口。调用方只将 `kind=decision` 的未决问题集中交给人。
标为已决但缺 `basis` 的项归入 `evidence`，宿主先找回依据。缺验收映射归入 `coverage`。
后两者单独出现时返回 `reverify`，不在同一份缺项契约上空跑或执行写入。补齐后按新契约核验，
旧尝试保留在原契约下。返回 `deliver` 仅证明已列的验收通过，授权与实际消费范围仍由宿主核实。

## 可信边界

原生报告应由宿主/CI 收集并按项目控制保存，评估标准和运行控制的改动需要独立
依据。若执行者能同时任意改写 contract、测试、报告和验证器，本工具不能提供
防伪保证。哈希只验证一致性，不证明模型文字、截图或声称执行的测试是真的。
`kind=test` 要求 program 来源，`kind=review` 要求 model/human 审查记录，但来源字段
仍需可信运行系统保证。代码、报告和标准的保护不能靠它们自己声明。

`execution_authorized` 始终为 false，表示此工具从不签发执行授权；已有有效授权
由宿主单独判断。验收通过不消除数据恢复、费用、权限等边界。人接受的剩余风险
单独记录，本工具不会把豁免伪装成 passed。

## 历史机制验证范围

H1—H3 重建三种已知缺陷；S1—S3 是相邻验证反例；C1—C2 是正常对照。
同一组验收运行于缺陷 fixture 和修复 fixture，结果由 Playwright 生成；随后注入
验证后变更，检查旧证据失效。它证明这些检查能发现缺陷、接受修复并拒绝过期
证据，不能证明旧/新规则下的 Agent 自主表现或真实业务生产验收。

回放通过 `runDelivery` 执行。只有六个缺陷都被识别、两个对照均通过时，
预设处理器才会将测试目标切换到已准备的修复样例，复跑同一套检查。每次运行独立保存
输入指纹、Playwright 报告和判定。最后更改受测源文件，确认旧结果要求复验。
这项测试没有让模型现场编写业务补丁。[验证记录](../../docs/releases/0.5.5/evidence.md)
区分了模拟修复和业务环境验证。

## 多目标续接

可选的 `runPlan({ tasks, record, started })` 使用现有 runDelivery 契约。任务以 contract.id 标识，
requires 列出前置任务。宿主提供可信 execute、verify、必要的修复回调与逐步持久化的 record。
执行前校验依赖和授权。只有宿主确认 authorized 为 true 的任务才可调用 execute，报告没有授权能力。
读回未决写入时传入 started 中的任务 ID 以及 readback 回调。只有外部结果得到 confirmed 才继续校验。
执行异常时在本轮先读回，不重发未决写入。独立项继续，输入或证据文件变化导致相关任务重新验证。宿主保留预算、历史记录和外部操作标识。

返回的 `gaps` 按任务 ID 汇总契约缺口，包含尚在等待依赖的任务。执行进度仍看 `steps`。
有写入的任务声明了 `readback` 时，执行后、下游启动前和最终交付前都要读回 `confirmed`。
回调须可重复且只读。状态未知或失效时返回 `reconcile`，挂起依赖项，保留其他结果。
计划同步复查已通过的输入、受保护预期和实际证据文件。
失效时记录 reverify，按原 repair_policy 预算重新调用 verify 及已有授权的修复处理器。
上游重验后下游的旧验收也会重做，即使修复后的文件字节与原来相同。已执行的 execute 不会重放。
没有相应处理器时记录所需动作；同一任务反复失效会用尽原尝试预算并停止。

恢复一个没有前置依赖、所有检查均为 `fixture` 的任务时，宿主可随该任务的 `history` 传入
`previousReport`（末轮通过的原始报告）。核对报告指纹、契约、输入和证据后记录 `reused`，
不占用新尝试。写入读回条件仍适用。缺报告、证据变化或依赖真实服务时仍在原预算内验证，
预算耗尽记录 `stop-and-report`。

浏览器回放在生成测试证据前先试启动无头 Chromium。启动失败时返回退出码 2，检查
`TIC_CHROMIUM_PATH` 或 Playwright 安装后重新验证。不能把启动器故障计入业务缺陷命中数。
