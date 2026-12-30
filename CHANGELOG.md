# Changelog

本文件记录 Team-Intelligence-Center 公开版本。版本详情见 `docs/releases/<version>/README.md`。

## 0.5.15 - 2026-12-30

- 在 `Workflow/core.md` §4.1/§4.2、`Skills/collaboration-memory-maintainer.md` 与 `templates/ai-harness/memory/` 新增项目级单页决策与验收活文档规范（`design-principles.md` 与 `project-goals.md`），要求在方案取舍、停调判定与发版把关前只读核对，起草/修订时建议经零历史上下文干净子代理盲测校准，并在 Left Shift 纠偏时同步删除或归档会误导后续 Agent 的过时原型/坏样本。

## 0.5.14 - 2026-12-29

- 在 `Workflow/core.md` §1.5 与 `Design/design-methods.md` 新增增量 UI 出图前置门禁：在既有产品上新增或调整设计图前，必须先核对真实目标前端仓源码（含跨仓 C 端/管理端）与项目既有设计工具画板（如 Stitch、Figma），禁止只看已被实现取代的早期规划原型凭空绘制装饰风草图；本机或协作宿主已接入对应设计工具 MCP 时优先直连或委派调用。

## 0.5.13 - 2026-12-29

- 修复 `turn-delivery.mjs` 启动级检查死锁：新建检查若因 `spawn` 错误（如 `ENOENT`/`EACCES`）或 POSIX 不可执行/未找到（退出码 `126`/`127`）未能启动，不再遗留无效 `check-*.json` 卡死 `Stop` 钩子；已有检查及真实测试失败仍严格拦截。
- `Stop` 阻断提示明确列出未覆盖最终状态或失败的具体检查名（如 `检查未覆盖最终状态（main）` / `原生检查失败（value）`），减少无效猜测回合。

## 0.5.12 - 2026-12-29

- 抽取共享回合验收内核 `turn-delivery.mjs`，新增 Antigravity `PreInvocation`/`Stop` 钩子适配及独立安装器 `install-antigravity.mjs`（管理 `~/.gemini/config/hooks.json` 的 `tic-delivery` 项）。
- 验收门禁与修复循环在相同输入下检测到“先失败后无修复通过”的偶发通过（flaky）时标记为 `unstable` 并路由至诊断，禁止直接放行。
- `tools/resolve-rules.sh` 新增只读诊断参数 `--explain`；工程基线与安装模板同步支持 `GEMINI.md`。
- 统一 `Skills/agent-session-protocol.md` 与项目模板的状态枚举，补充任务 ID、基线 commit SHA 及取消/撤销授权前的写域释放核对。

## 0.5.11 - 2026-12-26

- Codex 跨回合保留未完成目标，区分中间检查通过、目标完成和有明确原因的暂停。
- 当前路径受阻时，Agent 可在原授权、预算和约束内调整方法。暂停时保留恢复条件。

## 0.5.10 - 2026-12-26

- Codex 全局安装可选接入 `UserPromptSubmit` 和 `Stop` 钩子，按当前任务核验交付证据，保留已有钩子。
- 简化默认执行入口，集中列出待决问题。已有决定缺少依据时先补证，独立任务继续执行。
- 支持从原始需求核对验收覆盖。下游执行和交付前复查外部状态，续接时可复用仍有效的独立本地报告。

## 0.5.9 - 2026-12-22

- 核对临时工作树的子模块映射与指针。仅允许回收通过检查的未初始化空占位目录。
- 已合入的普通任务用 close-merge 单独验收。写入回执不确定时核对实际结果，不盲目重发。
- 在原预算内自动复验失效的输入和证据，上游修复后重新验证下游。浏览器回放增加启动检查。

## 0.5.8 - 2026-12-22

- 在 Git 共用目录登记任务、实际分支和工作树身份。按冻结范围核对 Tag 前置证据、跨仓版本、回灌和恢复点。
- 已授权且满足条件时仅快进回灌，按精确提交回收任务专用工作树与分支。保留项在下一次任务和发布时重新核对。
- 共用规则更新默认保留已接入项目的入口。修复 PowerShell 显式刷新参数绑定并验证个性化内容保留。

## 0.5.7 - 隔离验收候选

- 自主执行支持按依赖推进、独立阻塞、外部操作读回和最终输入复核。
- 发布检查器按单元校验证据来源。支持固定测试任务和显式启用的隔离验证，绑定原始回归摘要及候选制品。
- 保留旧环境策略、个性化入口、项目适配和记忆。未接入项目不会被强加环境配置。

## 0.5.6 - 2026-12-15

- 增加按项目、环境和发布单元选择交付方式的规则。
- 为声明运行策略的仓库增加测试版本映射、发布工具指纹、运行配置和能力回执检查。
- 没有声明策略的项目沿用原有检查，不自动安装环境适配或修改项目配置。

## 0.5.5 - 2026-12-14

- 增加按验收项执行的检查、修复、诊断、复验与停止规则，支持可选的原生报告核对和宿主回调。
- 补齐工程基线、产品与界面设计、跨仓集成、异常恢复、续接和重复缺陷预防。
- 将实际发版入口与远端刷新、合入、Tag、部署读回、回灌及收尾关联。
- 升级时按模板指纹识别受管内容，保留自定义文件、项目适配、记忆、本机扩展及已有相对路径。
- 统一 Worktree 规则定位，项目约定按仓库隔离，保留轻量全局入口。

## 0.5.4 - 2026-09-29

### Changed

- 明确 CONTEXT、ADR 与 PRD/SDD 的职责和替代关系，要求产品决定变化后同步
  受影响阅读入口；外部 Skills 复用现有事实源，不以默认目录缺失自动另建体系。

- 明确 PRD → SDD → TDD 的切片就绪、独立预期、测试先行与例外、上游失效和
  Review 问题处理；工具选择与人工审批仍独立判断。
- 新增研发产物目录规则：按产品、变更、验证运行和发布归属落档，保留既有目录；
  新 adapter 复用既有根级 PRD，安装器继续保护项目自定义内容。
- 提供可选 OpenSpec schema，执行前检查 proposal/specs/design/tasks；增加真实
  CLI 与 bootstrap fixture，明确产物存在、任务勾选和业务验收的证据边界。
- PRD 编辑器和工具接合指南引用统一 Core 与落档规则，移除旧模式切换审批、
  按行数确认、固定 PRD 骨架和失效工具流程。

- 补齐编码前项目地图/架构读取、方案落位与影响分析、需求到证据追踪、跨仓交接
  状态、业务样本、最小运行链路及事实同步要求；沿用既有文档与能力，不新增总控。
- adapter 维护覆盖首次上下文缺失及已授权结构变化；安装器的占位索引明确标为
  `discovery-required`，不能把文件存在当作项目梳理完成。
- 将受保护动作的授权复用与再次询问条件统一到 Workflow Core，明确当前任务
  授权跨轮有效，撤销时停止对应动作；仍需执行但授权缺失、歧义或扩域时等待决定。
- 通用规则、Orchestrator 与安装模板引用 core 的决策条件；Skill 引起暂停时
  说明实际文件、具体条款和适用事实。
- 验证以最终状态的证据覆盖为准，明确复用、重跑和停止条件，保留项目必需
  检查及关键旅程的证据要求。
- 长任务维护用户可见计划，途中纠正、状态询问和恢复保留最新目标、有效证据、
  剩余工作与授权；明确取消或替换时停止对应旧工作。
- 获准的多 Agent 协作按可独立验收的功能结果分工，明确共享文件 owner 与
  主 Agent 的整合责任；契约和仲裁前置按实际依赖或冲突触发。
- 区分相关项目记忆的只读查阅与显式维护、写入授权；易变事实重新核实，发现
  冲突先报告，不自动更新或晋升记忆。

[版本详情](docs/releases/0.5.4/README.md)

## 0.5.3 - 2026-09-03

### Added

- 新增 `tic-gitflow-v1` 仓库级 Git 标准，统一长期分支、任务分支、中文
  Conventional Commit、三位补零版本、annotated tag、回灌与 submodule 顺序。
- 新增 Shell / PowerShell 分支名和 commit message 校验器。
- 新增 canonical `prd-author`，为大型新产品、业务域和重大用户旅程建立可确认
  产品基线，并提供 `tic-prd-author` 全局 wrapper。
- 新增 `tic-prd-review` wrapper，使 PRD Review Checklist 可直接发现和调用。
- 新增 greenfield、已确认基线、稳定产品 UI Bug 和开发后规格漂移行为场景。

### Changed

- Git 建议、adapter 模板和 bootstrap 默认值改为同一标准，并显式禁止普通任务
  直接提交或推送 `master`、`develop`。
- PRD 生成提示词改为按需求形状组合的产品基线参考，不再强制固定八章或自动
  拆成 FE/BE 任务。
- 用户可见产品在持久实现前明确角色、主旅程、信息架构和关键状态；PRD 确认前
  只允许调查、原型和可逆技术探针。
- PRD Review 增加实现反推需求、技术能力膨胀、局部测试冒充产品闭环等破坏性检查。
- 开发后 PRD Sync 只同步已批准行为；无批准证据的实现差异转为规格漂移待决。

[版本详情](docs/releases/0.5.3/README.md)

## 0.5.2 - 2026-08-10

### Changed

- 将 14 个 canonical Skills 收敛为独立、短小、按事实激活的方法能力，移除
  固定角色、阶段、报告模板和跨能力推荐链路。
- 收紧 15 个 Codex 全局 wrapper 的 `description`，先应用 `not_when`，不再因
  API、共享文件、开发完成或改动规模等关键词误触发。
- Git 授权改为复用当前任务中的明确授权；只有目标、远端、版本或影响不唯一，
  或动作扩大范围时才再次询问。
- Git 新鲜度检查聚焦权威远端，不再把 `fetch --all` 固化为通用要求。
- PRD、Changelog、Walkthrough、Release Handoff 与 session artifact 均改为
  消费者驱动，不再绑定固定目录或 SDD/TDD/PRD 套件。
- 兼容 alias 保持薄跳转，并声明在 `0.6.0` 移除；checklist、rule template 与
  subflow 在 manifest 中分开登记。
- 新增关键词形状的 non-trigger 场景、wrapper 触发面检查和 Skill 体积预算。

[版本详情](docs/releases/0.5.2/README.md)

## 0.5.1 - 2026-08-07

### Changed

- 用规划深度、执行授权、验证范围、Review 和事实持久化五个独立维度替代
  `direct`、`structured`、`guarded` 综合模式。
- 任务契约扩展为 outcome、boundaries、done、verification、authority。
- Superpowers 等外部 Skills 降为按需方法库，总控型 Skill 不再是项目入口。
- OpenSpec 明确为长期规格事实源；普通任务不自动创建 change，同一事实只
  保留一个主事实源。
- 验证改为贯穿执行的证据线；每次交付做 diff 自审，高影响变更按需独立
  Review。
- 清理 canonical 与兼容 Skills 中遗留的 CP 检查点和旧任务档位语义。

[版本详情](docs/releases/0.5.1/README.md)

## 0.5.0 - 2026-08-07

### Added

- 新增 `Workflow/core.md`、`Workflow/capability-schema.md` 和行为场景，
  建立 `direct`、`structured`、`guarded` 三模式的动作级决策。
- 新增 canonical `collaboration-memory-maintainer` Skill 和 Codex 全局
  `tic-collaboration-memory-maintainer` wrapper。
- 新增 `ai-harness/memory/` 共享项目记忆骨架，以及 gitignored 的
  `.tic/local/` 个人画像和候选模板。
- 新增有授权、有证据、分范围、可过期、可冲突处理的 Collaboration
  Intelligence Loop。

### Changed

- 全部 Skills 迁移到 `tic_capability.v1`，移除 metadata 级流程路由和
  默认调用链。
- `tic-workflow-orchestrator` 降为显式复杂规划和旧版迁移的兼容能力，
  普通任务不再经过统一入口。
- 产物改为消费者驱动；验证强度与执行模式分别判断；只有受保护动作暂停
  确认。
- 协作记忆改为显式 Capability，不再自动参与每个任务；检索和提取必须由
  用户要求或已确认的项目约定触发。
- Shell / PowerShell bootstrap 首次创建共享 memory，普通安装、刷新和
  升级逐文件保留已有内容，并将 `.tic/local/` 加入 `.gitignore`。
- Project Adapter 新增 `artifact_roots.memory_root`；历史对话分析必须得到
  明确授权，原始聊天、秘密、认证状态和个人敏感信息禁止落盘。

[版本详情](docs/releases/0.5.0/README.md)

## 0.3.0 - 2026-07-31

### Added

- 新增 canonical `e2e-verification` Skill 和 Codex 全局
  `tic-e2e-verification` wrapper。
- 新增按风险触发的 E2E Verification Gate，统一环境、认证、测试数据、
  核心旅程、证据、清理和 verdict 生命周期。
- `project-adapter.md` 新增 `verification.e2e` schema，并同步 Shell /
  PowerShell 首次生成器和保护性迁移规则。

### Changed

- `tic-workflow-orchestrator` 在 Verification phase 条件路由 E2E；
  consulting / micro 继续保持轻量。
- 项目原生可重复套件成为主要事实源；Playwright Test 是未指定 runner
  时的 Web 默认候选，MCP、Browser、Chrome 和 Computer Use 保持可替换。

### Fixed

- 修复重复 refresh `AGENTS.md` marker 时在文件末尾累积空白行的问题；
  Shell 与 PowerShell 写入逻辑同步，并新增字节级幂等回归。

[版本详情](docs/releases/0.3.0/README.md)

## 0.2.2 - 2026-07-27

### Fixed

- 修复 macOS Bash 3.2 在 `set -u` 下展开空 `CODEX_HOME_ARG` 数组，
  导致默认一键更新在刷新 Codex 全局 Loader 前退出的问题。
- 默认 Codex home 与显式 `--codex-home <path>` 现在使用同一刷新函数，
  不再依赖空数组参数拼接。

### Added

- 新增隔离的 Shell 更新回归，覆盖默认 preview、默认 apply 和显式
  Codex home 参数透传，不写入真实 Codex 目录。

[版本详情](docs/releases/0.2.2/README.md)

## 0.2.1 - 2026-07-27

### Fixed

- 普通安装、`--refresh` / `--force` 和一键升级不再覆盖已有 `ai-harness/project-adapter.md`。
- Shell 与 PowerShell 安装链统一使用显式 `--regenerate-adapter` / `-RegenerateAdapter` 执行有备份的完整重生成。
- 首次生成 adapter 时识别 `.gitmodules` 子项目和多仓工作区归属，避免把工作区误判成单项目。

### Added

- 新增 canonical `project-adapter-maintainer` Skill，支持 `create`、`enrich`、`audit`、`migrate`、`repair` 五种模式。
- 新增 Codex 全局 `tic-project-adapter-maintainer` 轻量 wrapper。
- 新增 adapter 保留、显式重生成、备份恢复和多仓识别的回归测试。

[版本详情](docs/releases/0.2.1/README.md)

## 0.2.0 - 2026-07-27

- 优化 Codex / GPT-5.6 下的自适应工作流和确认边界。
- 增加稳定、当前分支和指定 ref 更新路径。
- 统一默认 SemVer 策略并保留项目级版本策略。
- 将同线程原生 subagent 与跨线程审计 artifact 分层。
- 将会话快照改为跨任务、跨工具、长时异步或审计场景按需生成。
- 让 Git 建议优先解析项目声明的基线，UI 流程按当前环境能力路由。

[版本详情](docs/releases/0.2.0/README.md)

## 0.1.0 - 2026-07-27

- 首个 public preview。
- 提供 adaptive workflow、TIC Skills、轻量 bootstrap、规则发现和交付证据链。

[归档详情](docs/releases/0.1.0/README.md)
