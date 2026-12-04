-- =============================================================================
-- 订单侧场景走查（S1–S3）—— 对应易文俊主责：order_record 表结构 + 下单预留场景
-- 使用方式：mysql -u root -p book_market < check/01_scenarios_order.sql
-- 说明：每个场景打印「操作前 / 操作后」的查询结果，与报告 3.5.3 的“预期变化”对照。
--       会故意触发数据库错误的断言放在 03_constraint_tests.sql，避免本脚本中断。
-- =============================================================================

SET NAMES utf8mb4;
SET autocommit = 0;

-- 重置本次走查数据（order_id >= 900 为走查专用，不影响种子数据）
DELETE FROM order_record WHERE order_id >= 900;
UPDATE book_listing SET listing_status = 'A' WHERE listing_id = 16;
COMMIT;

-- -----------------------------------------------------------------------------
-- S1 正常下单：买家 2 预订 listing 16（当前 A，无有效订单）
--     预期：新增 1 条 N 订单（order_id=900），active_listing_id=16；listing 16 变为 R
-- -----------------------------------------------------------------------------
START TRANSACTION;
SELECT 'S1 操作前' AS step,
       (SELECT listing_status FROM book_listing WHERE listing_id = 16)                   AS book_status,
       (SELECT COUNT(*) FROM order_record WHERE listing_id = 16 AND order_status = 'N')  AS active_orders;

INSERT INTO order_record (order_id, buyer_id, listing_id, order_status, create_time)
VALUES (900, 2, 16, 'N', NOW());

UPDATE book_listing SET listing_status = 'R' WHERE listing_id = 16;

SELECT 'S1 操作后' AS step,
       (SELECT listing_status FROM book_listing WHERE listing_id = 16)                   AS book_status,
       (SELECT COUNT(*) FROM order_record WHERE listing_id = 16 AND order_status = 'N')  AS active_orders,
       (SELECT active_listing_id FROM order_record WHERE order_id = 900)                 AS active_listing_id;
COMMIT;

-- -----------------------------------------------------------------------------
-- S2 取消后再次下单：取消 900，再由买家 3 重新下单 listing 16
--     预期：900 变 C 且写 cancel_time、active_listing_id 变 NULL；
--           listing 16 回到 A；新增 901（N，active_listing_id=16）；listing 16 历史共 2 条
-- -----------------------------------------------------------------------------
START TRANSACTION;

UPDATE order_record
SET order_status = 'C', cancel_time = NOW()
WHERE order_id = 900 AND order_status = 'N';

UPDATE book_listing SET listing_status = 'A' WHERE listing_id = 16;

SELECT 'S2 取消后' AS step,
       (SELECT CONCAT(order_status, ' / active=', IFNULL(active_listing_id, 'NULL'))
        FROM order_record WHERE order_id = 900)                                          AS order_900,
       (SELECT listing_status FROM book_listing WHERE listing_id = 16)                   AS book_status;

INSERT INTO order_record (order_id, buyer_id, listing_id, order_status, create_time)
VALUES (901, 3, 16, 'N', NOW());

UPDATE book_listing SET listing_status = 'R' WHERE listing_id = 16;

SELECT 'S2 重新下单后' AS step,
       (SELECT COUNT(*) FROM order_record WHERE listing_id = 16)                         AS history_orders,
       (SELECT COUNT(*) FROM order_record WHERE listing_id = 16 AND order_status = 'N')  AS active_orders,
       (SELECT listing_status FROM book_listing WHERE listing_id = 16)                   AS book_status;
COMMIT;

-- -----------------------------------------------------------------------------
-- S3 重复/并发下单：listing 16 已有有效订单 901，再插入一条 N 订单
--     预期：被唯一索引 uk_active_listing 拒绝（错误 1062），整笔回滚
--     本脚本不直接执行该语句（会中断），断言见 check/03_constraint_tests.sql 的 T1；
--     下面一行可直接在客户端手工执行以观察报错：
-- INSERT INTO order_record (buyer_id, listing_id, order_status) VALUES (5, 16, 'N');
-- -----------------------------------------------------------------------------
SELECT 'S3 当前有效订单' AS step,
       order_id, buyer_id, listing_id, order_status, active_listing_id
FROM order_record
WHERE listing_id = 16 AND order_status = 'N';

SELECT 'S3 结束' AS step;

-- 可选：清理走查数据
-- DELETE FROM order_record WHERE order_id >= 900;
-- UPDATE book_listing SET listing_status = 'A' WHERE listing_id = 16;
