-- ============================================================
-- ProcessIQ — Payment Analytics (6 queries)
-- ============================================================
-- Business questions answered:
--   Q36. Payment method distribution and revenue share.
--   Q37. Installment analysis — avg installments, AOV by installment count.
--   Q38. Payment delay — time from purchase to approval by payment type.
--   Q39. Monthly payment trend by type.
--   Q40. Voucher usage analysis.
--   Q41. Multi-payment orders (orders with >1 payment method).
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- Q36. Payment Method Distribution
-- Uses: COUNT, SUM, percentage, RANK
-- ============================================================
WITH total AS (
    SELECT
        COUNT(*) AS txn_total,
        SUM(payment_value) AS rev_total
    FROM order_payments
)
SELECT
    op.payment_type,
    COUNT(*)              AS transaction_count,
    ROUND(COUNT(*)::NUMERIC / t.txn_total * 100, 2)       AS txn_pct,
    SUM(op.payment_value) AS total_value,
    ROUND(SUM(op.payment_value) / t.rev_total * 100, 2)   AS revenue_pct,
    ROUND(AVG(op.payment_value), 2)                        AS avg_payment,
    ROUND(AVG(op.payment_installments), 1)                 AS avg_installments
FROM order_payments op
CROSS JOIN total t
GROUP BY op.payment_type, t.txn_total, t.rev_total
ORDER BY total_value DESC;


-- ============================================================
-- Q37. Installment Analysis
-- Uses: CASE bucket, AVG, SUM
-- ============================================================
SELECT
    CASE
        WHEN op.payment_installments = 1  THEN '1 (full payment)'
        WHEN op.payment_installments <= 3 THEN '2-3'
        WHEN op.payment_installments <= 6 THEN '4-6'
        WHEN op.payment_installments <= 10 THEN '7-10'
        ELSE '11+'
    END AS installment_bucket,
    COUNT(*)                              AS transaction_count,
    ROUND(AVG(op.payment_value), 2)       AS avg_payment_value,
    SUM(op.payment_value)                 AS total_value,
    ROUND(AVG(op.payment_installments), 1) AS avg_installments
FROM order_payments op
WHERE op.payment_type = 'credit_card'
GROUP BY
    CASE
        WHEN op.payment_installments = 1  THEN '1 (full payment)'
        WHEN op.payment_installments <= 3 THEN '2-3'
        WHEN op.payment_installments <= 6 THEN '4-6'
        WHEN op.payment_installments <= 10 THEN '7-10'
        ELSE '11+'
    END
ORDER BY avg_installments;


-- ============================================================
-- Q38. Payment Delay — Purchase to Approval by Payment Type
-- Uses: EXTRACT, AVG, PERCENTILE_CONT, CASE
-- ============================================================
SELECT
    op.payment_type,
    COUNT(DISTINCT o.order_id) AS orders_analysed,
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
    ), 2) AS avg_approval_hours,
    ROUND(
        PERCENTILE_CONT(0.50) WITHIN GROUP (
            ORDER BY EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
        )::NUMERIC, 2
    ) AS median_approval_hours,
    ROUND(
        PERCENTILE_CONT(0.95) WITHIN GROUP (
            ORDER BY EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0
        )::NUMERIC, 2
    ) AS p95_approval_hours
FROM order_payments op
INNER JOIN orders o ON op.order_id = o.order_id
WHERE o.order_approved_at IS NOT NULL
GROUP BY op.payment_type
ORDER BY avg_approval_hours DESC;


-- ============================================================
-- Q39. Monthly Payment Trend by Type
-- Uses: DATE_TRUNC, CASE (pivot), SUM
-- ============================================================
SELECT
    DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS month,
    SUM(CASE WHEN op.payment_type = 'credit_card' THEN op.payment_value ELSE 0 END) AS credit_card,
    SUM(CASE WHEN op.payment_type = 'boleto'      THEN op.payment_value ELSE 0 END) AS boleto,
    SUM(CASE WHEN op.payment_type = 'voucher'     THEN op.payment_value ELSE 0 END) AS voucher,
    SUM(CASE WHEN op.payment_type = 'debit_card'  THEN op.payment_value ELSE 0 END) AS debit_card,
    SUM(op.payment_value) AS total
FROM order_payments op
INNER JOIN orders o ON op.order_id = o.order_id
GROUP BY DATE_TRUNC('month', o.order_purchase_timestamp)::DATE
ORDER BY month;


-- ============================================================
-- Q40. Voucher Usage Analysis
-- Uses: CTE, AVG, review correlation
-- ============================================================
WITH voucher_orders AS (
    SELECT DISTINCT op.order_id
    FROM order_payments op
    WHERE op.payment_type = 'voucher'
),
comparison AS (
    SELECT
        CASE WHEN vo.order_id IS NOT NULL THEN 'With Voucher' ELSE 'Without Voucher' END AS order_type,
        oi.order_id,
        SUM(oi.price + oi.freight_value) AS order_value,
        AVG(r.review_score) AS review_score
    FROM order_items oi
    INNER JOIN orders o ON oi.order_id = o.order_id
    LEFT  JOIN voucher_orders vo ON oi.order_id = vo.order_id
    LEFT  JOIN order_reviews r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY CASE WHEN vo.order_id IS NOT NULL THEN 'With Voucher' ELSE 'Without Voucher' END, oi.order_id
)
SELECT
    order_type,
    COUNT(DISTINCT order_id)       AS order_count,
    ROUND(AVG(order_value), 2)     AS avg_order_value,
    ROUND(AVG(review_score), 2)    AS avg_review_score
FROM comparison
GROUP BY order_type;


-- ============================================================
-- Q41. Multi-Payment Orders
-- Uses: HAVING, COUNT, percentage
-- ============================================================
WITH payment_counts AS (
    SELECT
        order_id,
        COUNT(DISTINCT payment_type) AS payment_methods_used,
        COUNT(*) AS payment_rows,
        SUM(payment_value) AS total_paid
    FROM order_payments
    GROUP BY order_id
)
SELECT
    CASE
        WHEN payment_methods_used = 1 THEN 'Single Method'
        WHEN payment_methods_used = 2 THEN 'Two Methods'
        ELSE 'Three+ Methods'
    END AS payment_complexity,
    COUNT(*) AS order_count,
    ROUND(AVG(total_paid), 2) AS avg_order_value,
    ROUND(COUNT(*)::NUMERIC / SUM(COUNT(*)) OVER () * 100, 2) AS pct
FROM payment_counts
GROUP BY
    CASE
        WHEN payment_methods_used = 1 THEN 'Single Method'
        WHEN payment_methods_used = 2 THEN 'Two Methods'
        ELSE 'Three+ Methods'
    END
ORDER BY order_count DESC;

RESET search_path;
