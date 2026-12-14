# 0.5.4 验证与发布状态

状态：已发布。2026-09-29 将本轮规则与研发链路修订发布为 0.5.4。

## 版本与入口核验

- VERSION、manifest.version、package_id 和当前说明一致为 0.5.4；上一发布归档为 0.5.3。
- 已更新的 17 个项目入口及本机 Codex Loader 同步版本标识，逐文件确认仅有预期版本差异。
- 0.5.3 的历史发布/验证文件保持原始内容。
- release 分支为 `release/0.5.4`；使用无 `v` 前缀的 annotated tag `0.5.4`。
- 发布远端为 `gitee`、`github` 和内部 `origin`；远端 ref 读回记录在发布后证据中。

## 新鲜验证

- `bash tools/validate-pack.sh`：246 PASS、0 FAIL、1 WARN。
- 6 项 bootstrap/OpenSpec 运行 fixture 通过。
- `bash -n tools/validate-pack.sh`、JSON 解析和 `git diff --check` 通过。
- PowerShell 因缺少 pwsh 未做运行验证，保留 warning。
- [结构化结果](../../test-evidence/prd-sdd-tdd-delivery-chain/runs/20260921-082845Z-version-0.5.4/result.json)
- [完整包校验日志](../../test-evidence/prd-sdd-tdd-delivery-chain/runs/20260921-082845Z-version-0.5.4/validate-pack.log)

已有功能验证见 [研发链路证据](../../test-evidence/prd-sdd-tdd-delivery-chain/README.md)。
历史日志产生于版本编号前，保留原始基线与时间；本次版本改号不代表重新完成
真实业务验收，也不改变未验证的实际界面、服务与生产边界。

## 2026-09-29 发布证据

- 版本内容提交：`7eea9ffe87d366d4d6ef7140d4053e61b40e53aa`。
- `master` 发布提交：`50e58565e1dfcd007ca6b08a4e7fbf3b49d78477`。
- annotated tag 对象：`b1da47d608d0ca5202df82c2b1a9ca67ffd3c1ac`；解引用到
  `50e58565e1dfcd007ca6b08a4e7fbf3b49d78477`。
- `develop` 回灌提交：`737c1e85a673b8b7f956b961ec20f12be2c0f2b7`。
- `gitee`、`github`、内部 `origin` 的 `master` 与 `0.5.4` tag 均已读回并精确匹配
  上述发布提交和 tag 对象。
- `develop` 按既有发布策略推送到 `gitee` 与 `github`；内部 `origin` 本次用于提供
  业务工作区子模块可获取的 `master` 和 release tag，不扩展为集成分支镜像。
- 发布态复验：`bash tools/validate-pack.sh` 为 246 PASS、0 FAIL、1 WARN；唯一告警为
  本机缺少 `pwsh`，因此 PowerShell 运行 fixture 仍未执行。

## 2026-09-21 文档事实源与外部方法适配

- 在既有财务样例项目原位修复阅读入口、过期审批摘要和 ADR 替代关系；PRD 与业务代码未由本轮修改。
- TIC 产物规则补充 CONTEXT、ADR 的职责及受影响引用同步；版本由 0.5.4 承载。
- 规则包校验仍为 246 PASS、0 FAIL、1 WARN；6 项运行 fixture 通过。PowerShell 运行验证仍缺少 pwsh。
- 本机五个外部 Skills 已适配既有项目入口。四个通过标准 quick_validate；setup 的原有
  `disable-model-invocation` 扩展字段保持不变，其余字段通过隔离副本校验，原有 Codex 显式调用策略保持不变。
- 独立隔离验证覆盖：审查暂存/未暂存/新增文件并识别三处规格偏差；领域建模仅更新既有词汇表，
  没有创建第二套 CONTEXT/ADR。该证据只覆盖这两个样例，不代表真实财务业务验收或全部 Skill 场景。
- 修改前快照、完整差异、路径核验及隔离验证报告保留在本次本机任务审计目录，不随规则包分发。
