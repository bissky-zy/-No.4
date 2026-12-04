# 数据库设计（实验二）· 校园二手书交易平台

本目录是《软件工程导论实验》实验二（数据库设计）的可执行产物，对应实验一需求 v1.2 与
《实验二共享约定 v1.0》。设计文档（Word 报告）见各自提交的 `学号_姓名_实验二.docx`。

- 目标数据库：**MySQL 8.0.16+**（CHECK 约束自 8.0.16 起强制执行）
- 字符集：`utf8mb4` / `utf8mb4_0900_ai_ci`；引擎：`InnoDB`
- 结构版本：**v1.0**（2026-12-04）

## 目录结构

```
database/
├─ schema/
│  ├─ 01_create_tables.sql   建库建表：三张表、主外键、唯一键、CHECK、生成列
│  └─ 02_indexes.sql         检索索引（对应报告 3.3.5 / 3.5.2 的索引设计）
├─ data/
│  └─ 01_seed.sql            演示数据（6 用户 / 6 本书 / 5 条订单，含已取消历史）
├─ check/
│  ├─ 01_scenarios_order.sql   订单侧走查 S1–S3（正常下单、取消后重下、重复下单）—— 易文俊
│  ├─ 02_scenarios_cancel.sql  取消侧走查 S4–S5（越权取消、重复取消幂等）—— 王伟霁
│  └─ 03_constraint_tests.sql  约束自动校验（唯一 / CHECK / 外键 / 生成列释放）—— 刘铭睿
└─ docs/
   └─ 数据字典.md            与报告 3.3 节一致的数据字典
```

## 执行方式

```bash
# 1. 建库
mysql -u root -p -e "CREATE DATABASE book_market DEFAULT CHARACTER SET utf8mb4;"

# 2. 建表 + 索引
mysql -u root -p book_market < schema/01_create_tables.sql
mysql -u root -p book_market < schema/02_indexes.sql

# 3. 灌入演示数据（自带一条自检查询：每本书的有效订单数应 ≤ 1）
mysql -u root -p book_market < data/01_seed.sql

# 4. 跑场景走查（打印操作前后的对照结果）
mysql -u root -p book_market < check/01_scenarios_order.sql
mysql -u root -p book_market < check/02_scenarios_cancel.sql

# 5. 可选：约束自动校验（输出 PASS / FAIL）
mysql -u root -p book_market < check/03_constraint_tests.sql
```

> 也可以把整个目录拷进 Navicat / DBeaver / DataGrip，按 1→2→3 的顺序执行脚本。

## 与分工的对应关系

| 文件 / 内容 | 负责人 | 说明 |
|---|---|---|
| `user`、`book_listing` 表结构 | 张弋 | 含成色、价格、状态约束 |
| `order_record` 表结构、生成列与唯一约束 | 易文俊 | 下单预留与取消历史 |
| 订单历史与取消规则、表间关系图 | 王伟霁 | 取消只改状态、不删记录 |
| `02_indexes.sql`、走查脚本、数据字典整合 | 刘铭睿 | 检索字段与索引、规范化与场景走查、一致性核对 |

## 三条硬约束在代码中的落点

| 规则 | 落点 | 验证方式 |
|---|---|---|
| 一本书同一时刻最多 1 条有效订单 | `order_record.active_listing_id` 生成列 + `uk_active_listing` 唯一索引 | `check/03_constraint_tests.sql` 的 T1（预期 1062） |
| 取消只改订单、不动订单记录 | `order_status` N→C + `cancel_time`，无 DELETE 语句 | `check/01_scenarios_order.sql` 的 S2、`check/02_scenarios_cancel.sql` 的 S5 |
| 下单「查可售 + 建单 + 改状态」同事务 | 应用层事务（本目录只提供数据层佐证） | S1 的事务写法；S3 说明并发下由唯一索引兜底 |

## 常见问题

| 现象 | 原因 | 处理 |
|---|---|---|
| `ERROR 3823` 或 CHECK 不生效 | MySQL 版本 < 8.0.16，CHECK 被解析但不执行 | 升级到 8.0.16+，或改用触发器 |
| `ERROR 1061 Duplicate key name` | 重复执行了 `02_indexes.sql` | 索引已存在，先 `DROP INDEX` 再建，或跳过 |
| `ERROR 1062 Duplicate entry` 插订单 | 该书已有有效订单，属于**预期行为** | 走 S2 先取消再下单 |
| 插入订单报 `ERROR 3819` | 违反了 `ck_cancel_time`（状态与取消时间不配套） | 取消时同时写 `cancel_time` |
| 中文乱码 | 客户端字符集不是 utf8mb4 | 连接串加 `?characterEncoding=utf8` 或先 `SET NAMES utf8mb4;` |

## 变更记录

| 版本 | 日期 | 变更 |
|---|---|---|
| v1.0 | 2026-12-04 | 首版：三张表、主外键、CHECK、生成列唯一约束、5 条检索索引、走查脚本 |
