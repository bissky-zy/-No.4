# 实验三 类设计约定（v1.0 · 2026-12-17）

> 依据：实验一 v1.2（9 FR / 5 UC）、实验二数据库设计 v1.0（user / book_listing / order_record）。
> 主责：A 类图；B 顺序图；C 协作图；D 状态图、活动图。全组统一以下类名、属性名、操作名，不各自改名。
> 核心业务：下单预留、取消订单；不接支付、物流、成交、评价。

## 1 类清单与职责

| 类 | 类型 | 职责 | 主要属性 |
|---|---|---|---|
| User | 实体 | 平台用户，同一账号可买可卖；判断订单/书籍归属 | userId、account、passwordHash、nickname、contact |
| BookListing | 实体 | 一条记录代表一本实物书，维护可售/已预留状态 | listingId、sellerId、title、author、isbn、condition、price、description、listingStatus、publishTime |
| OrderRecord | 实体 | 一次预留/取消订单，保留历史 | orderId、buyerId、listingId、orderStatus、createTime、cancelTime |
| ListingService | 控制/服务 | 发布、检索、查看详情用例编排 | — |
| OrderService | 控制/服务 | 下单、取消、我的订单用例编排；事务边界 | — |
| BookListingRepository | 持久化 | 书籍发布记录读写 | — |
| OrderRepository | 持久化 | 订单记录读写 | — |
| Result\<T> | 通用返回 | 统一成功/失败结果，带错误码与消息 | success、data、errorCode、message |

## 2 类的属性与操作

### 2.1 User

| 属性/操作 | 说明 |
|---|---|
| userId: int | 用户标识，对应 user.user_id |
| account: String | 登录账号，唯一 |
| passwordHash: String | 口令哈希，不存明文 |
| nickname: String | 昵称 |
| contact: String? | 联系方式，可空 |
| ownsOrder(order: OrderRecord): boolean | order.buyerId == this.userId，用于取消时校验本人 |
| isSellerOf(listing: BookListing): boolean | listing.sellerId == this.userId |

### 2.2 BookListing

| 属性/操作 | 说明 |
|---|---|
| listingId: int | 书籍发布标识，对应 listing_id |
| sellerId: int | 发布者 user_id |
| title, author: String | 书名、作者，必填 |
| isbn: String? | ISBN，可空 |
| condition: String | 成色四档（暂定），必填 |
| price: BigDecimal | 价格 1—500 元，必填 |
| description: String? | 描述，可空 |
| listingStatus: ListingStatus | A 可售 / R 已预留 |
| publishTime: DateTime | 发布时间 |
| isAvailable(): boolean | listingStatus == A |
| reserve(): boolean | A→R；当前非 A 返回 false，不改变状态 |
| release(): boolean | R→A；当前非 R 返回 false，不改变状态 |
| belongsToSeller(userId: int): boolean | 判断发布者 |

### 2.3 OrderRecord

| 属性/操作 | 说明 |
|---|---|
| orderId: int | 订单标识，对应 order_id |
| buyerId: int | 买家 user_id |
| listingId: int | 被预留书籍 listing_id |
| orderStatus: OrderStatus | N 有效 / C 已取消 |
| createTime: DateTime | 下单时间 |
| cancelTime: DateTime? | 取消时间，未取消为空 |
| isActive(): boolean | orderStatus == N |
| isBuyer(userId: int): boolean | buyerId == userId |
| markCancelled(now: DateTime): boolean | N→C 并写 cancelTime；已是 C 返回 false，不重复改 |

### 2.4 ListingService

| 操作 | 输入 | 输出/失败 |
|---|---|---|
| publishBook(sellerId: int, book: BookListing): Result\<BookListing> | 卖家 id + 书籍草稿 | 成功：返回 listingId 的 BookListing，状态 A；失败：VALIDATION_ERROR（缺书名/作者/价格/成色，价格不在 1—500，成色不在四档） |
| searchBooks(keyword: String): Result\<List<BookListing>> | 书名关键词 | 只返回 A 可售书籍；无匹配返回空列表；参数非法返回 VALIDATION_ERROR |
| viewDetail(listingId: int): Result\<BookListing> | 书籍标识 | 成功：BookListing（含当前状态）；失败：NOT_FOUND |

### 2.5 OrderService

| 操作 | 输入 | 输出/失败 |
|---|---|---|
| placeOrder(buyerId: int, listingId: int): Result\<OrderRecord> | 买家 id、书籍 id | 成功：新订单 N + 书籍 R；失败：BOOK_NOT_FOUND、NOT_AVAILABLE（当前非 A）、CONFLICT（已有有效订单/并发冲突） |
| cancelOrder(orderId: int, operatorId: int): Result\<Void> | 订单 id、操作人 id | 成功：订单 C、写 cancelTime、书籍 A；失败：ORDER_NOT_FOUND、NOT_OWNER；订单已是 C 且为本人时按幂等成功返回，不改任何数据 |
| listMyOrders(buyerId: int): Result\<List<OrderRecord>> | 买家 id | 返回该买家 N/C 历史订单，按下单时间倒序 |

### 2.6 BookListingRepository

| 操作 | 说明 |
|---|---|
| insert(listing: BookListing): int | 新增发布，返回 listingId |
| findById(listingId: int): BookListing? | 按标识查询，不存在返回 null |
| searchAvailable(keyword: String): List\<BookListing> | 书名模糊匹配且 listingStatus=A |
| updateStatus(listingId: int, status: ListingStatus): int | 返回受影响行数；0 表示未命中 |

### 2.7 OrderRepository

| 操作 | 说明 |
|---|---|
| insert(order: OrderRecord): int | 新增订单，返回 orderId；唯一索引冲突时抛 Conflict |
| findById(orderId: int): OrderRecord? | 按标识查询 |
| findActiveByListing(listingId: int): OrderRecord? | 查 listing_id 对应的 N 订单 |
| updateCancel(orderId: int, cancelTime: DateTime): int | 仅当 orderStatus=N 时改为 C；返回受影响行数，0 表示已取消/不存在 |
| findByBuyer(buyerId: int): List\<OrderRecord> | 查历史订单 |

### 2.8 Result\<T>

| 属性/操作 | 说明 |
|---|---|
| success: boolean | true 成功 / false 失败 |
| data: T | 成功时返回的数据 |
| errorCode: String | 失败错误码；成功为空 |
| message: String | 可读提示 |
| ok(data: T): Result\<T> | 构造成功结果 |
| fail(errorCode: String, message: String): Result\<T> | 构造失败结果 |

## 3 类间关系与多重性

| 关系 | 多重性 | 说明 |
|---|---|---|
| User — 发布 — BookListing | 1 : 0..* | 一个用户可发布 0 到多本书；每本书必须有且只有一个发布者 |
| User — 预留购买 — OrderRecord | 1 : 0..* | 一个买家可有多条历史订单；每条订单必须有一个买家 |
| BookListing — 产生 — OrderRecord | 1 : 0..* | 一本书可有多条历史订单；同一时刻 N 订单最多一条由唯一索引保证 |
| OrderService → BookListing、OrderRecord | 1 : 1 | 下单/取消读取、修改实体 |
| OrderService → BookListingRepository | 1 : 1 | 下单/取消时读取书籍、改状态 |
| OrderService → OrderRepository | 1 : 1 | 查有效订单、插入、取消 |
| ListingService → BookListingRepository | 1 : 1 | 发布、检索、详情 |
| Service ⇢ Result\<T> | 依赖 | 服务操作返回统一结果 |
| OrderService ⇢ BookListing / OrderRecord | 依赖 | 读取/修改实体状态 |

## 4 状态与不变量

- `ListingStatus`：A 可售（初始）/ R 已预留；不设 S 已售出。
- `OrderStatus`：N 有效（初始）/ C 已取消；只允许 N→C。
- 一本书同一时刻最多一条 N 订单；数据库由 `active_listing_id` 生成列 + UNIQUE 保证，服务层同时先检查。
- 取消只改订单状态与 cancelTime，不删除订单；书籍恢复 A。
- 只有订单买家本人可取消；身份判断 `OrderRecord.isBuyer(operatorId)`，数据库外键不表达。
- 下单“检查可售 + 插入 N 订单 + 书籍置 R”在同一个事务；任一步失败整体回滚。
- 越权、重复取消、并发冲突都返回错误码，不抛出未处理异常给界面。

## 5 关键操作与六个场景的对应

| 场景 | 触发操作 | 关键消息/约束 |
|---|---|---|
| S1 正常下单 | OrderService.placeOrder | findById → 检查 A → OrderRepository.insert(N) → BookListing.reserve()/updateStatus(R)；事务 |
| S2 正常取消 | OrderService.cancelOrder | findById → isBuyer(operatorId) → isActive() → updateCancel(C) → findById(listingId) → release() → updateStatus(A) |
| S3 取消后再次下单 | OrderService.placeOrder | 旧订单 C 的 active_listing_id 为 NULL；新订单 N 成功 |
| S4 两人并发下单 | OrderService.placeOrder | 唯一索引冲突；后提交者回滚，返回 CONFLICT |
| S5 越权取消 | OrderService.cancelOrder | isBuyer=false → NOT_OWNER，订单与书籍均不变 |
| S6 重复取消（含旧请求到达） | OrderService.cancelOrder | 已是 C，按幂等成功返回，不改 cancelTime/书籍；旧请求按 orderId 定位，不改新订单与当前 listing_status（BR-07） |

## 6 命名与实现约定

- 类名：实体用单数 PascalCase；服务 `*Service`；仓储 `*Repository`。
- 操作名：用小驼峰，动宾结构：`publishBook`、`searchBooks`、`viewDetail`、`placeOrder`、`cancelOrder`、`listMyOrders`、`markCancelled`、`isAvailable`。
- 错误码统一大写蛇形：`BOOK_NOT_FOUND`、`ORDER_NOT_FOUND`、`NOT_AVAILABLE`、`CONFLICT`、`NOT_OWNER`、`VALIDATION_ERROR`。
- 时间统一 `DateTime`；金额统一 `BigDecimal`（数据库 DECIMAL(8,2)）。
- 方法签名以本文件 v1.0 为准；如需增加，先全组确认并升 v1.1。
