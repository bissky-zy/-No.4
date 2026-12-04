-- =============================================================================
-- 约束有效性自动校验（可选执行，用于“选做：实际建表验证约束”）
-- 使用方式：mysql -u root -p <库名> < 02_constraint_tests.sql
-- 原理：用 CONTINUE HANDLER 捕获预期错误码，再判断是否真的被拦下；
--       正常输出 PASS，未拦住输出 FAIL，便于一眼验收。
-- 依赖：MySQL 8.0.16+（CHECK 约束自该版本起强制执行）
-- =============================================================================

SET NAMES utf8mb4;

-- -----------------------------------------------------------------------------
-- T1 唯一索引：同一本书不能有第二条有效订单（错误码 1062）
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS check_unique_active;
DELIMITER $$
CREATE PROCEDURE check_unique_active()
BEGIN
    DECLARE err_code INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR 1062 SET err_code = 1062;

    -- listing 16 在种子数据 + 走查脚本后应存在一条有效订单；这里直接插第二条
    INSERT INTO order_record (buyer_id, listing_id, order_status)
    VALUES (5, 16, 'N');

    IF err_code = 1062 THEN
        SELECT 'PASS' AS result, '第二条有效订单被 uk_active_listing 拒绝（1062）' AS detail;
    ELSE
        SELECT 'FAIL' AS result, '第二条有效订单未被拒绝，唯一约束失效' AS detail;
    END IF;
END$$
DELIMITER ;

-- -----------------------------------------------------------------------------
-- T2 CHECK 约束：状态与取消时间必须联动（错误码 3819）
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS check_cancel_time_rule;
DELIMITER $$
CREATE PROCEDURE check_cancel_time_rule()
BEGIN
    DECLARE err_code INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR 3819 SET err_code = 3819;

    -- 违反 ck_cancel_time：状态为 C 却没有取消时间
    INSERT INTO order_record (buyer_id, listing_id, order_status, cancel_time)
    VALUES (5, 11, 'C', NULL);

    IF err_code = 3819 THEN
        SELECT 'PASS' AS result, '状态 C 但 cancel_time 为空被 CHECK 拒绝（3819）' AS detail;
    ELSE
        SELECT 'FAIL' AS result, '非法状态组合未被拒绝' AS detail;
    END IF;
END$$
DELIMITER ;

-- -----------------------------------------------------------------------------
-- T3 外键：订单不能指向不存在的书籍（错误码 1452）
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS check_fk_listing;
DELIMITER $$
CREATE PROCEDURE check_fk_listing()
BEGIN
    DECLARE err_code INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR 1452 SET err_code = 1452;

    INSERT INTO order_record (buyer_id, listing_id, order_status)
    VALUES (2, 999999, 'N');

    IF err_code = 1452 THEN
        SELECT 'PASS' AS result, '指向不存在书籍被外键拒绝（1452）' AS detail;
    ELSE
        SELECT 'FAIL' AS result, '外键未生效' AS detail;
    END IF;
END$$
DELIMITER ;

-- -----------------------------------------------------------------------------
-- T4 生成列：取消订单后唯一键释放，可再次预订（错误码 0，即插入成功）
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS check_release_on_cancel;
DELIMITER $$
CREATE PROCEDURE check_release_on_cancel()
BEGIN
    DECLARE err_code INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET err_code = 1;

    START TRANSACTION;
    UPDATE order_record SET order_status = 'C', cancel_time = NOW()
    WHERE listing_id = 16 AND order_status = 'N';

    INSERT INTO order_record (buyer_id, listing_id, order_status)
    VALUES (6, 16, 'N');

    IF err_code = 0 THEN
        SELECT 'PASS' AS result, '取消后唯一键释放，可重新预订' AS detail;
    ELSE
        SELECT 'FAIL' AS result, '取消后仍无法重新预订' AS detail;
    END IF;
    ROLLBACK;
END$$
DELIMITER ;

CALL check_unique_active();
CALL check_cancel_time_rule();
CALL check_fk_listing();
CALL check_release_on_cancel();

DROP PROCEDURE IF EXISTS check_unique_active;
DROP PROCEDURE IF EXISTS check_cancel_time_rule;
DROP PROCEDURE IF EXISTS check_fk_listing;
DROP PROCEDURE IF EXISTS check_release_on_cancel;
