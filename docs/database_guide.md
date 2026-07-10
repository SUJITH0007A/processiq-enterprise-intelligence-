# ProcessIQ — Database Guide

## Overview

ProcessIQ uses PostgreSQL as its analytical data store. The database has two schemas:

- **`staging`** — Raw landing zone for CSV imports (all TEXT columns, no constraints)
- **`analytics`** — Cleaned, typed, and constrained production tables

---

## Prerequisites

- PostgreSQL 15 or higher
- A database user with `CREATE SCHEMA`, `CREATE TABLE`, and `USAGE` privileges

---

## Creating the Database

```sql
-- Connect as the postgres superuser
CREATE DATABASE processiq
    WITH ENCODING = 'UTF8'
    LC_COLLATE = 'en_US.UTF-8'
    LC_CTYPE = 'en_US.UTF-8'
    TEMPLATE = template0;

-- Optional: create a dedicated user
CREATE USER processiq_user WITH PASSWORD 'your_secure_password';
GRANT ALL PRIVILEGES ON DATABASE processiq TO processiq_user;
```

---

## Schema Setup

Run the DDL scripts in order:

```bash
# From the project root
psql -U postgres -d processiq -f sql/ddl/01_create_schema.sql
psql -U postgres -d processiq -f sql/ddl/02_staging_tables.sql
psql -U postgres -d processiq -f sql/ddl/03_production_tables.sql
psql -U postgres -d processiq -f sql/ddl/04_indexes.sql
psql -U postgres -d processiq -f sql/ddl/05_views.sql
psql -U postgres -d processiq -f sql/ddl/06_materialized_views.sql
```

Or let the Python pipeline handle it:

```bash
python -m src.main --step schema
```

---

## Schema Summary

### Staging Tables (9 tables)

| Table | CSV Source | Purpose |
|-------|-----------|---------|
| `staging.stg_customers` | olist_customers_dataset.csv | Customer demographics |
| `staging.stg_sellers` | olist_sellers_dataset.csv | Seller info |
| `staging.stg_geolocation` | olist_geolocation_dataset.csv | ZIP code coordinates |
| `staging.stg_products` | olist_products_dataset.csv | Product catalog |
| `staging.stg_orders` | olist_orders_dataset.csv | Order headers |
| `staging.stg_order_items` | olist_order_items_dataset.csv | Line items |
| `staging.stg_order_payments` | olist_order_payments_dataset.csv | Payments |
| `staging.stg_order_reviews` | olist_order_reviews_dataset.csv | Reviews |
| `staging.stg_product_category_translation` | product_category_name_translation.csv | Category names |

### Production Tables (9 tables)

All tables in the `analytics` schema with proper data types, primary keys, foreign keys, and CHECK constraints. See [Data Dictionary](data_dictionary.md) for column-level detail.

### Views (5 views)

| View | Purpose |
|------|---------|
| `v_order_details` | Wide fact table joining orders, items, customers, products, sellers |
| `v_customer_orders` | Customer-level aggregation (orders, spend, avg review) |
| `v_seller_performance` | Seller KPIs (revenue, delivery, reviews) |
| `v_product_performance` | Product KPIs (units, revenue, avg score) |
| `v_delivery_performance` | Order-level delivery metrics with SLA flag |

### Materialized Views (4 views)

| Materialized View | Purpose | Refresh |
|-------------------|---------|---------|
| `mv_monthly_revenue` | Monthly revenue with growth and running total | After each load |
| `mv_customer_rfm` | RFM segmentation scores and segments | After each load |
| `mv_seller_scorecard` | Seller performance scorecard | After each load |
| `mv_delivery_sla` | Monthly SLA compliance and delivery KPIs | After each load |

**Refreshing materialized views:**

```sql
REFRESH MATERIALIZED VIEW analytics.mv_monthly_revenue;
REFRESH MATERIALIZED VIEW analytics.mv_customer_rfm;
REFRESH MATERIALIZED VIEW analytics.mv_seller_scorecard;
REFRESH MATERIALIZED VIEW analytics.mv_delivery_sla;
```

Or via Python:

```bash
python -m src.main --step refresh
```

---

## Useful Queries

### Check row counts

```sql
SELECT
    schemaname,
    relname AS table_name,
    n_live_tup AS row_count
FROM pg_stat_user_tables
WHERE schemaname = 'analytics'
ORDER BY n_live_tup DESC;
```

### Check indexes

```sql
SELECT
    indexname,
    tablename,
    indexdef
FROM pg_indexes
WHERE schemaname = 'analytics'
ORDER BY tablename, indexname;
```

### Check foreign key constraints

```sql
SELECT
    tc.constraint_name,
    tc.table_name,
    kcu.column_name,
    ccu.table_name AS foreign_table,
    ccu.column_name AS foreign_column
FROM information_schema.table_constraints tc
JOIN information_schema.key_column_usage kcu
    ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage ccu
    ON tc.constraint_name = ccu.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY'
  AND tc.table_schema = 'analytics';
```

---

## Performance Tips

1. **Run `ANALYZE`** after loading data to update query planner statistics:
   ```sql
   ANALYZE analytics.orders;
   ANALYZE analytics.order_items;
   ```

2. **Increase `work_mem`** for complex analytics queries:
   ```sql
   SET work_mem = '256MB';
   ```

3. **Use `EXPLAIN ANALYZE`** to profile slow queries:
   ```sql
   EXPLAIN ANALYZE SELECT ...;
   ```
