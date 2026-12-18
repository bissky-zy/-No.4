# C · 对象—消息对应表（v1.0）

> 成员：C 王伟霁（32406300042）　日期：2026-12-17  
> 依据：《实验三_全组设计约定_v1.2》第 6.1/6.2 节、A 报告图 1—图 3、B 的顺序图（SQ-01/SQ-02，待 B 确认最终版本）。  
> 说明：协作图消息号与顺序图消息号一一对应；“→”表示请求，“←”表示返回；消息名均使用冻结操作名。本表与 CO-01_下单协作图_v1.0.png、CO-02_取消协作图_v1.0.png 配套。

## 1. 下单（placeOrder，对应 SQ-01 / CO-01）

| 序号 | 对象连接（协作图） | 消息（方向） | 对应类.操作 | 返回 / 结果 |
| --- | --- | --- | --- | --- |
| 1 | 买家—OrderService | 买家 → OrderService | 买家调用 OrderService.placeOrder(buyerId, listingId) | 入口 |
| 2 | OrderService—BookListingRepository | → | BookListingRepository.findById(listingId) | — |
| 3 | OrderService—BookListingRepository | ← | findById 返回 BookListing / null | 对应 4 的去向判断 |
| 4 | OrderService—BookListing | → | BookListing.isAvailable() | — |
| 5 | OrderService—BookListing | ← | isAvailable() 返回 true / false | false → NOT_AVAILABLE |
| 6 | OrderService—OrderRepository | → | OrderRepository.findActiveByListing(listingId) | — |
| 7 | OrderService—OrderRepository | ← | findActiveByListing 返回 OrderRecord / null | 非空 → NOT_AVAILABLE |
| 8 | OrderService—BookListing | → | BookListing.reserve() | — |
| 9 | OrderService—BookListing | ← | reserve() 返回 true / false | false → NOT_AVAILABLE |
| 10 | OrderService—OrderRepository | → | OrderRepository.insert(new OrderRecord(N)) | — |
| 11 | OrderService—OrderRepository | ← | insert 返回 orderId | — |
| 12 | OrderService—BookListingRepository | → | BookListingRepository.updateStatus(listingId, R) | — |
| 13 | OrderService—BookListingRepository | ← | updateStatus 返回受影响行数 1 | — |
| 14 | OrderService—买家 | ← | Result<OrderRecord> | 成功或异常 |

### 1.1 下单分支/异常

| 分支 | 触发条件 | 返回/处理 | 模型依据 |
| --- | --- | --- | --- |
| BOOK_NOT_FOUND | 消息 2 findById(listingId) = null | 返回 Result.error(BOOK_NOT_FOUND)；不插入订单、不改书籍 | SQ-01 alt；ACT-01 书籍不存在出口；ST-02 不迁移 |
| NOT_AVAILABLE（不可售） | 消息 4 isAvailable() = false | 返回 Result.error(NOT_AVAILABLE)；不写库 | SQ-01 alt；ST-01 A 被拒自环 |
| NOT_AVAILABLE（已有有效单） | 消息 6 findActiveByListing(listingId) 非空 | 返回 Result.error(NOT_AVAILABLE)；不写库 | SQ-01 alt；BR-03/R3 |
| NOT_AVAILABLE（并发） | 消息 8 reserve() = false（状态已变或已有有效单） | 返回 Result.error(NOT_AVAILABLE)；事务回滚 | SQ-01 alt；BR-03 |
| CONFLICT | 消息 10 insert 或消息 12 updateStatus 命中 uk_active_listing 等唯一约束 | 返回 Result.error(CONFLICT)；整笔事务回滚 | SQ-01 alt；ACT-01 CONFLICT 出口；R3 |
| VALIDATION_ERROR | 参数/字段校验失败（类操作表定义） | 返回 Result.error(VALIDATION_ERROR)；不写库 | 第 2 节关键操作表；约定 6.1 |

## 2. 取消（cancelOrder，对应 SQ-02 / CO-02）

| 序号 | 对象连接（协作图） | 消息（方向） | 对应类.操作 | 返回 / 结果 |
| --- | --- | --- | --- | --- |
| C1 | 买家—OrderService | 买家 → OrderService | 买家调用 OrderService.cancelOrder(orderId, operatorId) | 入口 |
| C2 | OrderService—OrderRepository | → | OrderRepository.findById(orderId) | — |
| C3 | OrderService—OrderRepository | ← | findById 返回 OrderRecord / null | null → ORDER_NOT_FOUND |
| C4 | OrderService—OrderRecord | → | OrderRecord.isBuyer(operatorId) | — |
| C5 | OrderService—OrderRecord | ← | isBuyer 返回 true / false | false → NOT_OWNER |
| C6 | OrderService—OrderRecord | → | OrderRecord.isActive() | — |
| C7 | OrderService—OrderRecord | ← | isActive() 返回 true / false | false 且 isBuyer=true → 幂等成功 |
| C8 | OrderService—OrderRecord | → | OrderRecord.markCancelled(now) | — |
| C9 | OrderService—OrderRecord | ← | markCancelled 返回 true | — |
| C10 | OrderService—OrderRepository | → | OrderRepository.updateCancel(orderId, now) | — |
| C11 | OrderService—OrderRepository | ← | updateCancel 返回受影响行数 1 | — |
| C12 | OrderService—BookListingRepository | → | BookListingRepository.findById(listingId) | — |
| C13 | OrderService—BookListingRepository | ← | findById 返回 BookListing / null | 书籍存在 |
| C14 | OrderService—BookListing | → | BookListing.release() | — |
| C15 | OrderService—BookListing | ← | release() 返回 true | — |
| C16 | OrderService—BookListingRepository | → | BookListingRepository.updateStatus(listingId, A) | — |
| C17 | OrderService—BookListingRepository | ← | updateStatus 返回受影响行数 1 | — |
| C18 | OrderService—买家 | ← | Result<Void> | 成功或异常 |

### 2.1 取消分支/异常

| 分支 | 触发条件 | 返回/处理 | 模型依据 |
| --- | --- | --- | --- |
| ORDER_NOT_FOUND | C2 findById(orderId) = null | 返回 Result.error(ORDER_NOT_FOUND)；不写库 | SQ-02 异常分支；ACT-02 订单不存在出口 |
| NOT_OWNER | C4 isBuyer(operatorId) = false | 返回 Result.error(NOT_OWNER)；不改订单/书籍 | SQ-02 异常分支；ACT-02 非本人出口 |
| 已取消（幂等） | C4 命中本人且 C6 isActive() = false（订单已 C） | 返回 Result.success(已取消)；不调用 C8/C10/C12—C17，不写库、不改 cancel_time | BR-06；SQ-02 幂等分支；ST-02 C→C 自环 |
| 旧请求再次到达 | 旧订单取消请求（按 orderId 定位）在新订单已产生后到达 | 只按旧订单判定并返回；不得改写新订单 O101 与书籍当前 listing_status | BR-07；SQ-02 异常分支 |
| ORDER_NOT_FOUND（书籍侧） | 取消事务中 C12 findById(listingId) = null | 取消保持原子回滚（设计约定要求数据一致；正常数据不应出现） | 约定 6.2 事务边界说明 |

## 3. 类—操作归属核对（对象—消息表校验）

- OrderService：placeOrder、cancelOrder、listMyOrders；负责用例编排与事务边界。不设 Controller 对象。
- BookListing：isAvailable()、reserve()、release()；只处理本对象的 A/R 状态判断与变更。
- OrderRecord：isActive()、isBuyer(operatorId)、markCancelled(now)；只处理订单 N/C 状态与归属判断。
- BookListingRepository：findById、insert、searchAvailable、updateStatus；不执行 updateCancel。
- OrderRepository：insert、findById、findActiveByListing、updateCancel、findByBuyer；updateCancel 只属于 OrderRepository。
- 跨图校验：本表 CO-01 消息 1—14 与 SQ-01 图 2 逐条一致；CO-02 的 C1—C18 与 SQ-02 图 3 逐条一致；并与约定 v1.2 第 6.2 节取消校验顺序（findById → isBuyer → isActive → markCancelled → updateCancel → findById(listing) → release → updateStatus）一致。
- 不采用：A 报告 3.4.3 表把 updateCancel（消息 10）同时列在 OrderService—BookListingRepository 行（与 OrderService—OrderRepository 行重复）；C 的 CO-02 已按冻结接口重绘，updateCancel 只连 OrderRepository。
