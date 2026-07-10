-- ============================================================
-- ProcessIQ — Review Analytics (5 queries)
-- ============================================================
-- Business questions answered:
--   Q42. Review score distribution with percentage.
--   Q43. Average review score by product category.
--   Q44. Review response time — time from review to seller answer.
--   Q45. Review score vs. delivery performance.
--   Q46. Monthly review score trend with LEAD.
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- Q42. Review Score Distribution
-- Uses: COUNT, percentage, ORDER BY
-- ============================================================
SELECT
    r.review_score,
    COUNT(*) AS review_count,
    ROUND(COUNT(*)::NUMERIC / SUM(COUNT(*)) OVER () * 100, 2) AS pct,
    REPEAT('★', r.review_score) AS stars
FROM order_reviews r
GROUP BY r.review_score
ORDER BY r.review_score DESC;


-- ============================================================
-- Q43. Average Review Score by Category
-- Uses: JOIN, AVG, DENSE_RANK, HAVING
-- ============================================================
SELECT
    COALESCE(pct.product_category_name_english, p.product_category_name) AS category,
    COUNT(r.review_id)            AS review_count,
    ROUND(AVG(r.review_score), 2) AS avg_score,
    DENSE_RANK() OVER (ORDER BY AVG(r.review_score) DESC) AS rank_by_score
FROM order_reviews r
INNER JOIN orders o       ON r.order_id = o.order_id
INNER JOIN order_items oi ON o.order_id = oi.order_id
INNER JOIN products p     ON oi.product_id = p.product_id
LEFT  JOIN product_category_translation pct
    ON p.product_category_name = pct.product_category_name
GROUP BY COALESCE(pct.product_category_name_english, p.product_category_name)
HAVING COUNT(r.review_id) >= 50
ORDER BY avg_score DESC;


-- ============================================================
-- Q44. Review Response Time
-- Uses: EXTRACT, AVG, PERCENTILE_CONT
-- ============================================================
SELECT
    DATE_TRUNC('month', r.review_creation_date)::DATE AS review_month,
    COUNT(*) AS review_count,
    ROUND(AVG(
        EXTRACT(EPOCH FROM (r.review_answer_timestamp - r.review_creation_date)) / 86400.0
    ), 2) AS avg_response_days,
    ROUND(
        PERCENTILE_CONT(0.50) WITHIN GROUP (
            ORDER BY EXTRACT(EPOCH FROM (r.review_answer_timestamp - r.review_creation_date)) / 86400.0
        )::NUMERIC, 2
    ) AS median_response_days
FROM order_reviews r
WHERE r.review_answer_timestamp IS NOT NULL
  AND r.review_creation_date IS NOT NULL
GROUP BY DATE_TRUNC('month', r.review_creation_date)::DATE
ORDER BY review_month;


-- ============================================================
-- Q45. Review Score vs. Delivery Performance
-- Uses: CASE, AVG, correlation analysis
-- ============================================================
SELECT
    r.review_score,
    COUNT(*) AS order_count,
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
    ), 1) AS avg_delivery_days,
    ROUND(
        COUNT(*) FILTER (
            WHERE o.order_delivered_customer_date > o.order_estimated_delivery_date
        )::NUMERIC / NULLIF(COUNT(*), 0) * 100, 1
    ) AS late_delivery_pct,
    ROUND(AVG(
        EXTRACT(EPOCH FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date)) / 86400.0
    ), 1) AS avg_days_vs_estimate
FROM order_reviews r
INNER JOIN orders o ON r.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY r.review_score
ORDER BY r.review_score;


-- ============================================================
-- Q46. Monthly Review Score Trend with LEAD
-- Uses: AVG, LEAD, Window Function
-- ============================================================
WITH monthly_reviews AS (
    SELECT
        DATE_TRUNC('month', r.review_creation_date)::DATE AS review_month,
        ROUND(AVG(r.review_score), 2) AS avg_score,
        COUNT(*) AS review_count
    FROM order_reviews r
    GROUP BY DATE_TRUNC('month', r.review_creation_date)::DATE
)
SELECT
    review_month,
    avg_score,
    review_count,
    LEAD(avg_score) OVER (ORDER BY review_month)    AS next_month_score,
    ROUND(
        LEAD(avg_score) OVER (ORDER BY review_month) - avg_score, 3
    ) AS score_change
FROM monthly_reviews
ORDER BY review_month;

RESET search_path;
