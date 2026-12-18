# B · 顺序图说明：SQ-01 下单 / SQ-02 取消（v1.0）

> 成员：B 易文俊（32406300007）  
> 日期：2026-12-17  
> 依据：《实验三 全组设计约定 v1.1》第 2、3、6、9.1 节；A 类图 v1.0；六个场景 S1—S6。  
> 配套文件：`SQ-01_下单顺序图_v1.0.png`、`SQ-02_取消顺序图_v1.0.png`；协作图与对象—消息对应表由 C 王伟霁维护（`CO-01_下单协作图_v1.0.png`、`CO-02_取消协作图_v1.0.png`、`C_对象-消息对应表_v1.0.md`）。  
> 放置位置：原仓库根目录下 `GitHub仓库_lab1/design/`（与 A 类图、C 协作图同目录）。

本文件定义 B 主责的两张顺序图：**SQ-01 下单 placeOrder**、**SQ-02 取消 cancelOrder**，以及正常路径、异常分支和幂等/旧请求的处理。本实验为设计建模，未运行程序；S4、S6 为设计推演。

## 1. 读图口径

- 实线箭头表示调用，虚线箭头表示返回；`alt` 框表示异常/备选分支。
- 方法名使用全组冻结操作名：`placeOrder`、`cancelOrder`、`findById`、`isAvailable`、`findActiveByListing`、`reserve`、`insert`、`updateStatus`、`isBuyer`、`isActive`、`markCancelled`、`updateCancel`、`release`。
- 两张图的消息编号：SQ-01 为 **1—14**，SQ-02 为 **1—18**；C 的对象—消息对应表中取消编号写作 **C1—C18**，与图上的 1—18 一一对应。
- 对象职责：`OrderService` 负责用例编排与事务边界；`BookListing`、`OrderRecord` 负责任务所需的实体状态判断；仓储只负责 `insert`/`findById`/`updateStatus` 等持久化操作。

## 2. SQ-01 下单 `placeOrder(buyerId, listingId)`

**参与者/生命线**：买家、OrderService、BookListingRepository、OrderRepository、BookListing。

### 2.1 正常路径（消息 1—14）

| 序号 | 方向 | 消息 | 说明 |
| --- | --- | --- | --- |
| 1 | 买家 → OrderService | `placeOrder(buyerId, listingId)` | 入口 |
| 2 | OrderService → BookListingRepository | `findById(listingId)` | 查书籍 |
| 3 | BookListingRepository → OrderService | `BookListing / null` | `null → BOOK_NOT_FOUND` |
| 4 | OrderService → BookListing | `isAvailable()` | 判断书籍是否可售 |
| 5 | BookListing → OrderService | `true / false` | `false → NOT_AVAILABLE` |
| 6 | OrderService → OrderRepository | `findActiveByListing(listingId)` | 查是否已有有效订单 |
| 7 | OrderRepository → OrderService | `OrderRecord / null` | 非空 → `NOT_AVAILABLE` |
| 8 | OrderService → BookListing | `reserve()` | 预留书籍 |
| 9 | BookListing → OrderService | `true / false` | `false → NOT_AVAILABLE` |
| 10 | OrderService → OrderRepository | `insert(new OrderRecord(N))` | 写入有效订单 |
| 11 | OrderRepository → OrderService | `orderId` | 返回新订单号 |
| 12 | OrderService → BookListingRepository | `updateStatus(listingId, R)` | 书籍状态持久化为 R |
| 13 | BookListingRepository → OrderService | `1` | 受影响行数 |
| 14 | OrderService → 买家 | `Result<OrderRecord>` | 返回下单结果 |

### 2.2 异常/分支

| 分支 | 触发条件 | 返回/处理 |
| --- | --- | --- |
| `BOOK_NOT_FOUND` | 消息 2 `findById(listingId) = null` | 返回 `Result.error(BOOK_NOT_FOUND)`；不插入订单、不改书籍 |
| `NOT_AVAILABLE`（不可售） | 消息 4 `isAvailable() = false` | 返回 `Result.error(NOT_AVAILABLE)`；不写库 |
| `NOT_AVAILABLE`（已有有效订单） | 消息 6 `findActiveByListing(listingId)` 非空 | 返回 `Result.error(NOT_AVAILABLE)`；不写库 |
| `NOT_AVAILABLE`（预留失败） | 消息 8 `reserve() = false` | 返回 `Result.error(NOT_AVAILABLE)`；不写库 |
| `CONFLICT`（并发唯一索引冲突） | 消息 10 `insert(new OrderRecord(N))` 命中 `uk_active_listing` | 返回 `Result.error(CONFLICT)`；整笔事务回滚 |
| `VALIDATION_ERROR` | 服务入口参数/字段校验失败 | 返回 `Result.error(VALIDATION_ERROR)`；不写库；不在本图 1—14 的 alt 分支中展开 |

> **口径说明**：约定 v1.1 与报告 3.3 将“insert/updateStatus 唯一键冲突”合并表述。按数据模型细化：`uk_active_listing` 建在 `order_record` 上，唯一索引冲突由消息 10 `insert(new OrderRecord(N))` 触发；消息 12 `updateStatus(listingId, R)` 更新的是 `book_listing`，不会触发该唯一索引。同一事务中 `updateStatus` 若失败，整笔事务同样回滚，但原因是其他写库失败，不是 `uk_active_listing`。

### 2.3 设计说明

- **前置检查与唯一索引兜底**：消息 2—8 的检查用于尽早返回友好错误；并发下“先查再插”存在竞态，最终由 `order_record.active_listing_id` 生成列上的唯一索引 `uk_active_listing` 兜底，冲突的一方返回 `CONFLICT`。
- **同一事务**：消息 10 `insert(new OrderRecord(N))` 与消息 12 `updateStatus(listingId, R)` 是写库阶段，必须在同一事务中；任何一步失败都整体回滚，不能出现“有订单但书还是 A”或“书是 R 但没有订单”的中间状态。
- **`reserve()` 的职责**：检查书籍当前是 A，并把实体对象状态标为 R；真正的数据库持久化由消息 12 `updateStatus` 完成。
- **场景对应**：S1 正常下单走正常路径；S3 取消后重新下单会新建 `OrderRecord`；S4 并发下单前置检查都可能通过，唯一索引冲突时只有一方成功，另一方返回 `CONFLICT` 并回滚。

## 3. SQ-02 取消 `cancelOrder(orderId, operatorId)`

**参与者/生命线**：买家、OrderService、OrderRepository、OrderRecord、BookListingRepository、BookListing。

### 3.1 正常路径（消息 1—18；C 表记为 C1—C18）

| 序号 | 方向 | 消息 | 说明 |
| --- | --- | --- | --- |
| 1 | 买家 → OrderService | `cancelOrder(orderId, operatorId)` | 入口 |
| 2 | OrderService → OrderRepository | `findById(orderId)` | 查订单 |
| 3 | OrderRepository → OrderService | `OrderRecord / null` | `null → ORDER_NOT_FOUND` |
| 4 | OrderService → OrderRecord | `isBuyer(operatorId)` | 判断是否订单买家 |
| 5 | OrderRecord → OrderService | `true / false` | `false → NOT_OWNER` |
| 6 | OrderService → OrderRecord | `isActive()` | 判断订单是否仍为 N |
| 7 | OrderRecord → OrderService | `true / false` | 本人且 `false` → 幂等成功，不写库 |
| 8 | OrderService → OrderRecord | `markCancelled(now)` | 订单对象置 C、记录取消时间 |
| 9 | OrderRecord → OrderService | `true` | — |
| 10 | OrderService → OrderRepository | `updateCancel(orderId, now)` | 持久化订单 C 与 cancel_time |
| 11 | OrderRepository → OrderService | `1` | 受影响行数 |
| 12 | OrderService → BookListingRepository | `findById(listingId)` | 用订单上的 listingId 查书籍 |
| 13 | BookListingRepository → OrderService | `BookListing / null` | 正常数据应存在（外键 RESTRICT） |
| 14 | OrderService → BookListing | `release()` | 书籍 R → A |
| 15 | BookListing → OrderService | `true` | — |
| 16 | OrderService → BookListingRepository | `updateStatus(listingId, A)` | 持久化书籍状态 A |
| 17 | BookListingRepository → OrderService | `1` | 受影响行数 |
| 18 | OrderService → 买家 | `Result<Void>` | 返回取消结果 |

### 3.2 异常 / 幂等 / 旧请求

| 分支 | 触发条件 | 返回/处理 |
| --- | --- | --- |
| `ORDER_NOT_FOUND` | 消息 2 `findById(orderId) = null` | 返回 `Result.error(ORDER_NOT_FOUND)`；不写库 |
| `NOT_OWNER` | 消息 4 `isBuyer(operatorId) = false` | 返回 `Result.error(NOT_OWNER)`；订单和书籍都不变 |
| 已取消（幂等） | 消息 4 本人且消息 6 `isActive() = false` | 返回成功；不写库、不调用 C8/C10/C12—C17，不改 `cancel_time` |
| 旧请求再次到达（BR-07） | 旧请求按旧 `orderId` 定位；旧订单已是 C，同一本书上已有新订单 N | 只对旧订单判定并返回成功；不改写新订单及当前 `listing_status` |
| 书籍侧异常（一致性补充） | 消息 12 `findById(listingId) = null` | 正常数据不应出现（`order_record.listing_id` 外键 RESTRICT）；按整笔取消事务回滚处理，不单独设业务错误码 |

### 3.3 设计说明

- **校验顺序 `isBuyer → isActive`**：非买家一律返回 `NOT_OWNER`，只有订单买家本人才能进入“是否已取消”的幂等判断；这也能避免非买家依据返回结果判断订单状态。
- **C 为终态**：订单只有 N→C，取消后再次下单新建 `OrderRecord`，不把旧订单从 C 改回 N。
- **取消的完整路径**：订单置 C 后，对应书籍要从 R 恢复 A；`release()` 对应对象状态/业务规则，`updateStatus(listingId, A)` 负责持久化。`updateCancel`、`release()`、`updateStatus(A)` 在同一事务中。
- **旧请求隔离**：旧请求带的是旧 `orderId`，只能定位到已 C 的旧订单；`isActive() = false` 时直接幂等成功，不会调用 `updateCancel` / `updateStatus`，因此不会碰同一本书上的新订单和当前 `listing_status`（BR-07）。
- **场景对应**：S2 正常取消；S5 非买家越权取消；S6 重复取消（含旧请求到达）。

## 4. 与其他图/文件的对应

| 内容 | 对应文件 | 说明 |
| --- | --- | --- |
| 类与冻结操作 | `类图_CLASS_v1.0.png`、`class-design_v1.0.md` | B 的调用消息对应 A 类图中的操作 |
| 协作图 | `CO-01_下单协作图_v1.0.png`、`CO-02_取消协作图_v1.0.png` | C 由 B 的顺序图转换；对象连接、方向、编号应对应 |
| 对象—消息对应表 | `C_对象-消息对应表_v1.0.md` | 消息 1—14 / C1—C18 的逐条映射 |
| 六个场景走查 | `C_S1-S6场景走查_v1.0.md` | S1—S6 与 B 图的正常/异常分支对应 |
| 交叉检查记录 | `B_交叉检查记录_C对象与消息_v1.0.md` | B 对 C 的协作图和对象—消息表的核对记录 |

## 5. 版本与自检

- **v1.0（2026-12-17）**：B 提交 SQ-01、SQ-02；采用 v1.1 约定：下单含 14 条消息；取消含 18 条消息，包含 v1.1 新增的 `findById(listingId) → release() → updateStatus(A)` 以及旧请求隔离（BR-07）。
- 自检：两张图的所有调用消息均使用冻结操作名；下单 14 条、取消 18 条消息与 C 的对象—消息表一一对应；未运行程序，S4 并发和 S6 幂等/旧请求仅作为设计推演。
- 个人 Issue / commit 链接：待 B 上传后在个人报告 3.8/3.10 中补填；本文件随 SQ-01/SQ-02 一起提交到 `GitHub仓库_lab1/design/`。
