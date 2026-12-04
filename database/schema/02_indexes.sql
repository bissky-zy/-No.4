-- =============================================================================
-- 检索字段与索引（对应刘铭睿主责：检索与查看 / 索引设计）
--
-- 设计原则：
--   1. 表级的主键、唯一键、外键在 01_create_tables.sql 中随表定义，本文件只建「查询用」索引；
--   2. 每条索引都对应一个真实用例的 WHERE / ORDER BY，没有对应查询的字段不建；
--   3. MySQL 会为外键自动创建索引（名字形如 fk_order_buyer）；
--      本文件用组合索引覆盖同名前缀后，可选择性删除自动索引（见文件末尾的注释）。
--
-- 执行顺序：在 01_create_tables.sql 之后执行本文件。
-- =============================================================================

SET NAMES utf8mb4;

-- -----------------------------------------------------------------------------
-- 1) UC2 按书名检索：SELECT ... WHERE title LIKE '数据%' AND listing_status='A'
--    书名是检索框主字段，前缀匹配可走索引。
-- -----------------------------------------------------------------------------
CREATE INDEX idx_book_title ON book_listing (title);

-- -----------------------------------------------------------------------------
-- 2) UC2 列表页：WHERE listing_status='A' ORDER BY publish_time DESC LIMIT 20
--    等值条件在前、排序字段在后，排序不再依赖临时表。
-- -----------------------------------------------------------------------------
CREATE INDEX idx_book_status_publish ON book_listing (listing_status, publish_time);

-- -----------------------------------------------------------------------------
-- 3) UC2 按成色筛选：WHERE listing_status='A' AND `condition`='九成新'
--    成色只有 4 个取值（低基数），单独建索引收益有限；
--    与状态组成联合索引后，可在过滤后直接回表，避免全表扫描。
-- -----------------------------------------------------------------------------
CREATE INDEX idx_book_status_condition ON book_listing (listing_status, `condition`);

-- -----------------------------------------------------------------------------
-- 4) UC5 我的订单：WHERE buyer_id=? ORDER BY create_time DESC LIMIT ?
--    组合索引同时满足等值过滤与排序分页。
-- -----------------------------------------------------------------------------
CREATE INDEX idx_order_buyer_time ON order_record (buyer_id, create_time);

-- -----------------------------------------------------------------------------
-- 5) 书籍成交历史 / 取消时回查：WHERE listing_id=?
-- -----------------------------------------------------------------------------
CREATE INDEX idx_order_listing ON order_record (listing_id);

-- -----------------------------------------------------------------------------
-- 6) 取消与过期检查：WHERE order_status='N'（低基数，仅在数据量大时启用）
--    默认不建：有效订单最多与书同量，且 uk_active_listing 已能快速定位。
-- -----------------------------------------------------------------------------
-- CREATE INDEX idx_order_status ON order_record (order_status);

-- =============================================================================
-- 索引整理（可选，执行前请先用 EXPLAIN 确认查询仍走索引）：
--   组合索引 (buyer_id, create_time) 已覆盖 buyer_id 前缀，
--   MySQL 为外键自动生成的 fk_order_buyer、fk_order_listing 可视为冗余：
-- ALTER TABLE order_record DROP INDEX fk_order_buyer;
--   （fk_order_listing 与 idx_order_listing 完全重复，可在建完组合索引后删除）
--
-- 检查执行计划：
-- EXPLAIN SELECT listing_id, title, price FROM book_listing
--   WHERE listing_status = 'A' ORDER BY publish_time DESC LIMIT 20;
--   预期 key = idx_book_status_publish，Extra 不含 Using filesort
--
-- EXPLAIN SELECT order_id, listing_id, order_status, create_time FROM order_record
--   WHERE buyer_id = 3 ORDER BY create_time DESC LIMIT 20;
--   预期 key = idx_order_buyer_time
-- =============================================================================
