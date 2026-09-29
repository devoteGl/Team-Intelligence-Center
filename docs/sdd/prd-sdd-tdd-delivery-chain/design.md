# PRD → SDD → TDD 执行与落档设计

状态：当前实现设计；承载版本：0.5.4；发布状态：未发布
需求来源：[TIC 研发链路 PRD](../../PRD/tic-workflow/prd.md)

## 现状与落位

基线为 0.5.3；当前工作区已有上下文、授权复用、验证和交接方面的未发布修订。
本次在这些修订之上增量修改，保留原有改动。

- `Workflow/core.md` 定义就绪条件、测试先行、追溯与 Review 问题处理。
- `Workflow/artifacts.md` 定义目录及唯一事实源；adapter 只记录项目实际位置。
- 现有 PRD、任务、验证和交接能力引用这些条件；不增加 SDD/TDD 总控 Skill。
- OpenSpec 使用项目本地可选 schema；其 `apply.requires` 检查四类前置产物。
- 本机 TDD 技能复用已确认测试边界，并允许通过测试后的范围内重构。

## OpenSpec 适配选择

隔离探针在 OpenSpec 1.7.0 的默认 `spec-driven` schema 下，仅写入 tasks.md，
`instructions apply --json` 即返回 ready。配置说明不能改变该依赖检查。
因此增加 `templates/openspec/schemas/tic-prd-sdd-tdd/`，执行前要求 proposal、
specs、design、tasks 齐备。继续复用 OpenSpec CLI、任务跟踪、稳定规格和归档。

该检查只证明产物存在。PRD 确认、设计质量、Red 失败原因、业务正确性和授权
仍由执行者对照来源核验，不能从 `ready` 或 `all_done` 推导。

## 目录与兼容

目录默认遵循 Workflow/artifacts.md。TIC 本身未接入 OpenSpec，使用既有
`docs/sdd/` 下的变更目录；业务项目已有自定义目录时保留并通过 adapter 映射。
bootstrap 仅改进新 adapter 的默认值及提示，已有 adapter 保持逐字节保留。
产品根优先复用 docs/PRD，存在根级 PRD 时复用 PRD；没有时声明 docs/PRD。
不生成无人消费的空执行文件或迁移历史档案。

## 验证

使用 stdlib unittest 运行临时项目 bootstrap 与真实 OpenSpec CLI fixture：
缺产物、只存在 tasks、完整未完成任务、任务全勾选、原有 adapter 保留和目录选择。
运行包校验、Shell 语法、JSON 检查、Skill 校验及本次增量 diff 自审。
真实 Agent 行为和业务项目 E2E 不由以上检查代替。
