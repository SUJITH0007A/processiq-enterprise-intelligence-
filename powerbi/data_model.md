# ProcessIQ — Power BI Data Model

## Overview

The Power BI data model follows a **Star Schema** design optimized for fast aggregation and intuitive report building. Fact tables sit at the center, surrounded by dimension tables linked via single-direction relationships.

---

## Star Schema Design

```mermaid
erDiagram
    DIM_CUSTOMERS ||--o{ FACT_ORDERS : "customer_id"
    FACT_ORDERS ||--o{ FACT_ORDER_ITEMS : "order_id"
    FACT_ORDERS ||--o{ FACT_ORDER_PAYMENTS : "order_id"
    FACT_ORDERS ||--o{ FACT_ORDER_REVIEWS : "order_id"
    DIM_PRODUCTS ||--o{ FACT_ORDER_ITEMS : "product_id"
    DIM_SELLERS ||--o{ FACT_ORDER_ITEMS : "seller_id"
    DIM_CATEGORIES ||--o{ DIM_PRODUCTS : "product_category_name"
    DIM_DATE ||--o{ FACT_ORDERS : "order_date_key"
    DIM_GEOGRAPHY ||--o{ DIM_CUSTOMERS : "zip_code_prefix"
```

---

## Table Definitions

### Fact Tables

| Table | Source | Grain | Description |
|-------|--------|-------|-------------|
| `Fact_Orders` | `analytics.orders` | One row per order | Order header with lifecycle timestamps |
| `Fact_OrderItems` | `analytics.order_items` | One row per item per order | Line-level revenue and freight |
| `Fact_OrderPayments` | `analytics.order_payments` | One row per payment per order | Payment method and value |
| `Fact_OrderReviews` | `analytics.order_reviews` | One row per review per order | Satisfaction scores |

### Dimension Tables

| Table | Source | Description |
|-------|--------|-------------|
| `Dim_Customers` | `analytics.customers` | Customer demographics and geography |
| `Dim_Products` | `analytics.products` | Product catalog with dimensions |
| `Dim_Sellers` | `analytics.sellers` | Seller info and location |
| `Dim_Categories` | `analytics.product_category_translation` | Portuguese → English category names |
| `Dim_Date` | Generated in Power Query | Calendar table for time intelligence |
| `Dim_Geography` | `analytics.geolocation` (aggregated) | ZIP-level lat/lng for mapping |

### Measures Table

A disconnected `_Measures` table holds all DAX measures, organized into display folders for clean navigation.

---

## Relationships

| From Table | From Column | To Table | To Column | Cardinality | Direction |
|------------|------------|----------|-----------|-------------|-----------|
| Fact_Orders | customer_id | Dim_Customers | customer_id | Many-to-One | Single |
| Fact_Orders | order_date_key | Dim_Date | date_key | Many-to-One | Single |
| Fact_OrderItems | order_id | Fact_Orders | order_id | Many-to-One | Single |
| Fact_OrderItems | product_id | Dim_Products | product_id | Many-to-One | Single |
| Fact_OrderItems | seller_id | Dim_Sellers | seller_id | Many-to-One | Single |
| Fact_OrderPayments | order_id | Fact_Orders | order_id | Many-to-One | Single |
| Fact_OrderReviews | order_id | Fact_Orders | order_id | Many-to-One | Single |
| Dim_Products | product_category_name | Dim_Categories | product_category_name | Many-to-One | Single |

---

## Data Types

### Fact_Orders Columns

| Column | Power BI Type | Format |
|--------|--------------|--------|
| order_id | Text | — |
| customer_id | Text | — |
| order_status | Text | — |
| order_purchase_timestamp | DateTime | yyyy-MM-dd HH:mm |
| order_approved_at | DateTime | yyyy-MM-dd HH:mm |
| order_delivered_carrier_date | DateTime | yyyy-MM-dd HH:mm |
| order_delivered_customer_date | DateTime | yyyy-MM-dd HH:mm |
| order_estimated_delivery_date | DateTime | yyyy-MM-dd HH:mm |
| order_date_key | Date | yyyy-MM-dd |

### Dim_Date Columns

| Column | Type | Description |
|--------|------|-------------|
| date_key | Date | PK — single date |
| year | Whole Number | Calendar year |
| quarter | Whole Number | Q1-Q4 |
| month_number | Whole Number | 1-12 |
| month_name | Text | January-December |
| week_number | Whole Number | ISO week |
| day_of_week | Whole Number | 1-7 |
| day_name | Text | Monday-Sunday |
| is_weekend | TRUE/FALSE | Weekend flag |
| year_month | Text | "2018-03" sortable label |

---

## Performance Optimizations

1. **Disable Auto Date/Time** — Use the custom `Dim_Date` table instead.
2. **Set data types in Power Query** before loading — avoids implicit conversions.
3. **Remove unused columns** — Drop `geolocation_id`, staging artifacts, etc.
4. **Pre-aggregate geolocation** — One row per ZIP code (avg lat/lng).
5. **Integer date keys** — `order_date_key = YYYYMMDD` for fast filtering.
