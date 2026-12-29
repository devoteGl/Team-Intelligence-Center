# 项目适配说明模板

bootstrap 只在首次接入时基于目标项目生成 `ai-harness/project-adapter.md`。现有文件归项目维护，普通安装、刷新和升级不得覆盖；创建、补全、审计、迁移或修复应使用 `project-adapter-maintainer`，并保留非占位内容、自定义章节与本地决策。本模板仅作为缺失文件时的兜底参考。

## 项目画像

- 产品 / 服务：
- 主要用户：
- 技术栈：
- 主要入口：
- 部署目标：

## 项目上下文索引

结构状态：`discovery-required`。占位文件只证明入口已创建；编码前按
`Workflow/core.md` §1.2 核实仓库关系、模块职责和下列主事实源。

| 用途 | 主事实源 | 使用时机 |
| --- | --- | --- |
| 架构与领域 | 待核实 | 编码前读取相关边界与复用能力 |
| 产品基线与当前计划 | 待核实 | 需求、任务、AC 和最新决定定位 |
| 共享契约与交接 | 待核实 | 跨模块或跨仓修改前 |
| 样本与验证 | 待核实 | 确认独立预期、测试入口和证据等级 |
| 运行与恢复 | 待核实 | 首次接线、配置或运行边界改变时 |

## 工程基线

状态：discovery-required。仅为事实索引，读取适用的项目规范后逐项核实；未找到的
技术事实先调查，未确认的产品决定按 core §2.2 处理。通用要求见规则源
`Global-Rules/coding-rules.md` §5.1，执行责任与交付终点见 core §1.0、§5。

| 领域 | 项目主来源 / 入口 | 适用范围与检查 |
| --- | --- | --- |
| 已有编码规范 | 待核实：AGENTS / CLAUDE / GEMINI / CONTRIBUTING / 项目文档 | 先读取与源码相符的主来源，保留公司约束 |
| 前端组件与主题 | 待核实 | 组件、tokens、布局、请求、表单、分页与返回状态 |
| 后端与数据 | 待核实 | 分层、API、鉴权、事务、迁移、幂等、查询与重试边界 |
| 验证与样本 | 待核实 | 原生测试、实际入口、关键状态、数据不变量与平台矩阵 |
| 交付与收尾 | 当前任务授权及项目发布约定 | 目标 ref/环境、制品、运维归属、迁移和临时资源 |

已有非空规范由其原文件维护，此表只链接，不复制；模板默认值不授权发布或采购。

## 设计上下文

按 Core §1.5 核实适用项；无界面时标为不适用，未知来源先调查。现成设计方法
见规则源 `Design/design-methods.md`，此处只链接项目事实，不预设工具或另建设计系统。

| 用途 | 主来源 / 版本 | 适用范围 |
| --- | --- | --- |
| 产品与设计基线 | 待核实：需求、任务流、组件与 tokens | 当前角色、任务和状态；确认依据 |
| 视觉载体与预览 | 待核实：现有页面、原型或设计稿 | 实际入口、版本、视口与运行方式 |
| 设计评审证据 | 待核实：任务记录或既有证据位置 | 已检查状态、未决问题及复验范围 |


## 自动验收与修复接合

按实际项目补足已有来源，普通刷新保留现有 adapter。规则源的
`Workflow/quality-loop.md` 提供检查方法，`Design/delivery-tooling.md` 提供选型。

| 用途 | 项目主来源 / 入口 | 约束 |
| --- | --- | --- |
| 相关能力与旅程 | 待核实：已有需求、实际入口及回归 | 改版能力去向、离开重返、跨入口状态 |
| 质量与评估 | 待核实：原生测试、设计正反例和审查 | 预期独立于实现；实际画面与结果 |
| 运行控制 | 待核实：宿主或原生 CI、预算与恢复策略 | 报告绑定最终版本；不会自动授权发布 |

可查技术入口由接入者调查，不要求用户填写技术模板。持续无人值守依赖真实
运行服务；缺少 runner 时不宣称已实现自动调度。

## 项目专属约定

接入执行者按规则源 `Skills/project-adapter-maintainer.md` 的“项目专属约定”核实
并填写实际差异；已有同义章节或详细规范以链接承接。只记录适用项，注明补充或
替代通用默认的依据；未核实的发布方式、执行权限和保留策略保持未知。

| 约定及适用范围 | 主事实源 / 依据 | 执行责任、权限边界与验证入口 |
| --- | --- | --- |
| 待核实 | 待核实 | 待核实 |

## 项目关系与产物归属

请按真实情况维护。父工作区、多子项目、独立项目或多仓联动时，AI 以这里的归属为准；未确认项写“待确认”。

```yaml
artifact_ownership:
  owner_type: project # workspace | project | subproject | external
  owner_id: "待确认"
  parent_workspace: ""
  child_projects: []
  related_repositories: []
artifact_roots:
  sdd_root: "docs/sdd" # 已采用 OpenSpec 时使用 openspec/changes
  tdd_evidence_root: "docs/test-evidence"
  prd_root: "docs/PRD"
  prd_draft_root: "docs/PRD/drafts"
  walkthrough_root: "docs/walkthroughs"
  memory_root: "ai-harness/memory"
verification:
  e2e:
    policy: risk-based # disabled | risk-based | required
    runner: project-native # project-native | playwright-test | api-suite | manual-assisted | 待确认
    exploration_provider: host-native # host-native | project-native | playwright-cli | playwright-mcp | midscene | manual-assisted | 待确认
    exploration_command: ""
    environment: "待确认" # local | test | staging | external | 待确认
    start_command: ""
    readiness_command: ""
    test_command: ""
    smoke_command: ""
    browser_config_path: "" # 项目相对路径；浏览器与视口以该配置为准
    mock_policy: "待确认" # none | ui-only | mixed | 待确认
    mock_scope: []
    base_url: ""
    test_root: ""
    evidence_root: "docs/test-evidence"
    report_path: "" # 项目相对路径；原始报告需脱敏再进入证据目录
    auth_mode: "待确认" # none | fixture | storage-state | interactive | external | 待确认
    auth_state_path: ""
    auth_state_policy: local-only
    data_strategy: "待确认" # isolated | seeded | disposable | external | 待确认
    setup_command: ""
    cleanup_command: ""
    core_journeys: []
git_policy:
  profile: tic-gitflow-v1
  authoritative_remote: origin
  protected_branches: [master, develop]
  direct_commit_policy: deny
  direct_push_policy: deny
  force_push_policy: deny
  branch_name_policy: type-kebab-v1
  commit_message_policy: conventional-chinese-v1
release_ownership:
  owner_type: "待确认" # workspace | project | subproject | external | 待确认
  owner_id: "待确认"
  release_registry_root: "docs/releases"
  version_policy: independent # shared | independent | external
  version_format: three-digit-patch # semver | three-digit-patch | calendar | custom
  branch_strategy: gitflow # trunk | gitflow | project-defined
  feature_base: develop
  release_base: develop
  release_target: master
  hotfix_base: master
  tag_policy: no-v-prefix # preserve-existing | no-v-prefix | v-prefix | custom
  tag_type: annotated
  back_merge_target: develop
  deployment_source: tag # 正式发布来源，按项目确认的例外调整
  deployment_trigger: "待确认" # tag-push | manual-pipeline | external，按实际流水线核实
```

E2E 字段为空或为“待确认”时表示尚未从项目证据确认，不是要求 AI 猜测命令。`auth_state_path` 只能记录项目相对路径，`auth_state_policy=local-only` 要求认证状态保持本地并 gitignored；现有 adapter 升级时使用 `project-adapter-maintainer(mode=migrate)` 保护性补齐。

`exploration_provider` 记录探索与排查工具，`runner` 记录可重复套件；默认值仅表示
选择策略，工具是否可用须核实。命令从项目实际入口提取，浏览器与视口链接配置，
mock 范围随证据披露。工具选择和回归形成方法见规则源 `Skills/e2e-verification.md`。

## 执行链路落档

落档规则以解析出的规则源 `Workflow/artifacts.md` 为准；已有目录通过上面的
roots 映射，保留自定义位置。PRD 按 product-id、SDD/任务按 change-id、证据按
change-id/runs/run-id、发布按版本组织；OpenSpec 与 docs/sdd 选择一个主载体。
跨仓产品基线与共同任务指定唯一 owner，子仓链接验收项并保留自己的运行证据。
目录按需要创建，路径声明不等于已有有效基线、设计或验证。

## 常用命令

```bash
# 安装依赖

# lint

# 类型检查

# 测试

# 构建
```

## 可选工具

| 工具 | 默认启用 | 用途 | 限制 |
| --- | --- | --- | --- |
| rtk | false | 只读、高噪音、幂等命令的输出压缩 | Git Flow、迁移、生产、破坏性操作和失败调试使用原生命令或 raw 输出 |

项目如需启用 rtk，应在本文件或项目规则中显式改为 `true`，并确认团队环境已关闭 telemetry。

```yaml
rtk_enabled: false
rtk_native_only:
  - git push/merge/cherry-pick/rebase/tag/reset
  - release/hotfix/tag/back-merge
  - migration/schema/data-repair
  - production deploy/rollback/destructive-ops
```

## 模块地图

| 功能或模块 | 路径 | 职责与依赖边界 |
| --- | --- | --- |
| 待核实 | 待核实 | 按真实模块补齐，不按技术层占位宣称已完成梳理 |

## Agent 会话协议

如项目需要多 agent 独立会话或异步执行，使用 `ai-harness/agent-session-protocol.md` 和 `.tic/agent-runs/` 记录运行态。目录名面向用户可读；`run_id`、`agent_id`、`session_id` 只用于机器追踪。

## 风险边界

列出需要额外谨慎、人工确认或回滚方案的区域：

- 认证 / 权限：
- 支付 / 资金：
- 数据迁移：
- 生产配置：
- 外部集成：

## 本地决策

记录未来 AI 会话必须延续的项目级决策：

-
