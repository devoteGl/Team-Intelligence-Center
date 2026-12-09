# 研发链路产物落档

> **摘要：** 产物按消费者需要创建，不预生成空目录。PRD 按产品 ID、SDD/任务按
> change-id、证据按 run-id 落档，同一事实只选一个主位置。先解析项目 adapter
> 的既有路径；默认目录仅在没有约定时使用。完整规则见下文。

本文件定义目录与归属，执行条件以 [Workflow Core](core.md) 为准。创建或同步
PRD、SDD、任务、验证及发布材料时读取；普通任务的当前上下文仍可作为交付。

## 先解析归属

1. 从项目 adapter 找到 artifact owner、现有事实源和 `artifact_roots`。
2. 复用已有目录、命名和主文件；仅未建立约定时采用下列默认布局。
3. 跨仓工作由一个 owner 维护产品基线和共同任务；子仓保存自己的代码/测试和
   运行证据，并链接共同验收项，带仓库/ref/SHA。父仓不复制子仓整份报告。
4. 当前任务不包含迁移旧档案、重建既有 adapter 或写入共享记忆的隐含授权。

## 默认目录

```text
ai-harness/project-adapter.md                # 归属与实际路径索引
docs/
  PRD/<product-id>/prd.md                    # 当前产品基线，状态与确认依据写在文件中
  PRD/drafts/<change-id>.md                  # 仅已有基线的待确认修改草案需要时创建
  sdd/<change-id>/                           # 未使用 OpenSpec 时选择这个目录
    spec.md                                 # 需要独立技术行为规格时才创建
    design.md                               # 设计与关键取舍，引用 PRD/AC
    tasks.md                                # 唯一执行进度与追溯表
  test-evidence/<change-id>/
    README.md                               # 证据索引、验收结论和未覆盖项
    runs/<run-id>/                          # 每次验证的日志、结果、截图等
  walkthroughs/<change-id>.md                # 存在异步使用者时创建
  releases/<version>/README.md               # 实际发布范围、运行验证和恢复入口
openspec/                                   # 项目已采用 OpenSpec 时使用
  specs/<capability>/spec.md                 # 当前稳定规格
  changes/<change-id>/
    proposal.md                             # 变更理由、PRD/AC 引用和范围
    specs/<capability>/spec.md               # 本次规格增量
    design.md                               # 设计与关键取舍
    tasks.md                                # 唯一执行进度与追溯表
  changes/archive/<date>-<change-id>/        # 按项目所用 OpenSpec 的归档规则
```

OpenSpec 与 `docs/sdd/<change-id>/` 是两种替代载体，单次变更选择一个。测试代码
始终留在业务仓库原生测试目录；TDD 不要求额外的 TDD 设计文档。上述目录按消费者
需要创建，bootstrap 不生成空 PRD、SDD、证据或 release 套件。

`product-id` 使用产品/业务域的稳定名称；`change-id` 使用唯一、可读的变更名，
跨 PRD 草案、任务、证据、走查复用同一个值；重试不新建另一个变更。
`run-id` 使用时间戳加短描述（例如 `20260921-143000-cli-fixture`），保留时区，
同一次运行不覆盖历史失败；版本号只用于真实发布，不用发布日期猜测变更归属。
已有版本目录、根级 `PRD/`、平铺 SDD 或外部文档继续保留并映射到 adapter。

## 每类事实只维护一处

| 事实 | 主位置 | 其他位置如何使用 |
| --- | --- | --- |
| 用户目标、业务规则、验收标准 | PRD | 通过验收编号与链接引用 |
| 本次规格、设计与技术决定 | 选定的 SDD 载体 | 链接现有契约/ADR，避免复制 |
| 领域术语与职责 | 项目既有 CONTEXT / 领域文档 | 解释词义；业务流程与验收引用 PRD/规格，不另立规则 |
| 架构取舍及历史决定 | 项目既有 ADR / architecture | 标明提议、接受、部分替代或历史状态及依据；不作为当前进度副本 |
| 任务状态、依赖及 AC 对应 | tasks 或项目既有任务系统 | 证据页链接任务，不复制第二份进度 |
| 执行结果、环境、版本和日志 | evidence root | 任务链接对应运行记录 |
| 发布范围与运行态结果 | release registry | 引用实际变更、部署和验证记录 |

初始 PRD 可以在 `prd.md` 内以 DRAFT 演进为 CONFIRMED，无需复制一份“正式版”。
已有产品的待决修改可使用 draft；批准并合入基线后记录替代关系，旧草案不再作为
当前事实源。批准同步不自动授权代码、迁移或发布。

产品决定变化时，同步受影响的术语定义、ADR 适用说明、adapter 和阅读入口；保留历史
依据并明确替代范围，不从代码存在推导提案已批准。外部 Skills 先使用这些既有入口，
不得仅因默认文件名缺失就另建词典、任务系统或 SDD。面向开发者的入口先给当前业务
主线和相关规格，再按需要链接术语与架构；Review 核对实际源码、工作区差异和证据。

## 最小追溯与证据

持久任务在现有 tasks 中保留 PRD/AC、规格/设计、owner/依赖、实现/测试位置和
证据链接。可以用原有字段或简表表达，不再引入另一套状态文件。上游修改时将
受影响验收项标为待验或待决，指明哪些旧证据仍有效。

证据索引声明：验收范围、对应 ref/SHA 或工作区差异、环境/输入、命令、实际
结果、运行文件、Review 处理及剩余缺口。Red/Green 记录须能说明真实失败原因；
CLI 的 ready、任务全勾选或 schema validate 只证明各自检查范围。

重复运行追加到新的 run 目录；索引链接最新适用证据，并保留失败与替代原因。
日志仅保存相关且脱敏的内容；认证状态、密钥、真实个人数据使用本地受控路径，
不因 evidence 目录存在就进入版本控制。

归档前核对声明与证据、未完成项及批准记录。OpenSpec archive 只归档变更，不
证明已发布；归档后更新发生移动的引用，保留原 `change-id`，不复制已完成目录。
