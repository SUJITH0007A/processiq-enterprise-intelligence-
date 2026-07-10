-- ============================================================
-- ProcessIQ — Geographical Analytics (6 queries)
-- ============================================================
-- Business questions answered:
--   Q47. Revenue and order volume by state (heatmap data).
--   Q48. Top 20 cities by revenue.
--   Q49. Seller-to-Customer distance proxy (cross-state shipments).
--   Q50. State-level delivery performance comparison.
--   Q51. Regional category preferences.
--   Q52. Geographical revenue growth — fastest growing states.
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- Q47. State-Level Revenue Heatmap Data
-- Uses: SUM, COUNT DISTINCT, multiple aggregations
-- ============================================================
SELECT
    c.customer_state,
    COUNT(DISTINCT o.order_id)               AS total_orders,
    COUNT(DISTINCT c.customer_unique_id)     AS unique_customers,
    SUM(oi.price + oi.freight_value)         AS total_revenue,
    ROUND(AVG(oi.price + oi.freight_value), 2) AS avg_order_item_value,
    ROUND(AVG(r.review_score), 2)            AS avg_review_score,
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
    ), 1) AS avg_delivery_days
FROM orders o
INNER JOIN customers c    ON o.customer_id = c.customer_id
INNER JOIN order_items oi ON o.order_id = oi.order_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY total_revenue DESC;


-- ============================================================
-- Q48. Top 20 Cities by Revenue
-- Uses: SUM, ROW_NUMBER, LIMIT
-- ============================================================
SELECT
    ROW_NUMBER() OVER (ORDER BY SUM(oi.price) DESC) AS rank,
    c.customer_city,
    c.customer_state,
    COUNT(DISTINCT o.order_id) AS orders,
    SUM(oi.price)              AS revenue
FROM orders o
INNER JOIN customers c    ON o.customer_id = c.customer_id
INNER JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_city, c.customer_state
ORDER BY revenue DESC
LIMIT 20;


-- ============================================================
-- Q49. Cross-State Shipment Analysis (Distance Proxy)
-- Uses: CASE, COUNT, seller_state vs customer_state
-- ============================================================
SELECT
    s.seller_state,
    c.customer_state,
    COUNT(DISTINCT o.order_id) AS order_count,
    ROUND(AVG(oi.freight_value), 2) AS avg_freight,
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date)) / 86400.0
    ), 1) AS avg_transit_days,
    CASE
        WHEN s.seller_state = c.customer_state THEN 'Intra-State'
        ELSE 'Inter-State'
    END AS shipment_type
FROM order_items oi
INNER JOIN orders o    ON oi.order_id = o.order_id
INNER JOIN customers c ON o.customer_id = c.customer_id
INNER JOIN sellers s   ON oi.seller_id = s.seller_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY s.seller_state, c.customer_state
ORDER BY order_count DESC
LIMIT 30;


-- ============================================================
-- Q50. State-Level Delivery Performance
-- Uses: AVG, PERCENTILE_CONT, SLA percentage
-- ============================================================
SELECT
    c.customer_state,
    COUNT(*) AS delivered_orders,

    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
    ), 1) AS avg_delivery_days,

    ROUND(
        PERCENTILE_CONT(0.50) WITHIN GROUP (
            ORDER BY EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
        )::NUMERIC, 1
    ) AS median_delivery_days,

    ROUND(
        COUNT(*) FILTER (
            WHERE o.order_delivered_customer_date <= o.order_estimated_delivery_date
        )::NUMERIC / NULLIF(COUNT(*), 0) * 100, 1
    ) AS sla_compliance_pct,

    ROUND(
        COUNT(*) FILTER (
            WHERE o.order_delivered_customer_date > o.order_estimated_delivery_date
        )::NUMERIC / NULLIF(COUNT(*), 0) * 100, 1
    ) AS late_pct

FROM orders o
INNER JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
ORDER BY avg_delivery_days DESC;


-- ============================================================
-- Q51. Regional Category Preferences
-- Uses: ROW_NUMBER partition, top category per state
-- ============================================================
WITH state_category AS (
    SELECT
        c.customer_state,
        COALESCE(pct.product_category_name_english, p.product_category_name) AS category,
        SUM(oi.price) AS revenue,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_state
            ORDER BY SUM(oi.price) DESC
        ) AS rn
    FROM order_items oi
    INNER JOIN orders o    ON oi.order_id = o.order_id
    INNER JOIN customers c ON o.customer_id = c.customer_id
    INNER JOIN products p  ON oi.product_id = p.product_id
    LEFT  JOIN product_category_translation pct
        ON p.product_category_name = pct.product_category_name
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_state,
             COALESCE(pct.product_category_name_english, p.product_category_name)
)
SELECT
    customer_state,
    category AS top_category,
    revenue AS category_revenue
FROM state_category
WHERE rn <= 3
ORDER BY customer_state, rn;


-- ============================================================
-- Q52. Fastest Growing States (QoQ Revenue Growth)
-- Uses: CTE, LAG, PARTITION BY, growth rate
-- ============================================================
WITH state_quarterly AS (
    SELECT
        c.customer_state,
        DATE_TRUNC('quarter', o.order_purchase_timestamp)::DATE AS quarter,
        SUM(oi.price + oi.freight_value) AS revenue
    FROM orders o
    INNER JOIN customers c    ON o.customer_id = c.customer_id
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_state, DATE_TRUNC('quarter', o.order_purchase_timestamp)::DATE
),
growth AS (
    SELECT
        customer_state,
        quarter,
        revenue,
        LAG(revenue) OVER (PARTITION BY customer_state ORDER BY quarter) AS prev_q_revenue,
        ROUND(
            (revenue - LAG(revenue) OVER (PARTITION BY customer_state ORDER BY quarter))
            / NULLIF(LAG(revenue) OVER (PARTITION BY customer_state ORDER BY quarter), 0) * 100,
            2
        ) AS growth_pct
    FROM state_quarterly
)
SELECT *
FROM growth
WHERE prev_q_revenue IS NOT NULL
ORDER BY growth_pct DESC;

RESET search_path;
