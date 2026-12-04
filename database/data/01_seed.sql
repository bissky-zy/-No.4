-- =============================================================================
-- 演示数据（可直接执行，用于走查与演示）
-- 数据设计意图：
--   · 6 位用户、6 本书，覆盖可售(A)与已预留(R)两种状态
--   · 5 条订单：listing 12 与 15 各有 1 条有效订单 + 1 条历史取消订单
--     —— 用来验证「一本书可有多条历史订单，但最多一条有效订单」
-- =============================================================================

SET NAMES utf8mb4;

INSERT INTO `user` (user_id, account, password, nickname, contact) VALUES
    (1, 'zhangyi',  SHA2('pass1234', 256), '张弋',   '13800000001'),
    (2, 'wangwj',   SHA2('pass1234', 256), '王伟霁', '13800000002'),
    (3, 'yiwj',     SHA2('pass1234', 256), '易文俊', '13800000003'),
    (4, 'liumingr', SHA2('pass1234', 256), '刘铭睿', '13800000004'),
    (5, 'buyer05',  SHA2('pass1234', 256), '赵一',   NULL),
    (6, 'buyer06',  SHA2('pass1234', 256), '钱二',   '13800000006');

INSERT INTO book_listing
    (listing_id, seller_id, title, author, isbn, `condition`, price, description, listing_status, publish_time) VALUES
    (11, 1, '高等数学（第七版）上册', '同济大学数学系', '9787040396638', '九成新', 25.00, '有少量笔记，无缺页', 'A', '2026-12-01 09:00:00'),
    (12, 1, '数据结构（C语言版）',   '严蔚敏',        '9787302147510', '八成新', 18.50, '书角有磨损',       'R', '2026-12-01 09:10:00'),
    (13, 2, '大学英语综合教程 1',   '李荫华',        NULL,            '全新',   32.00, '未拆封',           'A', '2026-12-02 10:00:00'),
    (14, 3, '线性代数（第六版）',   '同济大学数学系', '9787040396614', '九成新', 15.00, NULL,               'A', '2026-12-02 11:30:00'),
    (15, 4, '操作系统概念（第九版）', 'Abraham Silberschatz', '9787111604365', '七成新及以下', 45.00, '有划线', 'R', '2026-12-03 08:20:00'),
    (16, 2, '计算机网络（第七版）', '谢希仁',        '9787121302954', '八成新', 22.00, '目录页有签名',     'A', '2026-12-03 15:40:00');

-- 有效订单：listing 12 被易文俊(3) 预订，listing 15 被赵一(5) 预订
-- 历史订单：listing 12 曾被刘铭睿(4) 预订后取消；listing 15 曾被钱二(6) 取消
-- 另外一条 listing 13 的取消订单，用于演示「取消后书籍恢复可售」
INSERT INTO order_record
    (order_id, buyer_id, listing_id, order_status, create_time, cancel_time) VALUES
    (100, 3, 12, 'N', '2026-12-03 09:00:00', NULL),
    (101, 5, 15, 'N', '2026-12-03 09:30:00', NULL),
    (102, 4, 12, 'C', '2026-12-02 14:00:00', '2026-12-02 15:10:00'),
    (103, 6, 15, 'C', '2026-12-02 16:00:00', '2026-12-02 16:05:00'),
    (104, 6, 13, 'C', '2026-12-02 17:00:00', '2026-12-02 18:00:00');

-- 自检：每本书的有效订单条数必须 ≤ 1
SELECT l.listing_id,
       l.title,
       l.listing_status,
       SUM(CASE WHEN o.order_status = 'N' THEN 1 ELSE 0 END) AS active_orders,
       COUNT(o.order_id)                                      AS total_orders
FROM book_listing l
         LEFT JOIN order_record o ON o.listing_id = l.listing_id
GROUP BY l.listing_id, l.title, l.listing_status
ORDER BY l.listing_id;
-- 预期：active_orders 全部为 0 或 1；listing 12、15 各有 2 条历史订单、1 条有效订单
