-- ============================================================
-- ProcessIQ — Process Intelligence: Payment Process
-- ============================================================
-- Celonis-inspired metrics:
--   • Payment-to-approval delay
--   • Payment method impact on processing time
--   • Installment count impact on delivery speed
--   • Payment process KPIs by month
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- PI-15. Payment-to-Approval Delay Analysis
-- How long does payment approval take by method?
-- Uses: EXTRACT, AVG, PERCENTILE_CONT, JOIN
-- ============================================================
SELECT
    op.payment_type,
    COUNT(DISTINCT o.order_id) AS order_count,
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
    ), 2) AS avg_approval_hours,
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (
        ORDER BY EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
    )::NUMERIC, 2) AS median_approval_hours,
    ROUND(PERCENTILE_CONT(0.95) WITHIN GROUP (
        ORDER BY EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
    )::NUMERIC, 2) AS p95_approval_hours,
    ROUND(
        COUNT(*) FILTER (
            WHERE EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0 > 24
        )::NUMERIC / NULLIF(COUNT(*), 0) * 100, 2
    ) AS pct_over_24h
FROM order_payments op
INNER JOIN orders o ON op.order_id = o.order_id
WHERE o.order_approved_at IS NOT NULL
GROUP BY op.payment_type
ORDER BY avg_approval_hours DESC;


-- ============================================================
-- PI-16. Installment Count Impact on Delivery Time
-- Do orders with more installments take longer to deliver?
-- Uses: CASE bucket, AVG, correlation
-- ============================================================
SELECT
    CASE
        WHEN op.payment_installments = 1  THEN '1 installment'
        WHEN op.payment_installments <= 3 THEN '2-3 installments'
        WHEN op.payment_installments <= 6 THEN '4-6 installments'
        WHEN op.payment_installments <= 10 THEN '7-10 installments'
        ELSE '11+ installments'
    END AS installment_bucket,
    COUNT(DISTINCT o.order_id) AS order_count,
    ROUND(AVG(op.payment_value), 2) AS avg_payment_value,
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
    ), 1) AS avg_delivery_days,
    ROUND(AVG(r.review_score), 2) AS avg_review_score,
    ROUND(
        COUNT(*) FILTER (
            WHERE o.order_delivered_customer_date > o.order_estimated_delivery_date
        )::NUMERIC / NULLIF(COUNT(*), 0) * 100, 1
    ) AS late_pct
FROM order_payments op
INNER JOIN orders o ON op.order_id = o.order_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
  AND op.payment_type = 'credit_card'
GROUP BY
    CASE
        WHEN op.payment_installments = 1  THEN '1 installment'
        WHEN op.payment_installments <= 3 THEN '2-3 installments'
        WHEN op.payment_installments <= 6 THEN '4-6 installments'
        WHEN op.payment_installments <= 10 THEN '7-10 installments'
        ELSE '11+ installments'
    END
ORDER BY avg_delivery_days;


-- ============================================================
-- PI-17. Payment Process KPIs by Month
-- Monthly trend of payment processing efficiency.
-- Uses: DATE_TRUNC, AVG, COUNT, LAG
-- ============================================================
WITH monthly_payment AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS month,
        COUNT(DISTINCT o.order_id) AS total_orders,
        ROUND(AVG(op.payment_value), 2) AS avg_payment_value,
        ROUND(AVG(op.payment_installments), 1) AS avg_installments,
        ROUND(AVG(
            EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
        ), 2) AS avg_approval_hours,
        ROUND(
            COUNT(*) FILTER (
                WHERE EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0 > 24
            )::NUMERIC / NULLIF(COUNT(*), 0) * 100, 2
        ) AS pct_slow_approvals
    FROM order_payments op
    INNER JOIN orders o ON op.order_id = o.order_id
    WHERE o.order_approved_at IS NOT NULL
    GROUP BY DATE_TRUNC('month', o.order_purchase_timestamp)::DATE
)
SELECT
    *,
    LAG(avg_approval_hours) OVER (ORDER BY month) AS prev_month_approval_hours,
    avg_approval_hours - LAG(avg_approval_hours) OVER (ORDER BY month) AS approval_change
FROM monthly_payment
ORDER BY month;


-- ============================================================
-- PI-18. Boleto vs. Credit Card Process Comparison
-- Head-to-head comparison of the two main payment methods.
-- Uses: CASE pivot, AVG, ROUND
-- ============================================================
SELECT
    op.payment_type,
    COUNT(DISTINCT o.order_id) AS orders,
    ROUND(AVG(op.payment_value), 2) AS avg_value,

    -- Approval speed
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
    ), 2) AS avg_approval_hours,

    -- Total delivery
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
    ), 1) AS avg_delivery_days,

    -- SLA
    ROUND(
        COUNT(*) FILTER (
            WHERE o.order_delivered_customer_date <= o.order_estimated_delivery_date
        )::NUMERIC / NULLIF(COUNT(*) FILTER (
            WHERE o.order_delivered_customer_date IS NOT NULL
        ), 0) * 100, 1
    ) AS sla_pct,

    -- Satisfaction
    ROUND(AVG(r.review_score), 2) AS avg_review,

    -- Cancellation
    ROUND(
        COUNT(*) FILTER (WHERE o.order_status = 'canceled')::NUMERIC
        / NULLIF(COUNT(*), 0) * 100, 2
    ) AS cancel_pct

FROM order_payments op
INNER JOIN orders o ON op.order_id = o.order_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE op.payment_type IN ('credit_card', 'boleto')
GROUP BY op.payment_type;

RESET search_path;
