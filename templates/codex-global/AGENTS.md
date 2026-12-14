# TIC 项目发现

规则版本：`{{TIC_VERSION}}`。工具目录为 `{{TIC_RULES_DIR}}`。

优先遵守当前项目及子目录的 `AGENTS.md`。多项目任务分别查找规则、命令和验证要求。
仅在项目有 TIC 入口、`.tic-rules.lock`、`.tic-rules.local` 或用户明确调用 TIC 能力时启用发现。
用 `bash "<工具目录>/tools/resolve-rules.sh" "<目标目录>"` 定位规则源，已解析的同一项目可复用。
无结果或无 Bash 时按项目说明和工具目录的 `USAGE.md` §5 处理。只有用户明确调用 TIC
能力且项目没有规则源时，才用工具目录兜底。找到规则源后先读其 `Workflow/dispatch.md`。
