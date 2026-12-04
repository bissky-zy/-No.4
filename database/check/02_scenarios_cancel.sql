-- =============================================================================
-- 取消侧场景走查（S4–S5）—— 对应王伟霁主责：订单历史与取消规则
-- 使用方式：mysql -u root -p book_market < check/02_scenarios_cancel.sql
-- 前置：先执行 01_scenarios_order.sql（其中 901 是买家 3 的有效订单）
-- =============================================================================

SET NAMES utf8mb4;
SET autocommit = 0;

-- -----------------------------------------------------------------------------
-- S4 非买家取消：当前登录用户为 5，试图取消买家 3 的订单 901
--     预期：影响行数 0（应用层据此返回“无权取消”），订单与书籍均不变
--     依据：外键只保证 buyer_id 指向真实用户，无法表达“是不是当前登录人”，
--           身份校验必须在应用层；SQL 用 buyer_id = 当前用户 兜底。
-- -----------------------------------------------------------------------------
UPDATE order_record
SET order_status = 'C', cancel_time = NOW()
WHERE order_id = 901
  AND order_status = 'N'
  AND buyer_id = 5;

SELECT 'S4 越权取消' AS step, ROW_COUNT() AS affected_rows;   -- 预期 0

SELECT 'S4 订单未被修改' AS step, order_id, buyer_id, order_status, cancel_time
FROM order_record WHERE order_id = 901;

-- -----------------------------------------------------------------------------
-- S5 重复取消（幂等）：订单 900 已是 C，再次提交取消
--     预期：影响行数 0，cancel_time 不被覆盖
-- -----------------------------------------------------------------------------
START TRANSACTION;
SET @old_cancel_time = (SELECT cancel_time FROM order_record WHERE order_id = 900);

UPDATE order_record
SET order_status = 'C', cancel_time = NOW()
WHERE order_id = 900 AND order_status = 'N';     -- 条件不成立，不会命中

SELECT 'S5 重复取消' AS step,
       ROW_COUNT()                                                                AS affected_rows,
       (SELECT cancel_time FROM order_record WHERE order_id = 900) = @old_cancel_time AS cancel_time_unchanged;
COMMIT;

-- -----------------------------------------------------------------------------
-- 附加：取消率的粗口径统计（订单历史保留的直接收益）
-- -----------------------------------------------------------------------------
SELECT COUNT(*)                                                        AS total_orders,
       SUM(CASE WHEN order_status = 'C' THEN 1 ELSE 0 END)             AS cancelled_orders,
       ROUND(SUM(CASE WHEN order_status = 'C' THEN 1 ELSE 0 END) / COUNT(*) * 100, 1) AS cancel_rate_pct
FROM order_record;

SELECT '取消场景走查结束' AS step;
