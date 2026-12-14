---
schema: tic_capability.v1
id: e2e-verification
status: canonical
category: verification
activation:
  when:
    - 局部检查无法证明重要用户旅程、跨层流程或高后果行为
  not_when:
    - 更低成本的测试已完整覆盖本次声明及受影响边界
    - 环境不可用且当前只需要诚实报告剩余风险
side_effects: local-reversible
artifacts:
  default: none
  when_needed:
    - 验收、审计或异步交接需要可复现证据
requires: []
related:
  - release-handoff
  - delivery-walkthrough
---

# E2E Verification（端到端验证能力）

## 技能用途

当组件测试、类型检查或局部运行不能证明关键旅程时，用尽量小的真实链路
验证声明。E2E 是证据强度选择，不是所有 UI 或跨层改动的固定关卡。

## 决策与准备

1. 写清要证明的旅程、关键断言、失败后果和局部检查留下的缺口。
   关联已有需求/AC，按 [Workflow Core](../Workflow/core.md) §2.3.1 核对样本来源、
   预期结果及批准状态；预期不能来自被测实现的同次输出。
2. 项目原生优先：读取项目 adapter 中的 runner、环境、认证、数据、清理和
   evidence root；不存在时选择最小可行适配器。
3. 使用隔离账号和可回收数据，不输出 secret、token、个人路径或生产数据。
4. 对 UI 声明验证真实界面与关键状态，而不只检查 DOM 或接口响应。新增或受影响
   的说明、标签和提示按[界面信息取舍](../Global-Rules/coding-rules.md#界面信息取舍)
   核对实际角色、任务和触发状态；将必要性、重复与展示位置纳入同次界面验收。
5. 新运行边界先证明获准环境中的最小完整链路可用，标明配置、身份、数据和
   依赖的缺口；不等全部模块实现后才检查接线。
6. 引用当前 SDD 与测试边界；按 core §2.3.2 区分测试先行、回归补测和自动化
   例外。E2E 证明跨层结果，不自动证明开发曾遵循 TDD。

## 工具选择与探索转回归

- 探索与排查读取 `exploration_provider`，优先使用项目现有或宿主可用工具。
  新增 Web 接入时优先考虑 Playwright CLI/Skills；需要持续浏览器状态时可选
  Playwright MCP。先核实可用能力，缺工具时选择可用替代并披露覆盖缺口。
- 可重复回归读取 `runner`，优先复用项目原生套件；没有套件的 Web 项目默认
  候选为 Playwright Test。探索工具与 runner 分别记录，浏览器操作本身不等于套件。
- 视觉定位、Canvas 或自定义控件需要视觉模型时可选 Midscene；模型来源、
  凭据与用量由项目环境配置，不成为全局前置，也不自动安装供应商工具。
- 从已确认验收预期选择本次场景，按 adapter 的启动、就绪、认证和数据入口
  跑通最小链路。检查用户可见结果；保存类行为按影响验证刷新读回与权限路径。
- 已有回归覆盖时运行受影响测试；新增且需要长期维护的旅程，将操作与关键
  断言保存到原生测试目录，再独立运行套件确认可重复性。临时探索和局部样式
  检查保留相称证据；不为每次界面修改新增测试项目。
- 失败时定位产品行为、定位器、等待或环境原因，按 core §2.3.2 核对修复依据。
  首次失败与重试通过均保留；重试不清除不稳定记录，报告是否存在剩余疑点。

- 从用户真实入口进入，按影响检查离开后重返和恢复，不用直达失败详情替代入口验证。
  改版对照原有能力；列表、详情与批量操作核对同一资格；保存读回和下载内容分别断言。
- 把失败、当前版本、复现路径与预期依据交回执行侧，按
  [自动修复路由](../Workflow/quality-loop.md#修复路由) 连续处理；技术失败不自动请求用户批准。
  有 CI/异步验收消费者时可用 `tools/delivery-checks` 接合原生报告；校验器不替代实际 E2E。

`browser_config_path` 链接实际浏览器与视口配置；`mock_policy`/`mock_scope`
限定声明范围。模拟认证或业务接口的通过只证明相应界面行为，真实角色授权、
持久化或跨服务结论须由未被模拟的对应链路证明。

按项目工程基线检查实际入口和关键组合：动态菜单/路由返回、列表与详情/导出
一致、保存刷新、权限组合、音频实际播放或采集完整性等，选择与本次声明有关的
链路。视觉检查对照现有主题/设计和真实内容组合。跨平台交付明确本轮平台矩阵，
模拟/构建通过不替代目标平台运行；环境缺失时给出可运行的自检及未测项。

## 执行与判定

- 覆盖主路径以及与本次风险直接相关的失败/权限路径。
- 按影响覆盖旧模式隔离、重试/幂等、异常恢复与真实角色操作；不机械扩成全量测试。
- 记录命令、环境、版本、数据前提、实际结果和可引用证据。
- 区分探索、可重复回归和视觉比较的结果，记录实际角色、mock 范围与重试；
  版本绑定提交或工作区差异，最终状态变化按 core §2.3 补验。
- 持久证据按 [产物规则](../Workflow/artifacts.md) 放在同一 change-id 的运行目录，
  索引说明适用状态及替代关系；保留失败记录，不覆盖成通过。
- 无论成功失败都执行清理；清理失败必须显式报告。
- 结果只取 `passed | failed | partial | blocked | waived`：
  - `partial`：部分旅程有证据，仍有未覆盖风险；
  - `blocked`：环境或权限阻止执行；
  - `waived`：有权决策者接受了明确的剩余风险。

```yaml
journey: ""
claim: ""
runner: ""
exploration_provider: ""
verification_kind: exploration | regression | visual-comparison
environment: ""
code_state: "" # ref/SHA 或工作区差异标识
roles: []
mock_scope: []
attempts: [] # 首次与重试结果及原因
acceptance_refs: []
sample_refs: []
expected_result_source: ""
evidence_level: fixture | service | cross-service | target-environment | business-acceptance
result: passed | failed | partial | blocked | waived
evidence: []
cleanup: passed | failed | not-applicable
remaining_risk: []
```

没有 fresh evidence 不得写 `passed`。截图、trace、视频和浏览器操作是证据或
适配器，不自动替代可重复断言。
