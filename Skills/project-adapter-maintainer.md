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

## 最小项目地图

- 项目/仓库职责、父子或外部集成关系；同名仓库的不同 checkout 分开说明。
- 一级功能模块、关键入口、公共能力、依赖方向与不可跨越的边界。
- 架构/领域/决定、产品基线、当前计划、契约、样本、验证和运维的主事实源链接。
- 结构核验日期、证据来源和未确认项；工作树事实不自动代表已交付或已部署。

优先在现有 adapter 的“项目上下文索引”和“模块地图”补充，已有详细架构时链接
对应文档。表内“待补充”只能表示缺口；影响当前编码的缺口补足前不声明上下文就绪。

常见字段包括项目根、子项目、build/test/lint、E2E runner 与安全数据策略、
artifact roots、PRD owner、Git profile、权威 remote、受保护分支、commit
message、分支/tag/回灌政策及发布登记位置；只维护项目实际使用的部分。Git
字段缺失时先与 `Global-Rules/git-rules.md` 对照，不从当前所在分支反推政策。
