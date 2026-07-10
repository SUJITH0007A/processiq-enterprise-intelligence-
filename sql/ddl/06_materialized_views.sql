-- ============================================================
-- ProcessIQ — Materialized Views
-- ============================================================
-- Pre-computed aggregations for expensive queries that Power BI
-- and SQL dashboards hit frequently. Refresh with:
--   REFRESH MATERIALIZED VIEW CONCURRENTLY <name>;
--
-- Each has a unique index to support CONCURRENTLY refresh.
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- mv_monthly_revenue
-- Monthly revenue time-series with growth rate.
-- ============================================================
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_monthly_revenue;

CREATE MATERIALIZED VIEW analytics.mv_monthly_revenue AS
WITH monthly AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS revenue_month,
        COUNT(DISTINCT o.order_id)          AS total_orders,
        SUM(oi.price)                       AS product_revenue,
        SUM(oi.freight_value)               AS freight_revenue,
        SUM(oi.price + oi.freight_value)    AS total_revenue,
        COUNT(DISTINCT c.customer_unique_id) AS unique_customers
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    INNER JOIN customers c   ON o.customer_id = c.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY DATE_TRUNC('month', o.order_purchase_timestamp)::DATE
)
SELECT
    m.*,
    LAG(m.total_revenue) OVER (ORDER BY m.revenue_month)  AS prev_month_revenue,
    CASE
        WHEN LAG(m.total_revenue) OVER (ORDER BY m.revenue_month) > 0
        THEN ROUND(
            (m.total_revenue - LAG(m.total_revenue) OVER (ORDER BY m.revenue_month))
            / LAG(m.total_revenue) OVER (ORDER BY m.revenue_month) * 100, 2
        )
    END AS revenue_growth_pct,
    SUM(m.total_revenue) OVER (ORDER BY m.revenue_month)  AS cumulative_revenue
FROM monthly m
ORDER BY m.revenue_month;

CREATE UNIQUE INDEX idx_mv_monthly_rev_month
    ON analytics.mv_monthly_revenue (revenue_month);


-- ============================================================
-- mv_customer_rfm
-- RFM (Recency, Frequency, Monetary) segmentation.
-- ============================================================
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_customer_rfm;

CREATE MATERIALIZED VIEW analytics.mv_customer_rfm AS
WITH customer_metrics AS (
    SELECT
        c.customer_unique_id,
        MAX(o.order_purchase_timestamp)::DATE AS last_purchase_date,
        COUNT(DISTINCT o.order_id)             AS frequency,
        SUM(oi.price + oi.freight_value)       AS monetary
    FROM customers c
    INNER JOIN orders o       ON c.customer_id = o.customer_id
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),
rfm_scores AS (
    SELECT
        cm.*,
        -- Recency: days since last purchase (relative to dataset max date)
        (SELECT MAX(order_purchase_timestamp)::DATE FROM orders)
            - cm.last_purchase_date AS recency_days,
        NTILE(5) OVER (ORDER BY cm.last_purchase_date ASC)  AS r_score,
        NTILE(5) OVER (ORDER BY cm.frequency ASC)           AS f_score,
        NTILE(5) OVER (ORDER BY cm.monetary ASC)            AS m_score
    FROM customer_metrics cm
)
SELECT
    rs.*,
    rs.r_score + rs.f_score + rs.m_score AS rfm_total,
    CASE
        WHEN rs.r_score >= 4 AND rs.f_score >= 4 AND rs.m_score >= 4 THEN 'Champions'
        WHEN rs.r_score >= 4 AND rs.f_score >= 3                     THEN 'Loyal Customers'
        WHEN rs.r_score >= 4 AND rs.f_score <= 2                     THEN 'New Customers'
        WHEN rs.r_score >= 3 AND rs.f_score >= 3                     THEN 'Potential Loyalists'
        WHEN rs.r_score >= 3 AND rs.f_score <= 2                     THEN 'Promising'
        WHEN rs.r_score = 2  AND rs.f_score >= 3                     THEN 'At Risk'
        WHEN rs.r_score = 2  AND rs.f_score <= 2                     THEN 'About to Sleep'
        WHEN rs.r_score = 1  AND rs.f_score >= 3                     THEN 'Cannot Lose Them'
        WHEN rs.r_score = 1  AND rs.f_score <= 2                     THEN 'Lost'
        ELSE 'Others'
    END AS rfm_segment
FROM rfm_scores rs;

CREATE UNIQUE INDEX idx_mv_rfm_customer
    ON analytics.mv_customer_rfm (customer_unique_id);


-- ============================================================
-- mv_seller_scorecard
-- Seller-level KPI scorecard for benchmarking.
-- ============================================================
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_seller_scorecard;

CREATE MATERIALIZED VIEW analytics.mv_seller_scorecard AS
SELECT
    s.seller_id,
    s.seller_city,
    s.seller_state,
    COUNT(DISTINCT o.order_id)                 AS total_orders,
    COUNT(oi.order_item_id)                    AS total_items,
    SUM(oi.price)                              AS total_revenue,
    AVG(oi.price)                              AS avg_item_price,
    SUM(oi.freight_value)                      AS total_freight,

    -- Delivery metrics
    AVG(EXTRACT(EPOCH FROM (
        o.order_delivered_customer_date - o.order_purchase_timestamp
    )) / 86400.0)                              AS avg_delivery_days,

    -- SLA compliance
    COUNT(*) FILTER (
        WHERE o.order_delivered_customer_date <= o.order_estimated_delivery_date
    )::NUMERIC / NULLIF(COUNT(*) FILTER (
        WHERE o.order_delivered_customer_date IS NOT NULL
    ), 0) * 100                                AS sla_compliance_pct,

    -- Reviews
    AVG(r.review_score)                        AS avg_review_score,
    COUNT(*) FILTER (WHERE r.review_score <= 2)
        ::NUMERIC / NULLIF(COUNT(r.review_score), 0) * 100
                                               AS negative_review_pct,

    -- Activity span
    MIN(o.order_purchase_timestamp)::DATE      AS first_order_date,
    MAX(o.order_purchase_timestamp)::DATE      AS last_order_date

FROM sellers s
INNER JOIN order_items oi  ON s.seller_id = oi.seller_id
INNER JOIN orders o        ON oi.order_id = o.order_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY s.seller_id, s.seller_city, s.seller_state;

CREATE UNIQUE INDEX idx_mv_seller_sc
    ON analytics.mv_seller_scorecard (seller_id);


-- ============================================================
-- mv_delivery_sla
-- Monthly SLA compliance and delivery performance.
-- ============================================================
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_delivery_sla;

CREATE MATERIALIZED VIEW analytics.mv_delivery_sla AS
SELECT
    DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS sla_month,

    COUNT(*) AS total_delivered,

    COUNT(*) FILTER (
        WHERE o.order_delivered_customer_date <= o.order_estimated_delivery_date
    ) AS on_time_count,

    COUNT(*) FILTER (
        WHERE o.order_delivered_customer_date > o.order_estimated_delivery_date
    ) AS late_count,

    ROUND(
        COUNT(*) FILTER (
            WHERE o.order_delivered_customer_date <= o.order_estimated_delivery_date
        )::NUMERIC / NULLIF(COUNT(*), 0) * 100, 2
    ) AS sla_compliance_pct,

    AVG(EXTRACT(EPOCH FROM (
        o.order_delivered_customer_date - o.order_purchase_timestamp
    )) / 86400.0) AS avg_total_delivery_days,

    AVG(EXTRACT(EPOCH FROM (
        o.order_approved_at - o.order_purchase_timestamp
    )) / 86400.0) AS avg_approval_days,

    AVG(EXTRACT(EPOCH FROM (
        o.order_delivered_carrier_date - o.order_approved_at
    )) / 86400.0) AS avg_processing_days,

    AVG(EXTRACT(EPOCH FROM (
        o.order_delivered_customer_date - o.order_delivered_carrier_date
    )) / 86400.0) AS avg_transit_days,

    PERCENTILE_CONT(0.50) WITHIN GROUP (
        ORDER BY EXTRACT(EPOCH FROM (
            o.order_delivered_customer_date - o.order_purchase_timestamp
        )) / 86400.0
    ) AS median_delivery_days

FROM orders o
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY DATE_TRUNC('month', o.order_purchase_timestamp)::DATE
ORDER BY sla_month;

CREATE UNIQUE INDEX idx_mv_delivery_sla_month
    ON analytics.mv_delivery_sla (sla_month);

RESET search_path;
