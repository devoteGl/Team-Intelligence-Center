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

## 接入实际项目

1. 宿主/CI 从已有需求和项目约定生成 contract，固定本次必需检查、验收编号及
   证据边界；`protected_inputs` 绑定需求/测试入口等独立预期，`inputs` 列出相关代码、
   配置、资源及依赖输入。文件范围要通过影响分析核实，指纹工具无法发现漏列文件。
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
重复 ID、缺证据、边界不符、版本变化均不能通过。`fixture`、`service`、
`cross-service`、`target-environment` 是不同证明边界，必须与 contract 一致，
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
用户决定、失效的独立预期和预算耗尽都会停止当前切片。返回 `deliver` 只表明列出的验收通过，
不能自动取得发布或写入权限。调用方仍需核对未列入的消费者与真实环境。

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

如果任务声明了 readback，execute 正常返回后仍须读回 confirmed。失败或未知时只允许核查状态。
计划在执行下游任务前和最终交付前重新检查已通过的输入、受保护预期和实际证据文件。
失效时记录 reverify，按原 repair_policy 预算重新调用 verify 及已有授权的修复处理器。
上游重验后下游的旧验收也会重做，即使修复后的文件字节与原来相同。已执行的 execute 不会重放。
没有相应处理器时记录所需动作；同一任务反复失效会用尽原尝试预算并停止。

浏览器回放在生成测试证据前先试启动无头 Chromium。启动失败时返回退出码 2，检查
`TIC_CHROMIUM_PATH` 或 Playwright 安装后重新验证。不能把启动器故障计入业务缺陷命中数。
