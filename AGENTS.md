# TIC 规则包维护

本仓库使用当前检出的 [Workflow/dispatch.md](Workflow/dispatch.md) 作为入口。
修改规则时以本仓库为准，不从本机已安装版本或其他项目反推团队约定。

- 通用工作流程维护在 `Workflow/`，能力正文在 `Skills/`。入口模板只负责定位与引用。
- 仓库、业务、个人路径和凭据留在各自项目或本机。生成的项目入口不得写入本机绝对路径。
- 安装与刷新改动需覆盖 Shell 和 PowerShell，使用临时目录验证标记区外的自定义内容、
  适配文件和记忆仍被保留。遵循 [贡献指南](CONTRIBUTING.md)，运行 `bash tools/validate-pack.sh`。
