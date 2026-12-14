# Team-Intelligence-Center 0.5.4

状态：已发布；发布日期为 2026-09-29。
基线：0.5.3；release 分支为 `release/0.5.4`，发布 tag 为 `0.5.4`。
发布远端为 `gitee`、`github` 和内部 `origin`。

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

stable 通道选择 `0.5.4` tag；已接入项目仍应核对入口版本、有效 resolver 和
子模块指针。需要跟随未发布修订时，显式使用 `--channel current`。

OpenSpec 适配按项目显式选择，不自动升级工具、覆盖配置、迁移历史 change 或修改
业务子模块引用。规则包发布不等同于业务项目提交、部署或生产验收。
