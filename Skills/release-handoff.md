---
schema: tic_capability.v1
id: release-handoff
status: canonical
category: handoff
activation:
  when:
    - 执行或接手实际发版、热修、上线时核验部署结果并提供回执
    - 变更需要由独立发布、运维、QA 或使用方部署、观察、回滚或接手
    - 多个变更组成一个需要统一发布边界的 release train
  not_when:
    - 本地交付无需部署或独立接手
    - 仅因为创建了提交、分支或 tag
side_effects: local-reversible
artifacts:
  default: none
  when_needed:
    - 发布消费者或审计要求持久交接记录
requires: []
related:
  - e2e-verification
  - git-flow-operator
  - delivery-walkthrough
---

# Release Handoff（发布交接能力）

## 技能用途

把可发布范围、操作步骤、验证、监控和回滚交给明确消费者。文件位置、版本
格式、分支策略和 tag 政策以项目 adapter 与仓库事实为准，不设通用模板。

实际发版或接手执行时先读[发布流程](../Workflow/release.md)，包括没有独立交接人的场景。
授权内自动推进，不能只写操作说明。仅请求交接材料时不执行上线。

## 方法

1. 确认 `release_owner_type`、消费者、环境、发布单位和事实源。
2. 列出范围、依赖、配置/数据变化、部署顺序和权限要求。
3. 定义 preflight、发布后验证、监控窗口、告警 owner 与停止条件。
4. 给出可执行回滚路径、数据兼容边界和不可逆步骤。
5. E2E gate 仅在重要旅程需要该证据时适用；记录实际 verdict 与剩余风险。
6. 按 [Workflow Core](../Workflow/core.md) §2.3.1 和 §3.3 分开记录材料送达、制品
   构建、目标部署、配置启用、运行健康、恢复及业务验收。预检尽早执行；本能力
   不因被读取而自动授权部署，缺项写明 owner 和下一步。
7. 按 [产物规则](../Workflow/artifacts.md) 引用本次 change-id、验收项、证据和
   未关闭问题；release 目录按真实版本，开发归档不等于部署或业务验收完成。

项目采用 tag 或发布登记时，可记录：

```yaml
release_owner_type: ""
release_registry_root: ""
release_tag: ""
tag_target_commit: ""
scope: []
deploy: []
verification: []
monitoring: []
rollback: []
evidence: []
open_risks: []
```

- 未采用 tag、SemVer 或发布目录的项目不创建这些字段。
- 已 push 的发布 tag 默认不可移动；修正应遵循项目既有版本政策。
- 规格、测试、产品文档和运行手册只报告项目实际拥有的落地状态，不强制
  生成 SDD / TDD / PRD 套件。
- 交接文档不能代替真实发布授权，也不能把 `blocked` 写成成功。

## 发版回执

成功、部分成功、失败和回滚均按实际结果收尾。默认直接在当前会话简报，复用已有登记，
不要求单独建文档或逐步通知。状态有变更新同一回执。每个环境和发布单元核对以下信息。

- **版本与部署**　实际远端合入提交、Tag 及目标 SHA、构建或流水线 ID、制品和运行版本。
- **结果与验证**　实际生效范围、必要健康检查、已验与未验业务。上线成功和业务验收分别判断。
- **分支与同步**　合并、回灌前后远端提交或等价改动证据，跨仓同步和临时对象的处理结果。
- **例外与恢复**　省略正常空项。发生异常时说明影响、恢复结果、未完成项、负责人和下一步。

正常时可压缩为一行，例如「生产 1.2.003 已上线，运行版本与 Tag 一致，健康检查通过，
已回灌 develop，详见发布记录」。没有相应证据不得使用该结论。
仍欠回灌时写「上线已验证，回灌待完成」并继续处理，禁止把转交或等待审批写成已合入。
