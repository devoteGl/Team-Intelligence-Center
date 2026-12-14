# Team-Intelligence-Center 轻量规则

规则版本：`{{TIC_VERSION}}`

## 规则源

若 gitignored `.tic-rules.local` 明确声明 `rules_source=local_config`，且
非空 `rules_dir=` 可访问并包含 `Workflow/core.md`，优先使用该分支无关的
本机规则源；否则按
`.tic-rules.lock` 的非空 `rules_path=`（项目相对路径）、`.tic-rules.local`
的 `rules_dir=`、开发者 Loader 的顺序定位规则源。
`Workflow/core.md` 是唯一 workflow 事实源。

## 使用入口

普通任务直接调查、修改和验证。从规则源的 `Workflow/core.md` §1 开始，
按当前任务事实读取适用章节。

编码前按 Core §1.2 核对 `ai-harness/project-adapter.md` 和本次相关项目规范，
定位现有实现和验证入口。工程复用与 UI 自审见 `Global-Rules/coding-rules.md` §5.1。
新增或实质改变界面/交互时按 Core §1.5 核对设计就绪，现成方法按 Core §3 选择。

受保护动作按 Core §2.2 核对授权。涉及 Git 写操作时读取
`Global-Rules/git-rules.md` 和项目约定。保留已有自定义规则、adapter、memory 和无关改动。
