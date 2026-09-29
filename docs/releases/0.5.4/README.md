# Team-Intelligence-Center 0.5.4

状态：未发布；2026-09-21 指定版本号承载本轮修订。
基线：已发布的 0.5.3；尚未创建本版本的 release 分支、tag、发布提交或远端发布。

## 变更范围

- PRD → SDD → TDD 的切片就绪、测试先行、独立预期与例外；
- 项目认知、方案落位、验收追溯、跨仓交接、运行可用性和事实同步；
- 按产品、变更、验证运行与发布版本组织产物，保留既有目录和唯一主事实源；
- 可选 OpenSpec schema，显式检查执行前置产物；
- 授权复用、长任务续接、功能 ownership、记忆读取与维护的边界；
- PRD 编辑器与接合指南清理旧流程，规则入口和版本标识同步。

## 设计与证据

- [变更记录](../../../CHANGELOG.md)
- [产品基线](../../PRD/tic-workflow/prd.md)
- [设计](../../sdd/prd-sdd-tdd-delivery-chain/design.md)、[任务](../../sdd/prd-sdd-tdd-delivery-chain/tasks.md)
- [研发链路验证](../../test-evidence/prd-sdd-tdd-delivery-chain/README.md)
- [本版本验证与发布状态](evidence.md)

## 采用方式与边界

当前可从本机规则源采用 0.5.4；已接入项目应核对入口版本与有效 resolver。
最新发布 tag 仍为 0.5.3，stable 通道不会因 VERSION 文件变化自动发布 0.5.4。
未发布修订使用当前工作树及 `--channel current --no-pull`，或明确的本地规则源安装。

OpenSpec 适配按项目显式选择，不自动升级工具、覆盖配置、迁移历史 change 或修改
业务子模块引用。本次版本编号不授权 Git 提交、推送、tag 或业务发布。
