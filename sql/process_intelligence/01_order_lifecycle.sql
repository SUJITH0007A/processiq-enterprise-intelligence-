-- ============================================================
-- ProcessIQ — Process Intelligence: Order Lifecycle
-- ============================================================
-- Celonis-inspired metrics:
--   • Order-to-Delivery Cycle Time (full lifecycle)
--   • Status flow timestamps
--   • Lifecycle duration breakdown by stage
--   • Order status distribution
--   • Lifecycle stage completion rates
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- PI-01. Order Lifecycle — Full Duration Breakdown
-- Decomposes the order lifecycle into 4 stages:
--   Purchase → Approval → Carrier Pickup → Customer Delivery
-- Uses: EXTRACT, CASE, multiple timestamp diffs
-- ============================================================
SELECT
    o.order_id,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,

    -- Stage 1: Purchase → Approval (hours)
    ROUND(EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0, 2)
        AS approval_hours,

    -- Stage 2: Approval → Carrier Pickup (hours)
    ROUND(EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at)) / 3600.0, 2)
        AS processing_hours,

    -- Stage 3: Carrier Pickup → Customer Delivery (hours)
    ROUND(EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date)) / 3600.0, 2)
        AS transit_hours,

    -- Total: Purchase → Delivery (days)
    ROUND(EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0, 2)
        AS total_delivery_days,

    -- Identify the longest stage (bottleneck)
    CASE
        WHEN EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp))
             >= GREATEST(
                 EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at)),
                 EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date))
             )
        THEN 'Approval'
        WHEN EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at))
             >= EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date))
        THEN 'Processing'
        ELSE 'Transit'
    END AS bottleneck_stage

FROM orders o
WHERE o.order_status = 'delivered'
  AND o.order_approved_at IS NOT NULL
  AND o.order_delivered_carrier_date IS NOT NULL
  AND o.order_delivered_customer_date IS NOT NULL;


-- ============================================================
-- PI-02. Aggregated Lifecycle KPIs
-- Average, median, and percentile durations for each stage.
-- Uses: AVG, PERCENTILE_CONT, aggregate
-- ============================================================
SELECT
    COUNT(*) AS total_delivered,

    -- Stage 1: Approval
    ROUND(AVG(EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0), 2)
        AS avg_approval_hours,
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (
        ORDER BY EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
    )::NUMERIC, 2) AS median_approval_hours,

    -- Stage 2: Processing
    ROUND(AVG(EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at)) / 3600.0), 2)
        AS avg_processing_hours,
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (
        ORDER BY EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at)) / 3600.0
    )::NUMERIC, 2) AS median_processing_hours,

    -- Stage 3: Transit
    ROUND(AVG(EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date)) / 86400.0), 2)
        AS avg_transit_days,
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (
        ORDER BY EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date)) / 86400.0
    )::NUMERIC, 2) AS median_transit_days,

    -- Total lifecycle
    ROUND(AVG(EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0), 2)
        AS avg_total_days,
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (
        ORDER BY EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
    )::NUMERIC, 2) AS median_total_days,
    ROUND(PERCENTILE_CONT(0.95) WITHIN GROUP (
        ORDER BY EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
    )::NUMERIC, 2) AS p95_total_days

FROM orders o
WHERE o.order_status = 'delivered'
  AND o.order_approved_at IS NOT NULL
  AND o.order_delivered_carrier_date IS NOT NULL
  AND o.order_delivered_customer_date IS NOT NULL;


-- ============================================================
-- PI-03. Order Status Flow — Sankey / Funnel Data
-- Shows how many orders reach each lifecycle stage.
-- Uses: CASE, COUNT, staged funnel
-- ============================================================
SELECT
    'Total Orders'    AS stage, COUNT(*) AS order_count,
    100.0             AS pct
FROM orders
UNION ALL
SELECT
    'Approved', COUNT(*),
    ROUND(COUNT(*)::NUMERIC / (SELECT COUNT(*) FROM orders) * 100, 2)
FROM orders WHERE order_approved_at IS NOT NULL
UNION ALL
SELECT
    'Shipped to Carrier', COUNT(*),
    ROUND(COUNT(*)::NUMERIC / (SELECT COUNT(*) FROM orders) * 100, 2)
FROM orders WHERE order_delivered_carrier_date IS NOT NULL
UNION ALL
SELECT
    'Delivered', COUNT(*),
    ROUND(COUNT(*)::NUMERIC / (SELECT COUNT(*) FROM orders) * 100, 2)
FROM orders WHERE order_status = 'delivered'
UNION ALL
SELECT
    'Canceled', COUNT(*),
    ROUND(COUNT(*)::NUMERIC / (SELECT COUNT(*) FROM orders) * 100, 2)
FROM orders WHERE order_status = 'canceled';


-- ============================================================
-- PI-04. Monthly Lifecycle Trend
-- Track how cycle times change month-over-month.
-- Uses: DATE_TRUNC, AVG, LAG
-- ============================================================
WITH monthly_lifecycle AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS month,
        ROUND(AVG(
            EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
        ), 2) AS avg_total_days,
        ROUND(AVG(
            EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
        ), 2) AS avg_approval_hours,
        ROUND(AVG(
            EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at)) / 86400.0
        ), 2) AS avg_processing_days,
        ROUND(AVG(
            EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date)) / 86400.0
        ), 2) AS avg_transit_days,
        COUNT(*) AS orders_delivered
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
      AND o.order_approved_at IS NOT NULL
      AND o.order_delivered_carrier_date IS NOT NULL
    GROUP BY DATE_TRUNC('month', o.order_purchase_timestamp)::DATE
)
SELECT
    *,
    LAG(avg_total_days) OVER (ORDER BY month) AS prev_month_total_days,
    avg_total_days - LAG(avg_total_days) OVER (ORDER BY month) AS total_days_change
FROM monthly_lifecycle
ORDER BY month;

RESET search_path;
