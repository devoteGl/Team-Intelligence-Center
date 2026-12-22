# Git 协作标准

本文件是 TIC 的 Git 命名、基线与发布合并事实源。项目 adapter 可以声明经过
确认的例外；未声明例外时使用 `tic-gitflow-v1`。

## 分支模型

- `master`：可发布稳定分支，只接收 release、hotfix 或明确批准的紧急变更。
- `develop`：日常集成分支，普通任务分支的默认基线与合入目标。
- `feature/<slug>`：新功能，基于 `develop`。
- `fix/<slug>`：非生产紧急缺陷，基于 `develop`。
- `docs/<slug>`、`style/<slug>`、`refactor/<slug>`、`perf/<slug>`、
  `test/<slug>`、`chore/<slug>`、`ci/<slug>`、`revert/<slug>`：对应类型任务，
  基于 `develop`。
- `release/<version>`：发布准备，基于 `develop`，完成后合入 `master` 并回灌
  `develop`。
- `hotfix/<version>`：生产热修，基于 `master`，完成后合入 `master` 并回灌
  `develop`。

`slug` 使用 2–40 个小写 ASCII 字母、数字和连字符，可用工单号开头；使用具体
业务含义，不使用中文、空格、纯日期或 `project`、`misc`、`update`、`changes`
等泛化名称。版本分支使用无 `v` 的三段数字；默认补丁位补足三位，例如
`release/4.4.405`，项目已有 SemVer 历史或 adapter 声明 `semver` 时保留
`release/0.5.3` 形式。

`master`、`develop` 是受保护长期分支。普通任务不得直接在其上提交或推送。
若当前任务改动已位于长期分支，在基线与远端一致且改动范围唯一时，先创建
对应任务分支再暂存；基线落后、分叉或改动混杂时暂停并请求处理决定。

## Commit Message

首行固定格式：

```text
<type>(<scope>): <中文祈使句>
```

- `type` 仅允许 `feat`、`fix`、`docs`、`style`、`refactor`、`perf`、`test`、
  `chore`、`ci`、`revert`。
- `scope` 必填，使用小写 ASCII kebab-case，指向真实领域或模块，例如
  `settlement`、`payment-proof`、`admin-web`、`workflow`；不使用 `project`、
  `misc`、`general`、`update`、`changes` 等兜底词。
- subject 使用简洁中文祈使句，不超过 50 个字符，结尾不加句号。
- 有正文时，首行后空一行；正文每行不超过 72 个字符。
- 破坏性变更在 footer 使用 `BREAKING CHANGE: <说明>`。

示例：

```text
feat(settlement): 增加结算批次审批
fix(payment-proof): 修复待审核凭证可重复编辑
chore(workflow): 统一 Git 提交与分支策略
```

每个 commit 只表达一个可回滚意图。暂存使用显式路径，提交前核对
`git diff --cached`；本地配置、密钥、运行态文件和无关用户改动不进入提交。

## 写操作顺序

1. 解析权威 remote、当前分支、目标分支、基线、upstream 和待写 ref。
2. 在选择发布基线或创建分支之前，以及合并、推送、tag、部署和回灌前，执行
   `git fetch <authoritative-remote> --prune --tags` 或等价的受限刷新。先核对 fetch
   映射与 prune 范围，禁止覆盖本地分支、强制同步或清除本地 Tag。用 `ls-remote` 或平台
   读回真实 refs，刷新失败或结果不一致时不能用旧缓存代替。
3. 核对基线与远端同步、同名分支占用、工作树归属和恢复方式。
4. 分支名通过 `tools/validate-branch-name.*`，commit message 通过
   `tools/validate-commit-msg.*`。
5. 暂存显式路径并复核 staged diff；完成适当验证后提交。
6. 只推送当前任务分支并建立明确 upstream；普通任务不直接推送
   `master` 或 `develop`。
7. 每个写操作后用 `status`、`show-ref`、`merge-base` 和远端 refs 验证。

默认禁止 force push。确需改写未共享任务分支时，只能在用户明确授权具体 ref
后使用 `--force-with-lease`；不得 force push 长期分支或已发布 tag。

## 合并、发布与 submodule

实际发版或热修执行[发布流程](../Workflow/release.md)。即使用户没单独列举 Git 操作，
也要检查项目的合入、Tag、部署来源和回灌要求。只执行已有授权覆盖的动作。

- 合并、删除分支、tag 和发布必须有当前任务的明确授权。
- feature/fix 等任务分支合入 `develop`；release/hotfix 合入 `master` 后回灌
  `develop`。项目明确采用其他策略时，以 adapter 为准并记录例外。
- 默认在 `master` 的已验证发布 commit 上创建并推送 annotated tag，使用无 `v` 前缀和
  项目声明的版本格式。核对远端 Tag 对象和解引用后的提交，按该 Tag 锁定发布来源。
  已存在或已推送 tag 不得移动或覆盖。
- submodule 先在子仓库完成分支、验证、提交与推送，再在父仓任务分支更新指针；
  父仓提交必须记录所有子仓 commit，并执行父仓兼容性验证。

历史分支和 commit 不因本标准自动重写。历史修复、长期分支初始化或远端策略
调整属于单独的受保护动作。

### 发布候选完整性

把确认的变更、依赖、构建与迁移工具映射到本次候选，核对实际差异。候选须保留最新稳定
基线和本次发布源，整批发布还应覆盖冻结的集成基线。选发、热修按批准范围逐项核对，
不得自动带入无关改动。缺失时先整合再补验，排除项记录原因及去向。
发布源、稳定分支或回灌目标前进时按[发布流程](../Workflow/release.md)重新判断。

普通合并用 `git merge-base --is-ancestor <应包含的提交> <实际远端落点>` 验证历史，
再核对有效内容，防止冲突解决或后续 revert 丢失改动。项目明确采用 squash 或 cherry-pick
时核对 PR、实际补丁和测试等价证据，不能只凭提交标题或平台显示已合并。

### 临时分支收尾

核对项目要求的合入、回灌和跨仓同步后，分别检查本次临时工作树、本地分支和远端分支。
按项目保留策略与已有授权处理，仅允许回收范围明确、无独有改动、无占用、无未保存
文件或流水线引用的对象。部分发布不能推导整个源分支可删。删除前复核预期 tip，
处理后读回。未授权或条件不满足时保留并说明原因，长期分支、发布 Tag 和恢复材料保留。

按[登记与核验](../docs/release-lifecycle.md)保留每项资源的身份和冻结提交。仅回收已交接的专用对象。
无提交归属、任务仍占用、工作树锁定、忽略文件、冲突、部分发布或共享引用不明时保留并复查。
规则文件单列复核。不能因名称相似、补丁相似或已进入 Tag 就删除文件、分离工作树或强制覆盖引用。

有子模块时按[子模块工作树](../docs/release-lifecycle.md#子模块工作树)复核当前任务工作树、索引与实际验收提交。
只有全为空的未初始化占位目录可以通过自动检查。已检出、残留管理数据、隐藏文件、无法确认的指针及其他任务
仍在使用的依赖都要保留。不得为通过清理而执行 deinit、递归重置、强制移除或改写其他工作树。
