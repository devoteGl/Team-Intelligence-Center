# 产品与界面设计方法接入

本文件只索引外部方法及与 TIC 的接点。就绪、阻断与授权的唯一依据为
[Core §1.1、§1.5、§2.2](../Workflow/core.md)；不在 TIC 复制或重写社区 Skill。

## 按缺口选择

先读项目 adapter 指向的当前需求、组件/主题、视觉参照和审查证据。已有有效设计
或局部修补直接复用；需要方法时选一个主方法，补充方法只负责具体缺口。

| 当前缺口 | 首选现成方法 | 交给下游的证据与边界 |
| --- | --- | --- |
| 中等功能缺少角色、任务与验收表达 | PM Skills `user-stories` | 链接已有决定，补可观察验收；不按固定故事数扩大范围 |
| 新产品或重大变化缺少可决定的产品基线 | TIC `prd-author`；需要写作方法时选 PM Skills `create-prd` | 产品 owner 的决定与开放问题；方法产出不自动成为 CONFIRMED |
| 需要分析跨触点体验或真实用户旅程 | PM Skills `customer-journey-map` | 场景、触点与摩擦证据；生命周期图不代替页面操作/状态设计，推测不冒充访谈 |
| 既有操作型产品需要调整页面 | 项目组件与模式；按缺口选 `ui-ux-pro-max` 或 `design-system` | 先核对能力保留、任务流和恢复；设计库的推荐不能替代已确认行为 |
| 新页面缺少视觉方向或品牌表达 | Anthropic `frontend-design`，或项目已选定的设计 Skill | 形成可查看方案；创意权重服从产品任务，不给后台页面强加展示型首页 |
| 已有画面需要设计质量评审 | Anthropic `design-critique` | 目标、依据、用户影响和证据；严重性按 Core §1.5 解释，不按评分自动放行 |
| 既有 tokens/组件确有一致性或扩展缺口 | Anthropic `design-system` | 复用来源及必要增量；新增一个页面不自动触发全量系统建设 |

Figma、Stitch 等设计工具只是可选载体；项目已有有效设计工具项目或已落地前端
组件时，增量出图必须先读取现存画板与真实目标前端源码（含跨仓端）再延展，禁止
只看早期规划原型脱离既有组件库重画。本机或协作宿主已配置对应 MCP 时优先直连
或委派调用；无外部设计工具时再使用与项目真实样式一致的隔离可运行原型或有效页面
截图。Figma 操作手册见 [Figma 指南](figma-mcp-skills-guide.md)。

本轮选型的优点、限制、版本与最终理由见 [交付工具与 Skill 选型](delivery-tooling.md)。
设计检查失败后按 [检查与修复](../Workflow/quality-loop.md) 自动回到对应工作，
普通布局和状态修复由 AI 完成，重要业务/体验取舍才形成决定包。

## 接入约束

- 从宿主可用技能发现已安装版本；缺失时读取下表核验版本的上游原文及实际引用的
  资源，或在获准范围安装原版。保留原名、来源、版本及许可证，不伪装成 TIC 能力。
  保留包内相对引用；例如 Design 插件的 `CONNECTORS.md` 位于 `design/` 下。
- 将当前范围、有效基线、项目技术栈、可用工具、证据目标和授权一起交给所选方法。
  原方法的默认字体、框架、市场分析章节、状态数量和文件名按项目实际约束适配。
  技术工具前置按工具自身要求处理，方法建议与项目边界冲突按 Core §3.1。
- 复用项目 PRD/SDD/任务及设计位置。外部方法建议的 `PRD-*.md`、`PRODUCT.md`、
  `DESIGN.md` 或报告目录不自动成为第二事实源；产物按 [artifacts](../Workflow/artifacts.md)。
- `create-prd` 允许暂缺原型，`design-critique` 支持描述输入；这些方法输出分别保留
  其证据范围，仍按 Core §1.5 补足本次需要的界面状态与可视证据。
- 已确认事实直接传入，避免重复访谈。涉及重大产品取舍才请求决定；方法的阶段
  建议不自动新增人工审批。未决项只阻止依赖部分，原型不能冻结正式权限/API。
- 使用评审方法检查可见产物；不能只凭读了 Skill、创建了文件、截图存在或功能
  测试通过声称设计合格。外部写入、工具安装与多 Agent 仍遵守当前授权和宿主限制。

## 核验来源与选型

以下为 2026-11-10 读取的版本锚点，升级时核对激活条件、依赖和行为变化，再重放
受影响场景；星数和安装量只说明采用情况，不能代替本项目行为验证。

| 来源 | 核验版本与入口 | 来源记录与适用边界 |
| --- | --- | --- |
| PM Skills | [phuryn/pm-skills @ 9af7bfd](https://github.com/phuryn/pm-skills/tree/9af7bfd0bc47fdad43c2eaa7a43cd13918e7aaef)；`pm-execution/skills/{user-stories,create-prd}/SKILL.md`、`pm-market-research/skills/customer-journey-map/SKILL.md` | 产品方法按需选取；保留 TIC 的产品批准与事实归属 |
| Anthropic Frontend Design | [anthropics/skills @ 2c5958e](https://github.com/anthropics/skills/tree/2c5958ecac7cee2b583967a2c4981d0f4a75c579/skills/frontend-design) | 保留既有版本锚点；当前用于品牌或新视觉方向，操作型页面按上表选择 |
| Anthropic Design | [knowledge-work-plugins @ e605d8d](https://github.com/anthropics/knowledge-work-plugins/tree/e605d8ddbfb688da57dfaaceebd93f12a64ef1d3/design)；`skills/{design-critique,design-system}/SKILL.md` | 设计质量评审及必要的系统增量；保留插件资源路径 |
| Impeccable | [pbakaus/impeccable @ ec229b4](https://github.com/pbakaus/impeccable/tree/ec229b48547f24685ffb22aa51c462c5ae27908c/.agents/skills/impeccable)；4.8.2 的 `shape`、`critique`、`audit` | 可选深度方法；含 launcher、访谈、双 Agent 评审和持久报告约定，按需要及权限选择，不作为默认接管流程 |
| Vercel Web Design Guidelines | [agent-skills @ 1a2c79d](https://github.com/vercel-labs/agent-skills/tree/1a2c79d4e6c4a2283dc2c614b6538cbe1ed5ca62/skills/web-design-guidelines) | 实现检查的可选补充；它读取动态指南，运行时记录实际版本，不代替产品/视觉方案 |

本机已有 `ui-ux-pro-max`、`design-taste-frontend` 等方法时，也按具体缺口选用；
前者的设计系统推荐、后者的视觉与技术默认值须服从已有项目基线。不因工具名字
出现而叠加整套流程，不自动安装所有候选。TIC 安装器继续只管理自身规则与 wrapper。

## 全局发现与调用核验

用户授权全局安装时，使用宿主的 skill installer 安装选定上游版本，先检查同名技能
及配置，再验证原文指纹、许可证和相对引用。需要保留包布局时，可将原版放在独立
来源目录并通过宿主支持的技能链接发现；同一个技能保持一个全局入口，不改写其正文。

安装文件存在与宿主已发现分别验证。Codex 可用 `skills/list` 的 `forceReload` 对
目标项目检查名称、路径、启用状态和错误；再以隔离任务核对实际读到的 Skill 与
产物，覆盖需调用和可直接复用的情况。新增全局技能在后续轮次可用；发现失败时
先检查实际扫描路径和缓存，不为此重写用户配置。安装与推广证据由具体任务维护。
