# B · 交叉检查记录：C 的对象—消息表与协作图（v1.0）

> 检查人：B 易文俊（32406300007）　被检查人：C 王伟霁（32406300042）  
> 日期：2026-12-17  
> 检查依据：《实验三 全组设计约定 v1.1》第 5、6、9.1 节（B 查 C 的对象与消息是否匹配顺序图）；B 顺序图 SQ-01/SQ-02 v1.0；A 类图 v1.0。  
> 被检查文件：`CO-01_下单协作图_v1.0.png`、`CO-02_取消协作图_v1.0.png`、`C_对象-消息对应表_v1.0.md`。  
> 说明：B 负责核对 C 的对象连接、消息方向、编号、返回和类操作归属是否与 B 的顺序图一致；发现问题由 C 修订，B 不直接修改 C 的成果文件。

## 1. 检查结论

- **已确认符合**：CO-01 与 SQ-01 的对象连接、消息 1—14、方向、返回和操作归属逐条对应；CO-02 与 SQ-02 的对象连接、消息 1—18（表中 C1—C18）、方向、返回和操作归属逐条对应；取消顺序图 v1.1 新增的 `findById(listingId) → release() → updateStatus(A)` 已在协作图和消息表中体现。
- **确认版本**：C 文件开头注明“B 的顺序图（SQ-01/SQ-02，待 B 确认最终版本）”；本记录确认 B 的 **SQ-01/SQ-02 v1.0** 为最终版本，C 可按此版本定稿。
- **待 C 确认的文字建议（1 项）**：C 的 `C_对象-消息对应表_v1.0.md` 1.1 节 CONFLICT 行、`CO-01_下单协作图_v1.0.png` 底部 alt 说明均写“insert / updateStatus 唯一键冲突”。按数据模型，`uk_active_listing` 建在 `order_record` 表上，唯一索引冲突实际由消息 10 `insert(new OrderRecord(N))` 触发；消息 12 `updateStatus(listingId, R)` 更新的是 `book_listing`，不会触发该唯一索引。建议改为“消息 10 insert 命中 `uk_active_listing` 时返回 CONFLICT；同一事务中 updateStatus 失败也整体回滚”。**该项只涉及文字口径，不影响对象连接、消息编号、方向、调用顺序的对应关系。**
- **一致性补充说明（非对象/消息对应问题）**：C 表 2.1 另列出“ORDER_NOT_FOUND（书籍侧）：C12 findById(listingId)=null → 事务回滚”。该分支在 B 的 SQ-02 alt 中未单独画出；正常数据下 `order_record.listing_id` 外键约束保证书籍存在，建议保留为数据一致性说明，不影响 S1—S6 走查。

## 2. 逐项检查表

| 序号 | 位置 | 结论 | 检查内容 / 依据 | 处理 / 确认 |
| --- | --- | --- | --- | --- |
| 1 | CO-01 对象连接 | 符合 | 买家—OrderService、OrderService—BookListingRepository、OrderService—OrderRepository、OrderService—BookListing；与 SQ-01 一致 | 保留 |
| 2 | CO-01 消息 1—14 | 符合 | 编号、方向、返回与 SQ-01 的 14 条消息一致；含 findById、isAvailable、findActiveByListing、reserve、insert、updateStatus | 保留 |
| 3 | CO-01 操作归属 | 符合 | insert/findActiveByListing 属 OrderRepository；findById/updateStatus 属 BookListingRepository；isAvailable/reserve 属 BookListing；placeOrder 属 OrderService | 保留 |
| 4 | CO-02 对象连接 | 符合 | 买家—OrderService、OrderService—OrderRepository、OrderService—OrderRecord、OrderService—BookListingRepository、OrderService—BookListing；与 SQ-02 一致 | 保留 |
| 5 | CO-02 消息 1—18（C1—C18） | 符合 | 编号、方向、返回与 SQ-02 的 18 条消息一致；含 v1.1 的 C12—C17 findById(listingId) → release() → updateStatus(A) | 保留 |
| 6 | CO-02 操作归属 | 符合 | updateCancel 属 OrderRepository；isBuyer/isActive/markCancelled 属 OrderRecord；findById/updateStatus 属 BookListingRepository；release 属 BookListing；cancelOrder 属 OrderService | 保留 |
| 7 | 取消分支与场景 | 符合 | ORDER_NOT_FOUND、NOT_OWNER、已 C 幂等、旧请求不影响新订单（BR-07）与 SQ-02、S2/S5/S6 一致；C 表中“已 C”不调用 C8/C10/C12—C17 | 保留 |
| 8 | CONFLICT 措辞（C 表 1.1；CO-01 alt） | 建议修订 | 两处均写“insert/updateStatus 唯一键冲突”；实际唯一索引 `uk_active_listing` 在 `order_record` 上，冲突点在消息 10 insert；updateStatus 不会触发该索引，只可能作为事务内其他写库失败触发回滚 | 待 C 确认并统一文字；不改变模型结构 |
| 9 | B 顺序图最终版本 | 已确认 | C 文件“B 的顺序图（SQ-01/SQ-02，待 B 确认最终版本）”；B 以 `SQ-01_下单顺序图_v1.0.png`、`SQ-02_取消顺序图_v1.0.png` 为最终版 | C 可按此定稿 |
| 10 | 书籍侧 null 分支（C 表 2.1） | 补充说明 | C 补充了 C12 书籍侧 null 的事务回滚说明；B 的 SQ-02 alt 未单列；正常数据下不应出现 | 作为一致性说明保留即可 |

## 3. 复核方式

1. C 确认 CONFLICT 文字建议（第 8 项）：可将 C 表 1.1 CONFLICT 行与 CO-01 alt 改为“消息 10 insert 命中 `uk_active_listing` → CONFLICT，事务回滚；updateStatus 失败亦回滚”；如保留原措辞，请在 C 的文件中注明“实际冲突点为 insert”；  
2. B 按 SQ-01/SQ-02 v1.0 逐条复核 CO-01/CO-02 与 C 表，确认后在 `B_交叉检查记录_C对象与消息_v1.0.md` 中更新状态；  
3. 其余对象连接、消息编号、方向、返回和操作归属已确认，无需修改。  
4. 本记录与 B 的 `B_顺序图说明_v1.0.md`、SQ-01/SQ-02 一起提交至 `GitHub仓库_lab1/design/`。
