# 研发链路调整验证

状态：本地实现、工具验证与一个隔离 Agent 行为验证通过。未发布。
承载版本：0.5.4（未发布），以 0.5.3 为基线。历史日志保留执行当时的版本标记，
不回写旧证据；版本一致性复验见 [0.5.4 验证记录](../../releases/0.5.4/evidence.md)。
需求：[PRD](../../PRD/tic-workflow/prd.md)；设计与主任务：[SDD](../../sdd/prd-sdd-tdd-delivery-chain/design.md)、[tasks](../../sdd/prd-sdd-tdd-delivery-chain/tasks.md)。

## 验证记录

本次运行目录：[20260921-070659Z-package](runs/20260921-070659Z-package/checks.txt)，时间使用 UTC。

| 验证 | 结果 | 证据 |
| --- | --- | --- |
| 新 fixture 失败基线 | 6 项中 2 失败、3 错误；缺 schema、旧目录选择和缺落档入口 | [Red](runs/20260921-070659Z-package/red.log) |
| bootstrap 与 OpenSpec CLI | 6 项通过 | [Green](runs/20260921-070659Z-package/green.log) |
| 完整包校验 | 244 PASS、0 FAIL、1 WARN | [包日志](runs/20260921-070659Z-package/pack.log) |
| Shell、JSON、diff、TDD Skill | 通过 | [检查摘要](runs/20260921-070659Z-package/checks.txt) |
| 本次核对的实现状态 | 关键文件 SHA-256 | [文件摘要](runs/20260921-070659Z-package/reviewed-files.sha256) |

复现：在 TIC 根执行 `python3 tools/test-development-chain.py`、`bash tools/validate-pack.sh`。
fixture 仅在临时目录运行；OpenSpec 不存在时相关用例跳过并明确报告。

## 自审与边界

按任务开始时的工作区快照审查本次增量，而非将原有 31 个未提交文件都算作本次工作。
检查 PRD/SDD 就绪、TDD 预期来源、既有目录保留、双端安装器、schema 执行依赖、
证据等级与链接。旧 PRD 编辑器和工具指南的重复流程改为引用 Core。

OpenSpec ready/all_done 只证明 CLI 产物或勾选状态；这些结果不证明 PRD 已批准、
设计正确、Agent 真实遵循 TDD 或业务端到端验收通过。实际行为验证另记运行证据。
PowerShell 仅静态对照，缺少 pwsh 的运行验证保留 warning。
未执行业务项目配置迁移、全局 OpenSpec 升级、Git 写操作或发布。

## 隔离 Agent 行为验证

[前向验证及可运行 fixture](runs/20260921-070356Z-forward-tdd/README.md) 保存已确认
输入、两轮 Red/Green、补测、实现和差异。主 Agent 已读回、核验文件摘要并复跑
5 项测试。复用已确认边界且没有新提问；未将回归补测冒充测试先行。

## 验收项证据映射

| 验收项 | 对应证据 |
| --- | --- |
| AC-01/03 | Core §1.4、任务字段与场景的增量自审；PRD 确认与 SDD 就绪分开 |
| AC-02 | 本机 TDD Skill 校验及上述隔离 Agent 的真实执行记录 |
| AC-04 | Workflow/artifacts.md 和本次 PRD/SDD/tasks/evidence 实际布局；相对链接检查 |
| AC-05 | OpenSpec 三项 CLI fixture；缺前置 blocked、完整产物 ready、勾选 all_done 的边界 |
| AC-06 | bootstrap 三项 fixture；目录复用、自定义 adapter 保留、按需建目录 |
| AC-07 | 包校验、运行日志、文件摘要、自审和明确的未测边界 |

最终复验：[20260921-071029Z-final-package](runs/20260921-071029Z-final-package/result.json)，[完整日志](runs/20260921-071029Z-final-package/pack.log)。结果仍为 244 PASS、0 FAIL、1 WARN，6 项运行 fixture 通过。此前失败与通过记录继续保留。

OpenSpec 升级复验：[20260921-071814Z-openspec-1.13.1](runs/20260921-071814Z-openspec-1.13.1/result.json)。本机全局 CLI 从 1.7.0 升到 npm latest 1.13.1；版本与 npm 安装记录读回一致，6 项安装/schema 用例通过。未运行项目级 openspec update，也未迁移业务项目配置。

0.5.4 编号复验：[结果](runs/20260921-082845Z-version-0.5.4/result.json)、[日志](runs/20260921-082845Z-version-0.5.4/validate-pack.log)。246 项通过、6 项运行 fixture 通过；17 个入口及全局 Loader 的版本标识一致，历史 0.5.3 文件与 Git refs 保留。
