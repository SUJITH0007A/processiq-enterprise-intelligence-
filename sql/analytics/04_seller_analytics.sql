-- ============================================================
-- ProcessIQ — Seller Analytics (7 queries)
-- ============================================================
-- Business questions answered:
--   Q29. Top 20 sellers by revenue with DENSE_RANK.
--   Q30. Seller scorecard — orders, revenue, delivery, reviews.
--   Q31. Seller fulfillment rate (shipped on time vs. late).
--   Q32. Seller concentration — what % of revenue comes from top 10% sellers?
--   Q33. Monthly active sellers trend.
--   Q34. Seller churn analysis — last activity date.
--   Q35. Seller-state revenue distribution.
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- Q29. Top 20 Sellers by Revenue
-- Uses: DENSE_RANK, SUM, JOIN, LIMIT
-- ============================================================
SELECT
    DENSE_RANK() OVER (ORDER BY SUM(oi.price) DESC) AS rank,
    s.seller_id,
    s.seller_city,
    s.seller_state,
    COUNT(DISTINCT o.order_id)      AS total_orders,
    COUNT(oi.order_item_id)         AS items_sold,
    SUM(oi.price)                   AS total_revenue,
    ROUND(AVG(r.review_score), 2)   AS avg_review
FROM sellers s
INNER JOIN order_items oi ON s.seller_id = oi.seller_id
INNER JOIN orders o       ON oi.order_id = o.order_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY s.seller_id, s.seller_city, s.seller_state
ORDER BY total_revenue DESC
LIMIT 20;


-- ============================================================
-- Q30. Seller Scorecard
-- Uses: AVG, EXTRACT, SLA calculation, ROUND
-- ============================================================
SELECT
    s.seller_id,
    s.seller_state,
    COUNT(DISTINCT o.order_id)         AS orders_fulfilled,
    SUM(oi.price)                      AS revenue,
    ROUND(AVG(oi.price), 2)           AS avg_item_price,

    -- Average delivery time
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
    ), 1) AS avg_delivery_days,

    -- SLA compliance %
    ROUND(
        COUNT(*) FILTER (
            WHERE o.order_delivered_customer_date <= o.order_estimated_delivery_date
        )::NUMERIC / NULLIF(COUNT(*), 0) * 100, 1
    ) AS sla_pct,

    -- Review metrics
    ROUND(AVG(r.review_score), 2) AS avg_review,
    COUNT(*) FILTER (WHERE r.review_score = 5) AS five_star_count,
    COUNT(*) FILTER (WHERE r.review_score = 1) AS one_star_count

FROM sellers s
INNER JOIN order_items oi  ON s.seller_id = oi.seller_id
INNER JOIN orders o        ON oi.order_id = o.order_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY s.seller_id, s.seller_state
ORDER BY revenue DESC;


-- ============================================================
-- Q31. Seller Fulfillment Rate
-- Compares shipping_limit_date vs. actual carrier hand-off date.
-- Uses: CASE, COUNT FILTER, percentage
-- ============================================================
SELECT
    s.seller_id,
    COUNT(*) AS total_items,
    COUNT(*) FILTER (
        WHERE o.order_delivered_carrier_date <= oi.shipping_limit_date
    ) AS shipped_on_time,
    COUNT(*) FILTER (
        WHERE o.order_delivered_carrier_date > oi.shipping_limit_date
    ) AS shipped_late,
    ROUND(
        COUNT(*) FILTER (
            WHERE o.order_delivered_carrier_date <= oi.shipping_limit_date
        )::NUMERIC / NULLIF(COUNT(*), 0) * 100, 1
    ) AS on_time_pct
FROM order_items oi
INNER JOIN orders o    ON oi.order_id = o.order_id
INNER JOIN sellers s   ON oi.seller_id = s.seller_id
WHERE o.order_delivered_carrier_date IS NOT NULL
GROUP BY s.seller_id
ORDER BY on_time_pct ASC
LIMIT 30;


-- ============================================================
-- Q32. Seller Revenue Concentration (Pareto)
-- Uses: CTE, NTILE, percentage
-- ============================================================
WITH seller_rev AS (
    SELECT
        s.seller_id,
        SUM(oi.price) AS revenue,
        NTILE(10) OVER (ORDER BY SUM(oi.price) DESC) AS decile
    FROM order_items oi
    INNER JOIN sellers s ON oi.seller_id = s.seller_id
    GROUP BY s.seller_id
),
total AS (
    SELECT SUM(revenue) AS grand_total FROM seller_rev
)
SELECT
    sr.decile,
    COUNT(*) AS seller_count,
    SUM(sr.revenue) AS decile_revenue,
    ROUND(SUM(sr.revenue) / t.grand_total * 100, 2) AS revenue_pct
FROM seller_rev sr
CROSS JOIN total t
GROUP BY sr.decile, t.grand_total
ORDER BY sr.decile;


-- ============================================================
-- Q33. Monthly Active Sellers
-- Uses: DATE_TRUNC, COUNT DISTINCT, LAG
-- ============================================================
WITH monthly_sellers AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS month,
        COUNT(DISTINCT oi.seller_id) AS active_sellers
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY DATE_TRUNC('month', o.order_purchase_timestamp)::DATE
)
SELECT
    month,
    active_sellers,
    LAG(active_sellers) OVER (ORDER BY month) AS prev_month,
    active_sellers - LAG(active_sellers) OVER (ORDER BY month) AS change
FROM monthly_sellers
ORDER BY month;


-- ============================================================
-- Q34. Seller Churn — Inactive Sellers
-- Last activity > 90 days before dataset end.
-- Uses: MAX, DATE arithmetic, CASE
-- ============================================================
WITH seller_activity AS (
    SELECT
        s.seller_id,
        s.seller_state,
        MAX(o.order_purchase_timestamp)::DATE AS last_order_date,
        COUNT(DISTINCT o.order_id) AS lifetime_orders,
        SUM(oi.price) AS lifetime_revenue
    FROM sellers s
    INNER JOIN order_items oi ON s.seller_id = oi.seller_id
    INNER JOIN orders o       ON oi.order_id = o.order_id
    GROUP BY s.seller_id, s.seller_state
)
SELECT
    seller_id,
    seller_state,
    last_order_date,
    lifetime_orders,
    lifetime_revenue,
    (SELECT MAX(order_purchase_timestamp)::DATE FROM orders) - last_order_date AS days_inactive,
    CASE
        WHEN (SELECT MAX(order_purchase_timestamp)::DATE FROM orders) - last_order_date > 90
        THEN 'Churned'
        WHEN (SELECT MAX(order_purchase_timestamp)::DATE FROM orders) - last_order_date > 30
        THEN 'At Risk'
        ELSE 'Active'
    END AS status
FROM seller_activity
ORDER BY days_inactive DESC;


-- ============================================================
-- Q35. Revenue by Seller State
-- Uses: SUM, DENSE_RANK, percentage
-- ============================================================
WITH total AS (
    SELECT SUM(oi.price) AS grand_total
    FROM order_items oi
)
SELECT
    s.seller_state,
    COUNT(DISTINCT s.seller_id) AS seller_count,
    SUM(oi.price)               AS state_revenue,
    ROUND(SUM(oi.price) / t.grand_total * 100, 2) AS revenue_pct,
    DENSE_RANK() OVER (ORDER BY SUM(oi.price) DESC) AS rank
FROM order_items oi
INNER JOIN sellers s ON oi.seller_id = s.seller_id
CROSS JOIN total t
GROUP BY s.seller_state, t.grand_total
ORDER BY state_revenue DESC;

RESET search_path;
