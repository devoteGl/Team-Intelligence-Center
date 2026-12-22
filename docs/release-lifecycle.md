# 从任务创建到发布收尾

适用于临时 Git 资源、关联仓库及声明过发布策略的项目。普通文档或单文件工作无需建档。
执行者先解析规则源，核对项目授权和正在进行的任务。没有默认钩子、定时任务或自动发布。
以下命令使用受信任规则源，参数来自项目记录与独立验收。检查输出，不把示例值当作生产证明。

## 任务登记与移交

创建任务分支和工作树时运行登记命令。当前分支、提交、仓库、工作树路径、目录身份由程序读取。
从创建分支的基线开始登记，分支寿命内使用同一个任务 ID。跨仓分别登记。辅助任务先登记，
候选任务以可重复的 `--related` 关联。切换任务或恢复开发时用原 ID 重新 register，立即恢复占用保护。
仅在工作已结束、没有会话使用、提交已送达后从持久工作树运行 ready。不能替其他会话宣布交接。

```sh
python3 "$RULES_DIR/tools/release_lifecycle.py" register --id "$TASK" --base "$BASE_SHA"
python3 "$RULES_DIR/tools/release_lifecycle.py" ready --id "$TASK"
python3 "$RULES_DIR/tools/release_lifecycle.py" pending
```

登记记录保存在各仓 Git 共用目录的 tic-lifecycle 下，不入库，不包含凭据。
任务创建、恢复和新发布会重查既往待办。旧分支没有归属证明时只报告，不追溯授权删除。
锁冲突先核实持有者和在途操作，不自动解锁或强制分离 HEAD。

## 冻结范围与验证

1. 在可信的持久工作树按[发布检查器](automation.md#发布检查器)执行 start。
   使用 `--lifecycle`，按需重复 `--task ID` 指定同仓任务，加 `--peers FILE` 列出其他仓库。
   已登记任务的仓库或配置了 `ai-harness/release-lifecycle.json` 的项目自动启用。
   任务登记会沿关联关系查找工作树，另纳入本次新合入且已交接的祖先。确认实际所有者和清单后再继续。
2. peers 为私有 JSON 对象，以仓库名为键。每项包含 path（本机持久工作树）、commit（完整发布提交）、
   remote、target、integration，可选 source 和 tasks（该仓任务 ID 列表）。单主线项目明确指定相同的
   target 和 integration。清单、批准单和回执保存在仓外的私有稳定目录，不能放在待删除目录内。
3. 有项目策略时，按项目原生程序生成 `check --preflight FILE` 所需材料，
   绑定 candidate、base（冻结的稳定基线）、tag、environment、units、observed_at（Unix 秒）、
   checks 与 pins。报告有效期 15 分钟，合入后 SHA 变化须重新生成。未交齐证据不发布 Tag。
   配置声明 schema_version 为 1、repositories 和 pretag_checks。按需约束分仓角色、gitlinks、
   approval_pins、service_map、core_map、mapping_owner 和 fleet。没有声明时不推定平台、分仓或业务能力。
4. 发布后用原计划、实际候选、批准单及真实运行回执再次 check。仅在确认已部署后传回执。
   旧式未登记的检查保持原接口。新路径将交付结果 delivery 与 Git 收尾状态分开，不能拿单仓结果替代整体验收。
   计划变更、Tag 移动或回执冲突即阻止回收。相同 Tag 续用原记录。

| 状态 | 处理 |
|---|---|
| deployed | 制品已运行，继续补验能力、配置、节点等缺失证据 |
| verified | 业务验收通过，继续逐仓确认稳定分支和回灌 |
| back_merge / closeout_pending | 退出码 3，按仓库及资源原因继续处理 |
| completed | 退出码 0，所有仓库已核实，每项资源已回收或有获授权的明确保留记录 |
| blocked | 退出码 2，恢复证据、权限或环境后续查 |

## 在授权内自动执行

第一次 check 不带写参数，使用返回的 scope 绑定本次范围。宿主依据实际授权、活动会话、开放 PR、
流水线和其他消费者的只读结果，生成受控 clearance JSON。必须包含 scope、observed_at（十分钟内）、
evidence（可追溯证据索引）和 sessions_clear、pipelines_clear、prs_clear、consumers_clear 四个真值。
backfill 和 cleanup 是两项独立的布尔授权。执行者负责查证；脚本不会访问协作平台取得这些事实，
不能默认填真或把回执当授权。没有可信来源就保留并报告，独立任务继续。

```sh
python3 "$RULES_DIR/tools/release_lifecycle.py" resume --tag "$TAG" --environment "$ENVIRONMENT" \
  --backfill --apply --clearance "$RUN_DIR/clearance.json"
```

同样的写参数可传给有真实回执的 check。只允许独立授权的操作。回灌走普通快进推送，
分叉、保护分支或并发推进时走既有 PR/合并路径，保留原 tip 后重新读回，禁止强推。
部分发布不自动回收。所有仓库覆盖发布提交后才处理专属临时资源。清理顺序为已交接的干净工作树、
绑定原 tip 的远端分支和本地分支。工作树不使用 force，远端精确租约仅用于删除冻结临时引用。
目录被重新占用、已有改动或忽略文件、存在其他工作树或提交不一致时保留。规则文件单列复核。
操作结果不明先查现状，不重发部署。跨仓没有分布式事务，已完成部分按真实状态续接。

明确决定保留时，另传 `--retain FILE`。文件包含同一 scope 和 retain 数组，各项必须含 repository
（原仓用 primary）、branch、owner、reason、review（复查条件）、authority（授权依据）。
保留不豁免回灌或业务验收。重启任务时仍列出已保留资源，解除保留须提供更新决定及当前授权。
