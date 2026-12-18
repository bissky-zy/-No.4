# C · 交叉检查记录：D 的状态图/活动图（v1.0）

> 检查人：C 王伟霁（32406300042）　被检查人：D 张弋  
> 日期：2026-12-17  
> 检查依据：《实验三_全组设计约定_v1.1/v1.2》第 5、6 节与第 9.1 节（C 查 D 的状态与流程是否一致）、A 类图、B 顺序图 SQ-01/SQ-02。  
> 被检查文件：实验三_成员D设计成果与约定_v1.0.docx 中的 ST-01、ST-02、ACT-01、ACT-02。  
> 后续确认：D 已修订并确认无误（2026-12-17）；本记录作为交叉检查过程留档。  
> 说明：每项记录位置、发现、处理/确认依据；C 负责提出意见并在 D 修订后复核，不代替 D 修改其个人成果文件。

## 1. 检查结论汇总

- 已确认符合：ST-01、ST-02 的主要状态/事件/守卫/终态与 BR-03/04/05/06/07/08 一致；ACT-02 的取消主流程、越权与幂等/旧请求出口与 SQ-02、约定 6.2 一致。
- 需要 D 修订/确认：3 项（ST-02 的 placeOrder 动作顺序；ACT-01/ACT-02 的事务边界；ACT-01 的唯一键冲突判断位置与连线）。
- 待 D 回复后由 C 复核并更新记录状态。

## 2. 逐项检查表

| 序号 | 位置 | 结论 | 发现 / 依据 | 建议处理 | 状态 |
| --- | --- | --- | --- | --- | --- |
| 1 | ST-02（OrderRecord 状态图）placeOrder 动作说明 | 需修订 | ST-02 写“insert(N) → reserve() → updateStatus(R)”，与 SQ-01/约定第 6.1 节消息顺序“reserve() → insert(new OrderRecord(N)) → updateStatus(listingId, R)”及 ACT-01 的先后顺序不一致。 | 以 SQ-01 与约定 6.1 为唯一源统一为 reserve() → insert(N) → updateStatus(R)；同步修订 ST-02 图上动作文字。 | 待 D 修订/复核 |
| 2 | ACT-01、ACT-02 的事务边界；ST-02 的“同一事务”说明 | 需确认 | ACT-01 把“开启事务 T1”画在 reserve() 之后；ACT-02 把“开启事务 T2”画在 markCancelled(now) 之后；ST-02 写“同一事务”但未标事务边界。若状态修改在 BEGIN 之前，回滚不能覆盖已做的内存状态修改。 | 将 BEGIN 移到状态修改（reserve/markCancelled）之前，或明确这两个对象操作在事务内执行；与约定 6.1/6.2 的事务边界一致。 | 待 D 确认/修订 |
| 3 | ACT-01（下单活动图）仓储泳道：唯一键冲突判定与连线 | 需修订 | 图中“唯一键冲突?”菱形画在 updateStatus(R) 之后、靠近 COMMIT，且“否”分支箭头与后续节点/COMMIT 的连线不完整。按 BR-03/R3，唯一约束冲突应在 OrderRepository.insert(new OrderRecord(N)) 时由 uk_active_listing 抛出，随后回滚，再进入 COMMIT。 | 把冲突判断移到 insert 后、COMMIT 前；冲突→CONFLICT 异常出口并整体回滚；补全“否”→COMMIT/成功节点的连线。 | 待 D 修订/复核 |
| 4 | ST-01（BookListing 状态图） | 符合 | A↔R 两个持续状态；不设 S；reserve/release 守卫、动作、失败分支；R→A 仅由订单取消成功触发；越权/重复取消不改书籍状态；与 BR-02/03/05/06/07 及 SQ-01/SQ-02 一致。 | 保留。 | 已确认 |
| 5 | ST-02（OrderRecord 状态图）除第 1 项外的状态语义 | 符合 | N→C 单向、C 终态、重订新建 OrderRecord 非 C→N；isBuyer(operatorId) 身份校验、isActive() 幂等、旧请求按 orderId 定位不影响新订单/书籍状态；与 BR-04/06/07/08 一致。 | 保留；第 1 项动作顺序修订后复核。 | 部分确认 |
| 6 | ACT-02（取消活动图）主流程与分支 | 符合（事务边界见第 2 项） | 校验顺序 findById→isBuyer→isActive；已 C 分支直接幂等返回、不写库；旧请求按 orderId 定位；异常出口 ORDER_NOT_FOUND/NOT_OWNER；仓储顺序 updateCancel→findById(listingId)→release→updateStatus(A)；与 SQ-02、约定 6.2、ST-02 一致。 | 保留；若第 2 项调整事务边界，则同步修正 BEGIN 位置并复核。 | 部分确认 |
| 7 | ACT-01（下单活动图）正常路径与异常出口（除第 2/3 项） | 符合 | findById 为 null→BOOK_NOT_FOUND；isAvailable=false 或 findActiveByListing 非空→NOT_AVAILABLE；reserve=false→NOT_AVAILABLE；CONFLICT 回滚；与 SQ-01/约定 6.1、ST-01/ST-02 一致。 | 保留；第 2/3 项修订后复核。 | 部分确认 |

## 3. 复核方式

1. D 修订 ST-02 的 action 顺序（第 1 项）；
2. D 明确事务边界（第 2 项）；
3. D 调整 ACT-01 唯一键冲突判定位置与连线（第 3 项）；
4. C 按 SQ-01/SQ-02 与约定 v1.2 第 6 节逐条重看 ST-01/ST-02/ACT-01/ACT-02，确认后在个人报告 3.8.2 与共享设计目录中更新状态。
