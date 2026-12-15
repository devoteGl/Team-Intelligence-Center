---
schema: tic_capability.v1
id: project-adapter-maintainer
status: canonical
category: setup
activation:
  when:
    - 用户要求创建、补全、审计、迁移或修复 project adapter
    - adapter 与已确认项目事实冲突并影响当前工作
    - 首次接手缺少可靠项目地图，或已授权改动改变模块、仓库依赖、入口或验证命令
  not_when:
    - adapter 及其索引的文档仍覆盖当前结构和任务，没有需要同步的变化
    - 仅因为发现新代码或技术栈关键词
side_effects: local-reversible
artifacts:
  default: none
  when_needed:
    - ai-harness/project-adapter.md 的最小变更
requires: []
related:
  - code-investigator
  - project-governance-bootstrap
---

# Project Adapter Maintainer（项目适配维护能力）

## 技能用途

维护项目自己的命令、边界、artifact owner、验证和 Git 政策。adapter 是项目
事实的索引，不是比代码、CI 和用户确认更新的权威真相。

按 [Workflow Core](../Workflow/core.md) §1.2 和 §4.2 维护项目上下文；已授权任务
中的确定性结构事实可直接补齐，安装器保留旧文件不等于旧内容已核实。

## 事实优先级

1. 用户在当前任务明确确认的项目事实；
2. 可运行配置、CI、脚本、仓库结构和当前验证证据；
3. 项目规则与维护者文档；
4. 现有 adapter；
5. 模板默认值。

冲突时保留旧值并标记待确认，除非更高优先级证据足以修正。

## 方法

1. 选择 `create | enrich | audit | migrate | repair`，写清本次目标字段。
2. 只读取证明这些字段所需的文件；需要深查代码时，再单独判断是否使用代码
   调查方法，不自动级联。
3. 生成字段级 diff：`preserve | add | update | unresolved`。
4. 保留未知自定义段落、注释、ownership、memory 和非占位值。
5. 禁止写入 secret、token、个人绝对路径、临时端口或未经验证的命令。
6. 更新后核对路径存在、跨仓关系、源码入口与文档指向；命令只从实际配置/脚本
   提取，区分“命令已声明”与“本轮运行通过”，不为文档更新启动生产或迁移。
7. 涉及执行链路目录时读取 [产物规则](../Workflow/artifacts.md)，映射已有 PRD、
   唯一 SDD/任务载体、原生测试与 evidence/release roots；保留自定义目录。
   尚未创建的默认目录标为约定，不据此宣称产物存在或擅自迁移历史。

工程基线按 `Global-Rules/coding-rules.md` §5.1 补齐：现有规范、组件/主题、
请求与后端契约、数据不变量、验证及交付入口。只登记已核实路径和适用范围，
模板中的 discovery-required 不是完成态。未知产品选择留待裁决；可查技术事实
自行补齐。旧分级、脏改即停或重复审批与 core 冲突时记录来源和影响，保留项目
自定义内容；已确认的 TIC 旧模板可迁移，未知公司政策不自动覆盖。

## 项目专属约定

创建或维护项目 MD 时，执行者从已有规范及其链接、配置、脚本和用户决定核实
影响执行的特殊约定，写入 adapter 的“项目专属约定”或链接已有同义章节。
按项目实际选择开发、验证、交付、外部协作或资源生命周期等适用项，记录约定、
适用范围、依据、责任与权限边界及验证入口；补充或替代通用默认时说明原因。
详细规则保留在项目主来源，不复制到 TIC，也不另建并行权威文档。

自动探测负责发现线索，语义核实与已知约定的写入由接入执行者完成。文件名、
技术栈和仓库 owner 不能证明发布方式或发布权限；已有平台托管的资源沿用平台
职责。明确不适用的字段注明依据后省略，无法核实的字段标明缺口，只阻止依赖它
的动作；未查到特殊要求不等于已证明没有。源规范无法访问时保留链接与核实缺项。
接入结果区分“已登记约定”和“待核实线索”，不能仅交付空表便宣称适配完成。

## 最小项目地图

- 项目/仓库职责、父子或外部集成关系；同名仓库的不同 checkout 分开说明。
- 一级功能模块、关键入口、公共能力、依赖方向与不可跨越的边界。
- 架构/领域/决定、产品基线、当前计划、契约、样本、验证和运维的主事实源链接。
- 结构核验日期、证据来源和未确认项；工作树事实不自动代表已交付或已部署。

优先在现有 adapter 的“项目上下文索引”和“模块地图”补充，已有详细架构时链接
对应文档。表内“待补充”只能表示缺口；影响当前编码的缺口补足前不声明上下文就绪。

常见字段包括项目根、子项目、build/test/lint、E2E runner 与安全数据策略、
artifact roots、PRD owner、Git profile、权威 remote、受保护分支、commit
message、分支/tag/回灌政策及发布登记位置。分别核对 `release_target`、`back_merge_target`、
`deployment_source` 与 `deployment_trigger`，从运行配置确认触发副作用，不把模板值当作实测结果。
测试与生产分开核对执行方、候选映射、运行配置历史、能力探针和回退边界。项目自有的 `ai-harness/release-policy.json` 只按已确认事实更新，普通刷新不得覆盖。只维护项目实际使用的部分。Git
字段缺失时先与 `Global-Rules/git-rules.md` 对照，不从当前所在分支反推政策。

界面验证接入分别维护探索工具与可重复 runner，链接浏览器/视口配置，核实启动、
就绪、冒烟、报告及 mock 边界。新字段只保护性补齐；自定义工具或非占位值保留。
具体字段参考 adapter 模板，方法见 `Skills/e2e-verification.md`；默认策略不证明
工具已安装或业务旅程已通过。
