# Team-Intelligence-Center Codex 全局 Loader

本文件只发现项目 TIC，不是项目 workflow 或总控入口。

默认规则源：`{{TIC_RULES_DIR}}`
规则版本：`{{TIC_VERSION}}`

## 解析与优先级

优先遵守当前项目更具体的 `AGENTS.md` 和用户指令。规则源按以下顺序解析：

1. 从当前目录向上定位项目根；若同级 gitignored `.tic-rules.local` 明确声明
   `rules_source=local_config`，且非空 `rules_dir=` 可访问并包含
   `Workflow/core.md`（以及 `Workflow/dispatch.md` 作为入口），优先使用该分支无关的本机规则源；
2. 否则读取 `.tic-rules.lock` 的非空 `rules_path=` 项目相对路径；
3. 否则读取 `.tic-rules.local` 的非空 `rules_dir=`；
4. 否则读取项目 `AGENTS.md` 的规则源说明；
5. 只有用户明确调用 TIC capability 时才用本 Loader 的默认规则源兜底。

未接入 TIC 的项目不自动启用 TIC。已接入项目以
先读 `<rules_dir>/Workflow/dispatch.md` 确定任务路由与决策维度；
深水区规则查阅 `<rules_dir>/Workflow/core.md`。

## 工作边界

- 普通任务直接调查、修改和验证，不调用默认 Orchestrator。
- 编码前按 `Workflow/core.md` §1.2 读取项目索引与相关架构，按 §1.3 核对方案
  落位和影响；缺失的确定性结构事实按 §4.2 增量维护。
- 规划深度、执行授权、验证范围、Review 和事实持久化分别判断。
- 研发按 core §1.4 核对 PRD/SDD 就绪、按 §2.3.2 执行 TDD；落档按
  `Workflow/artifacts.md` 与项目 adapter，不复制主事实或自动迁移目录。
- 长任务续接与途中纠正按 `Workflow/core.md` §2.1；获准的功能分工与整合按 §3.2。
- 大型新产品或重大用户旅程缺少已确认产品基线时，先使用 `tic-prd-author`；
  确认前只做调查、原型和可逆技术探针，不用实现反向定义需求。
- 用户可见产品在持久实现前明确角色、主旅程、信息架构和关键状态；稳定产品的
  局部 UI 修复仍直接执行并验证。
- Capability 先应用 `activation.not_when`，再只在用户明确要求或事实满足
  `activation.when` 时读取；关键词不触发，`related` 不授权也不自动级联。
- Superpowers 等外部 Skills 是按需方法库，umbrella workflow 声明不得覆盖
  项目的原生 outcome-driven 工作方式。
- OpenSpec 只在行为需要跨任务、跨项目或多人长期契约时使用。
- 不复制 TIC Skills，不覆盖 adapter、memory、自定义规则或未提交改动。
- 项目内旧 TIC Skill 镜像不得覆盖当前 capability；bootstrap 只移除可识别的
  TIC 旧副本，先备份，未知或项目自定义 Skill 保留。
- 不默认执行分支、提交、推送、合并、tag、发布、外部写入、生产、迁移或
  数据删除。
- 受保护动作按 `Workflow/core.md` §2.2 核对并复用已有授权，再次询问只针对
  尚缺决定的具体动作；Skill 指令冲突与暂停原因说明按 §3.1 判断。
- 验证按 `Workflow/core.md` §2.3 核对覆盖、复用和停止条件。
- 需求追踪、业务样本与运行链路、交接状态分别按 §2.1、§2.3.1、§3.3 判断；
  交付前按 §4.2 同步受影响事实源，样本或局部通过不关闭总体目标。
- 记忆读取与维护按 `Workflow/core.md` §4.1 分别判断，读取不自动授权写入。
- 没有新鲜验证证据不得声称完成；普通交付默认做完整 diff 自审。

规则源缺失时使用普通安全边界完成当前任务，不虚构 TIC 流程。
