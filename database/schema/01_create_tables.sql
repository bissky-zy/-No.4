-- =============================================================================
-- 校园二手书交易平台 · 数据库结构 v1.0
-- 依据：实验一需求规格说明 v1.2、《实验二共享约定 v1.0》
-- 目标数据库：MySQL 8.0.16+（CHECK 约束自 8.0.16 起强制执行）
-- 执行顺序：01_create_tables.sql → 02_indexes.sql → data/01_seed.sql
-- =============================================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

DROP TABLE IF EXISTS order_record;
DROP TABLE IF EXISTS book_listing;
DROP TABLE IF EXISTS `user`;

SET FOREIGN_KEY_CHECKS = 1;

-- -----------------------------------------------------------------------------
-- 1. user 用户表
--    以账号唯一标识登录身份；密码只存哈希。
-- -----------------------------------------------------------------------------
CREATE TABLE `user` (
    user_id   INT          NOT NULL AUTO_INCREMENT COMMENT '用户标识',
    account   VARCHAR(30)  NOT NULL                COMMENT '登录账号，全平台唯一',
    password  VARCHAR(64)  NOT NULL                COMMENT '密码哈希值，不存明文',
    nickname  VARCHAR(30)  NOT NULL                COMMENT '显示昵称',
    contact   VARCHAR(50)  DEFAULT NULL            COMMENT '联系方式，可留空',
    PRIMARY KEY (user_id),
    UNIQUE KEY uk_user_account (account)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci
  COMMENT = '用户表';

-- -----------------------------------------------------------------------------
-- 2. book_listing 书籍发布表
--    listing_status：A 可售 / R 已预留
--    condition：成色四档；price：1—500 元（二手教材合理区间）
-- -----------------------------------------------------------------------------
CREATE TABLE book_listing (
    listing_id     INT           NOT NULL AUTO_INCREMENT COMMENT '书籍发布标识',
    seller_id      INT           NOT NULL                COMMENT '发布者（卖家）',
    title          VARCHAR(100)  NOT NULL                COMMENT '书名',
    author         VARCHAR(50)   NOT NULL                COMMENT '作者',
    isbn           VARCHAR(20)   DEFAULT NULL            COMMENT 'ISBN，旧书可留空',
    `condition`    VARCHAR(10)   NOT NULL                COMMENT '成色：全新/九成新/八成新/七成新及以下',
    price          DECIMAL(8, 2) NOT NULL                COMMENT '售价（元）',
    description    TEXT          DEFAULT NULL            COMMENT '书籍描述',
    listing_status CHAR(1)       NOT NULL DEFAULT 'A'    COMMENT 'A 可售 / R 已预留',
    publish_time   DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发布时间',
    PRIMARY KEY (listing_id),
    CONSTRAINT fk_book_seller FOREIGN KEY (seller_id) REFERENCES `user` (user_id),
    CONSTRAINT ck_book_condition CHECK (
        `condition` IN ('全新', '九成新', '八成新', '七成新及以下')
    ),
    CONSTRAINT ck_book_price CHECK (price >= 1 AND price <= 500),
    CONSTRAINT ck_book_status CHECK (listing_status IN ('A', 'R'))
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci
  COMMENT = '书籍发布表';

-- -----------------------------------------------------------------------------
-- 3. order_record 订单表
--    业务约束：同一本书同一时刻最多 1 条有效订单；已取消订单保留为历史。
--    实现：生成列 active_listing_id（有效订单取 listing_id，否则 NULL）+ 唯一索引。
-- -----------------------------------------------------------------------------
CREATE TABLE order_record (
    order_id          INT      NOT NULL AUTO_INCREMENT COMMENT '订单标识',
    buyer_id          INT      NOT NULL                COMMENT '买家',
    listing_id        INT      NOT NULL                COMMENT '被预订的书籍',
    order_status      CHAR(1)  NOT NULL DEFAULT 'N'    COMMENT 'N 有效 / C 已取消',
    create_time       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '下单时间',
    cancel_time       DATETIME DEFAULT NULL            COMMENT '取消时间，未取消为 NULL',
    active_listing_id INT GENERATED ALWAYS AS
        (IF(order_status = 'N', listing_id, NULL)) STORED
        COMMENT '生成列：有效订单取 listing_id，已取消为 NULL，用于唯一约束',
    PRIMARY KEY (order_id),
    UNIQUE KEY uk_active_listing (active_listing_id),
    CONSTRAINT fk_order_buyer FOREIGN KEY (buyer_id) REFERENCES `user` (user_id),
    CONSTRAINT fk_order_listing FOREIGN KEY (listing_id) REFERENCES book_listing (listing_id),
    CONSTRAINT ck_order_status CHECK (order_status IN ('N', 'C')),
    CONSTRAINT ck_cancel_time CHECK (
        (order_status = 'N' AND cancel_time IS NULL) OR
        (order_status = 'C' AND cancel_time IS NOT NULL)
    )
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci
  COMMENT = '订单表（下单预留与取消历史）';
