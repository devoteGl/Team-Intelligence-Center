# Team-Intelligence-Center 轻量规则

规则版本：`{{TIC_VERSION}}`

优先遵守本文件 TIC 标记区外和适用子目录的项目约定。按任务查阅
`ai-harness/project-adapter.md` 中的模块、命令、环境与验证要求。
跨项目时分别核对，禁止套用其他项目的业务规则或命令。刷新时保留项目自定义内容。

已有本项目的规则源解析结果时直接复用。没有全局解析工具时按以下顺序定位，
候选目录须包含可读的 `Workflow/dispatch.md` 和 `Workflow/core.md`，以及入口引用的检查和发版规则。

1. Git 忽略的 `.tic-rules.local` 明确声明 `rules_source=local_config` 时，优先用其
   `rules_dir=` 绝对路径。仅当本工作树完全没有该文件或链接时，可从同一 Git
   公共目录的非裸主工作树读取符合上述条件的本机配置，不复制文件。
2. 使用 `.tic-rules.lock` 的非空 `rules_path=`，相对本项目根目录解析。
3. 再查本工作树 `.tic-rules.local` 的 `rules_dir=` 和项目自定义的规则源说明。

找到规则源后先读 `Workflow/dispatch.md`。按需查阅 `Workflow/core.md` §1 的上下文与设计
（Core §1.5）、Core §2.2 的授权边界。验收有缺口时按 `Workflow/quality-loop.md` 自动修复复验。
实际发版按 `Workflow/release.md` 执行。
无法定位时继续遵守项目约定，说明缺失的规则，不推断额外授权。
