-- ============================================================
-- ProcessIQ — Process Intelligence: Bottleneck Analysis
-- ============================================================
-- Celonis-inspired metrics:
--   • Process bottleneck identification
--   • Average waiting time per stage
--   • Waiting time distribution
--   • Bottleneck trend over time
--   • Impact of bottlenecks on customer satisfaction
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- PI-10. Process Bottleneck Identification
-- Identifies which lifecycle stage takes the most time on average.
-- Uses: CTE, AVG, CASE, unpivot approach
-- ============================================================
WITH stage_durations AS (
    SELECT
        o.order_id,
        EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
            AS approval_hours,
        EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at)) / 3600.0
            AS processing_hours,
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date)) / 3600.0
            AS transit_hours
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_approved_at IS NOT NULL
      AND o.order_delivered_carrier_date IS NOT NULL
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT 'Payment Approval' AS stage,
    ROUND(AVG(approval_hours), 2) AS avg_hours,
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY approval_hours)::NUMERIC, 2) AS median_hours,
    ROUND(PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY approval_hours)::NUMERIC, 2) AS p90_hours,
    ROUND(AVG(approval_hours) / NULLIF(AVG(approval_hours + processing_hours + transit_hours), 0) * 100, 2)
        AS pct_of_total
FROM stage_durations
UNION ALL
SELECT 'Seller Processing',
    ROUND(AVG(processing_hours), 2),
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY processing_hours)::NUMERIC, 2),
    ROUND(PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY processing_hours)::NUMERIC, 2),
    ROUND(AVG(processing_hours) / NULLIF(AVG(approval_hours + processing_hours + transit_hours), 0) * 100, 2)
FROM stage_durations
UNION ALL
SELECT 'Carrier Transit',
    ROUND(AVG(transit_hours), 2),
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY transit_hours)::NUMERIC, 2),
    ROUND(PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY transit_hours)::NUMERIC, 2),
    ROUND(AVG(transit_hours) / NULLIF(AVG(approval_hours + processing_hours + transit_hours), 0) * 100, 2)
FROM stage_durations;


-- ============================================================
-- PI-11. Waiting Time — Per-Order Bottleneck Indicator
-- Tags each order with its longest-waiting stage.
-- Uses: GREATEST, CASE, COUNT
-- ============================================================
WITH order_waits AS (
    SELECT
        o.order_id,
        EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) AS approval_wait,
        EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at)) AS processing_wait,
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date)) AS transit_wait,
        GREATEST(
            EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)),
            EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at)),
            EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date))
        ) AS max_wait
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_approved_at IS NOT NULL
      AND o.order_delivered_carrier_date IS NOT NULL
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT
    CASE
        WHEN max_wait = approval_wait   THEN 'Approval'
        WHEN max_wait = processing_wait THEN 'Processing'
        ELSE 'Transit'
    END AS bottleneck_stage,
    COUNT(*) AS order_count,
    ROUND(COUNT(*)::NUMERIC / SUM(COUNT(*)) OVER () * 100, 2) AS pct,
    ROUND(AVG(max_wait / 3600.0), 2) AS avg_bottleneck_hours
FROM order_waits
GROUP BY
    CASE
        WHEN max_wait = approval_wait   THEN 'Approval'
        WHEN max_wait = processing_wait THEN 'Processing'
        ELSE 'Transit'
    END
ORDER BY order_count DESC;


-- ============================================================
-- PI-12. Bottleneck Trend Over Time
-- Monthly breakdown of which stage is the bottleneck.
-- Uses: CTE, DATE_TRUNC, CASE, COUNT
-- ============================================================
WITH monthly_bottleneck AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS month,
        CASE
            WHEN EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp))
                 >= GREATEST(
                     EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at)),
                     EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date))
                 ) THEN 'Approval'
            WHEN EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at))
                 >= EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date))
                 THEN 'Processing'
            ELSE 'Transit'
        END AS bottleneck_stage
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_approved_at IS NOT NULL
      AND o.order_delivered_carrier_date IS NOT NULL
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT
    month,
    COUNT(*) FILTER (WHERE bottleneck_stage = 'Approval')   AS approval_bottleneck,
    COUNT(*) FILTER (WHERE bottleneck_stage = 'Processing') AS processing_bottleneck,
    COUNT(*) FILTER (WHERE bottleneck_stage = 'Transit')    AS transit_bottleneck,
    COUNT(*) AS total_orders
FROM monthly_bottleneck
GROUP BY month
ORDER BY month;


-- ============================================================
-- PI-13. Bottleneck Impact on Customer Satisfaction
-- Correlates the bottleneck stage with review scores.
-- Uses: CASE, AVG, JOIN
-- ============================================================
WITH order_bottleneck AS (
    SELECT
        o.order_id,
        CASE
            WHEN EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp))
                 >= GREATEST(
                     EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at)),
                     EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date))
                 ) THEN 'Approval'
            WHEN EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at))
                 >= EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date))
                 THEN 'Processing'
            ELSE 'Transit'
        END AS bottleneck_stage,
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
            AS total_days
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_approved_at IS NOT NULL
      AND o.order_delivered_carrier_date IS NOT NULL
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT
    ob.bottleneck_stage,
    COUNT(*) AS order_count,
    ROUND(AVG(ob.total_days), 1) AS avg_delivery_days,
    ROUND(AVG(r.review_score), 2) AS avg_review_score,
    ROUND(COUNT(*) FILTER (WHERE r.review_score <= 2)::NUMERIC / NULLIF(COUNT(r.review_score), 0) * 100, 2)
        AS negative_review_pct
FROM order_bottleneck ob
LEFT JOIN order_reviews r ON ob.order_id = r.order_id
GROUP BY ob.bottleneck_stage
ORDER BY avg_review_score;


-- ============================================================
-- PI-14. Average Waiting Time by Day of Week
-- Explores if certain days introduce delays.
-- Uses: EXTRACT (DOW), AVG, CASE
-- ============================================================
SELECT
    CASE EXTRACT(DOW FROM o.order_purchase_timestamp)
        WHEN 0 THEN 'Sunday'
        WHEN 1 THEN 'Monday'
        WHEN 2 THEN 'Tuesday'
        WHEN 3 THEN 'Wednesday'
        WHEN 4 THEN 'Thursday'
        WHEN 5 THEN 'Friday'
        WHEN 6 THEN 'Saturday'
    END AS purchase_day,
    COUNT(*) AS order_count,
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
    ), 2) AS avg_approval_hours,
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
    ), 1) AS avg_total_days
FROM orders o
WHERE o.order_status = 'delivered'
  AND o.order_approved_at IS NOT NULL
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY EXTRACT(DOW FROM o.order_purchase_timestamp)
ORDER BY EXTRACT(DOW FROM o.order_purchase_timestamp);

RESET search_path;
