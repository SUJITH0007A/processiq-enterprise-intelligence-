-- ============================================================
-- ProcessIQ — Process Intelligence: Delivery Performance
-- ============================================================
-- Celonis-inspired metrics:
--   • SLA Compliance (on-time vs. late)
--   • Late delivery analysis
--   • Estimated vs. actual delivery gap
--   • Delivery performance by state
--   • Delivery time distribution buckets
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- PI-05. SLA Compliance Overview
-- On-time vs. late delivery with severity classification.
-- Uses: CASE, COUNT, Window Function
-- ============================================================
SELECT
    CASE
        WHEN o.order_delivered_customer_date <= o.order_estimated_delivery_date THEN 'On Time'
        WHEN EXTRACT(DAY FROM (o.order_delivered_customer_date - o.order_estimated_delivery_date)) <= 3
            THEN 'Slightly Late (1-3 days)'
        WHEN EXTRACT(DAY FROM (o.order_delivered_customer_date - o.order_estimated_delivery_date)) <= 7
            THEN 'Late (4-7 days)'
        ELSE 'Very Late (>7 days)'
    END AS delivery_status,
    COUNT(*) AS order_count,
    ROUND(COUNT(*)::NUMERIC / SUM(COUNT(*)) OVER () * 100, 2) AS pct
FROM orders o
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
  AND o.order_estimated_delivery_date IS NOT NULL
GROUP BY
    CASE
        WHEN o.order_delivered_customer_date <= o.order_estimated_delivery_date THEN 'On Time'
        WHEN EXTRACT(DAY FROM (o.order_delivered_customer_date - o.order_estimated_delivery_date)) <= 3
            THEN 'Slightly Late (1-3 days)'
        WHEN EXTRACT(DAY FROM (o.order_delivered_customer_date - o.order_estimated_delivery_date)) <= 7
            THEN 'Late (4-7 days)'
        ELSE 'Very Late (>7 days)'
    END
ORDER BY pct DESC;


-- ============================================================
-- PI-06. Late Delivery Root Cause Analysis
-- Breaks late deliveries into which stage caused the delay.
-- Uses: CASE, GREATEST, subquery
-- ============================================================
WITH late_orders AS (
    SELECT
        o.order_id,
        EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) AS approval_sec,
        EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at)) AS processing_sec,
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date)) AS transit_sec,
        EXTRACT(DAY FROM (o.order_delivered_customer_date - o.order_estimated_delivery_date)) AS days_late
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date > o.order_estimated_delivery_date
      AND o.order_approved_at IS NOT NULL
      AND o.order_delivered_carrier_date IS NOT NULL
)
SELECT
    CASE
        WHEN approval_sec >= GREATEST(processing_sec, transit_sec)   THEN 'Approval Delay'
        WHEN processing_sec >= GREATEST(approval_sec, transit_sec)    THEN 'Processing/Fulfillment Delay'
        ELSE 'Transit/Shipping Delay'
    END AS primary_delay_cause,
    COUNT(*) AS late_orders,
    ROUND(AVG(days_late), 1) AS avg_days_late,
    ROUND(COUNT(*)::NUMERIC / SUM(COUNT(*)) OVER () * 100, 2) AS pct
FROM late_orders
GROUP BY
    CASE
        WHEN approval_sec >= GREATEST(processing_sec, transit_sec)   THEN 'Approval Delay'
        WHEN processing_sec >= GREATEST(approval_sec, transit_sec)    THEN 'Processing/Fulfillment Delay'
        ELSE 'Transit/Shipping Delay'
    END
ORDER BY late_orders DESC;


-- ============================================================
-- PI-07. Estimated vs. Actual Delivery Gap Analysis
-- Uses: EXTRACT, AVG, bucketing
-- ============================================================
SELECT
    CASE
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= 14
            THEN '14+ days early'
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= 7
            THEN '7-13 days early'
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= 1
            THEN '1-6 days early'
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= 0
            THEN 'On time'
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= -3
            THEN '1-3 days late'
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= -7
            THEN '4-7 days late'
        ELSE '8+ days late'
    END AS delivery_gap_bucket,
    COUNT(*) AS order_count,
    ROUND(COUNT(*)::NUMERIC / SUM(COUNT(*)) OVER () * 100, 2) AS pct,
    ROUND(AVG(r.review_score), 2) AS avg_review
FROM orders o
LEFT JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
  AND o.order_estimated_delivery_date IS NOT NULL
GROUP BY
    CASE
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= 14
            THEN '14+ days early'
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= 7
            THEN '7-13 days early'
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= 1
            THEN '1-6 days early'
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= 0
            THEN 'On time'
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= -3
            THEN '1-3 days late'
        WHEN EXTRACT(DAY FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) >= -7
            THEN '4-7 days late'
        ELSE '8+ days late'
    END
ORDER BY pct DESC;


-- ============================================================
-- PI-08. SLA Compliance by State
-- Uses: COUNT FILTER, percentage, RANK
-- ============================================================
SELECT
    c.customer_state,
    COUNT(*) AS total_delivered,
    COUNT(*) FILTER (
        WHERE o.order_delivered_customer_date <= o.order_estimated_delivery_date
    ) AS on_time,
    COUNT(*) FILTER (
        WHERE o.order_delivered_customer_date > o.order_estimated_delivery_date
    ) AS late,
    ROUND(
        COUNT(*) FILTER (
            WHERE o.order_delivered_customer_date <= o.order_estimated_delivery_date
        )::NUMERIC / NULLIF(COUNT(*), 0) * 100, 1
    ) AS sla_pct,
    RANK() OVER (
        ORDER BY ROUND(
            COUNT(*) FILTER (
                WHERE o.order_delivered_customer_date <= o.order_estimated_delivery_date
            )::NUMERIC / NULLIF(COUNT(*), 0) * 100, 1
        ) DESC
    ) AS sla_rank
FROM orders o
INNER JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
ORDER BY sla_pct DESC;


-- ============================================================
-- PI-09. Delivery Time Distribution
-- Uses: WIDTH_BUCKET equivalent, histogram data
-- ============================================================
WITH delivery_times AS (
    SELECT
        ROUND(EXTRACT(EPOCH FROM (
            o.order_delivered_customer_date - o.order_purchase_timestamp
        )) / 86400.0, 0)::INT AS delivery_days
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT
    CASE
        WHEN delivery_days <= 5  THEN '0-5 days'
        WHEN delivery_days <= 10 THEN '6-10 days'
        WHEN delivery_days <= 15 THEN '11-15 days'
        WHEN delivery_days <= 20 THEN '16-20 days'
        WHEN delivery_days <= 30 THEN '21-30 days'
        WHEN delivery_days <= 45 THEN '31-45 days'
        ELSE '46+ days'
    END AS delivery_bucket,
    COUNT(*) AS order_count,
    ROUND(COUNT(*)::NUMERIC / SUM(COUNT(*)) OVER () * 100, 2) AS pct
FROM delivery_times
GROUP BY
    CASE
        WHEN delivery_days <= 5  THEN '0-5 days'
        WHEN delivery_days <= 10 THEN '6-10 days'
        WHEN delivery_days <= 15 THEN '11-15 days'
        WHEN delivery_days <= 20 THEN '16-20 days'
        WHEN delivery_days <= 30 THEN '21-30 days'
        WHEN delivery_days <= 45 THEN '31-45 days'
        ELSE '46+ days'
    END
ORDER BY
    CASE
        WHEN delivery_days <= 5  THEN 1
        WHEN delivery_days <= 10 THEN 2
        WHEN delivery_days <= 15 THEN 3
        WHEN delivery_days <= 20 THEN 4
        WHEN delivery_days <= 30 THEN 5
        WHEN delivery_days <= 45 THEN 6
        ELSE 7
    END;

RESET search_path;
