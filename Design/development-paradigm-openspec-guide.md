# PRD → SDD → TDD 工具接合指南

执行就绪与授权以 [Workflow Core](../Workflow/core.md) 为准，产物位置以
[落档规则](../Workflow/artifacts.md) 和项目 adapter 为准。本指南只说明工具接合。

## 职责

| 责任 | 默认承接方式 | 主事实源 |
| --- | --- | --- |
| 产品目标、规则、验收 | TIC PRD 能力；按需借用需求澄清方法 | 已确认 PRD |
| 规格、技术设计、任务 | 项目已采用的 OpenSpec；无 OpenSpec 时复用 docs/sdd | 每个变更选择一个 SDD 载体 |
| 测试先行与实现 | 一套适用的 TDD 方法和项目原生 runner | 测试代码及执行证据 |
| 归属、授权、就绪与交接 | TIC Core 和项目 adapter | 相应规则、任务与证据 |

按可验收功能切片推进。已有 PRD/设计和测试边界可复用；SDD 不就绪时先补相关
设计。选用不同工具不改变就绪责任，也不自动授权发布、外部写入或新产品决定。

## 可选 OpenSpec 适配

本包提供 `templates/openspec/schemas/tic-prd-sdd-tdd/` 和
`templates/openspec/config-fragment.yaml`。不随 bootstrap 自动安装或覆盖项目配置。

1. 确认项目选择 OpenSpec，解析当前配置、adapter 和 schema 归属。
2. 在获准接入范围内，将该 schema 放到项目 `openspec/schemas/tic-prd-sdd-tdd/`。
   已存在同名目录时先检查差异，保留项目自定义内容，不递归覆盖。
3. 字段级合并配置片段；保留项目原有 context、rules、stores 及其他设置。设置
   默认 schema 前确认迁移范围；单个新变更可显式选择 schema，既有变更保持原元信息。
4. 使用已安装 CLI 验证，不隐式升级工具：

```bash
openspec schema validate tic-prd-sdd-tdd
openspec new change example-feature --schema tic-prd-sdd-tdd
openspec status --change example-feature --json
openspec instructions apply --change example-feature --json
```

`new change` 是项目写入，仅在已授权创建该变更时运行。上面的 example-feature
须替换为实际 change-id；验证器只在临时 fixture 中使用示例。

依赖为 proposal → specs → design → tasks；apply 明确要求四者存在。proposal
引用 PRD/AC，design 定义复用与测试边界，tasks 关联功能切片和证据。沿用 OpenSpec
自己的稳定规格、变更目录和归档机制，不复制到 docs/sdd 再建一套。

此依赖检查不能读取业务 owner 的真实意图，也不能证明测试通过。CLI ready
只表示前置产物齐备，all_done 只表示任务被勾选；执行者仍核对批准记录、设计
质量、Red/Green 结果和最终验收。归档依据实际证据和授权，不能只看 CLI 状态。

适配分别通过本机 OpenSpec 1.7.0 和 1.13.1 的真实 CLI fixture 验证；其他版本
需在项目环境复验。维护默认 schema 的兼容性，不因上游 main 文档变化自动改写在用项目。

## TDD 方法与其他社区工具

使用一套生效的 TDD 方法：Red 确认目标行为失败，Green 最小实现，适用时在通过
状态下重构。复用 PRD/SDD 中已有测试边界，只有新决定或扩域才询问。
测试预期来自已确认规则/独立样本。回归补测如实记录，真实旅程证据另行核对。

Superpowers、Matt Pocock Skills 等可提供具体方法；总控入口、自动外部写入、
无条件重新确认或固定全量测试要求仍按宿主与项目规则判断。TIC 不在安装时复制
第三方技能，也不为未使用的工具生成平行规格。

Spec Kit、BMAD 等可以作为项目显式选择的替代工具；采用前明确哪份 PRD/SDD/tasks
是主来源，并验证与 TIC 的边界。保留已有项目约定，迁移作为独立授权工作。

## 验证与维护

```bash
python3 tools/test-development-chain.py
bash tools/validate-pack.sh
```

上述命令在 TIC 规则源运行。fixture 检查真实 CLI 的缺产物/完整产物/任务完成
状态，以及 bootstrap 路径选择和保留策略。缺少 OpenSpec 时明确跳过相关 fixture；
这不代表 Agent 在真实业务任务中已经遵循研发原则。

参考上游：[OpenSpec](https://github.com/Fission-AI/OpenSpec)、
[定制 schema](https://github.com/Fission-AI/OpenSpec/blob/main/docs/customization.md)、
[Superpowers](https://github.com/obra/superpowers)、[Matt Pocock Skills](https://github.com/mattpocock/skills)。
