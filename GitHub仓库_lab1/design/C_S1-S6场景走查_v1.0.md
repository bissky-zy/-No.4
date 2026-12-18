# C · S1—S6 六个场景走查（v1.0）

> 成员：C 王伟霁　日期：2026-12-17  
> 依据：《实验三_全组设计约定_v1.2》第 4 节、A 类图、B 顺序图（SQ-01/SQ-02）、D 状态图/活动图（ST-01/ST-02/ACT-01/ACT-02）。  
> 说明：本次为设计推演，未运行程序；S1、S2、S3 为正常，S4、S5、S6 为异常/边界。为便于表述，记：买家 U3（user_id=3）、另一位买家 U5（user_id=5）、书籍 L12（listing_id=12，seller_id=7，listing_status='A'）、订单 O100（order_id=100，order_status='N'）；取消后重订的新订单为 O101。

| 编号 | 场景 / 类型 | 初始条件 | 操作 | 预期结果 | 模型依据 |
| --- | --- | --- | --- | --- | --- |
| S1 | 正常下单 / 正常 | L12 状态 A，无有效订单；U3 已登录 | U3 提交 placeOrder(3, 12) | 新增 O100：N、listing_id=12、active_listing_id=12；L12 置 R；返回 Result<OrderRecord>；提示预留成功 | FR-05、BR-01/02/03；SQ-01 消息 1—14；CO-01；ST-01 A→R、ST-02 初始→N；ACT-01 主流程 |
| S2 | 正常取消 / 正常 | O100 为 N、active_listing_id=12，L12 为 R；U3 为订单买家 | U3 提交 cancelOrder(100, 3) | O100 置 C、写 cancel_time、active_listing_id 置 NULL；release()+updateStatus(A) 使 L12 回 A；O100 保留在历史订单中；返回 Result<Void> | FR-07/08；BR-04/05；SQ-02 C1—C18；CO-02；ST-02 N→C、ST-01 R→A；ACT-02 主流程 |
| S3 | 取消后再次下单 / 正常 | O100 已为 C（active_listing_id=NULL），L12 状态 A；U5 已登录 | U5 提交 placeOrder(5, 12) | 新建 O101：N、active_listing_id=12；L12 置 R；历史订单共 2 条；旧订单 O100 仍为 C，旧取消请求不影响 O101 与 L12 | FR-08；BR-03/07/08；SQ-01；CO-01；ST-02 新建订单、ST-01 A→R；ACT-01 |
| S4 | 两人并发下单同一本书 / 异常边界 | L12 状态 A，无有效订单；U3 与 U5 几乎同时提交 placeOrder | 两个事务均读到 A 并各自插入 order_status=N、listing_id=12 的订单 | 先提交者成功，L12 置 R；后提交者命中唯一索引 uk_active_listing（Duplicate entry），返回 CONFLICT，整笔事务回滚；最终只有 1 条 N 订单 | FR-06；BR-03/R3；SQ-01 alt CONFLICT；CO-01；ST-01/ST-02 状态不变；ACT-01 唯一键冲突出口（本次仅设计推演） |
| S5 | 非买家越权取消 / 异常 | O100 为 N 且 buyer_id=3；当前登录用户为 U5 | U5 提交 cancelOrder(100, 5) | findById 命中；isBuyer(5)=false → NOT_OWNER；拒绝操作；O100 仍 N、L12 仍 R，cancel_time 为空 | FR-09；BR-04/R5；SQ-02 NOT_OWNER 分支；CO-02；ST-02 不迁移；ACT-02 非本人出口 |
| S6 | 重复取消同一订单（含旧请求再次到达）/ 异常边界 | O100 为 C、cancel_time 已写入；L12 已被 U5 重新下单，存在 O101（N）、L12 为 R | 再次提交 O100 的取消请求；或 O100 的旧取消请求再次到达 | isBuyer=true 且 isActive()=false → 幂等成功；不调用 updateCancel/updateStatus、不写库、不改 cancel_time；O101 仍 N、L12 仍 R；返回 Result.success(已取消) | FR-07；BR-06/07；SQ-02 幂等/旧请求分支；CO-01/CO-02；ST-02 C→C 自环；ACT-02 幂等出口 |

## 统一说明

- 正常/异常划分：S1—S3 走正常路径；S4 覆盖数据库唯一索引并发兜底；S5 覆盖身份校验；S6 覆盖订单幂等与旧请求隔离。
- 证据链：类图 3.2（对象与方法）→ 顺序图 3.3（消息时序）→ 协作图 3.4（对象连接与消息号）→ 状态图 3.5（对象状态迁移）→ 活动图 3.6（业务流程）→ 本表（场景）。
- 状态不变量：同一 listing 至多一条 N 订单；订单 C 为终态且不删除；旧订单的取消请求不得改变当前 listing_status 或新订单状态。
- 未执行声明：本次没有建库/运行程序，S4、S6 的并发与幂等结论为设计推演；实际实现需用事务与 uk_active_listing 验证。
