-- ============================================================
-- ProcessIQ — Customer Analytics (10 queries)
-- ============================================================
-- Business questions answered:
--   Q11. RFM Segmentation — classify customers by Recency, Frequency, Monetary.
--   Q12. Customer Lifetime Value (CLV) — total spend per unique customer.
--   Q13. Top 20 Customers by total spend.
--   Q14. New vs. Returning customers by month.
--   Q15. Customer Cohort Retention — monthly cohort analysis.
--   Q16. Customer acquisition trend — new unique customers per month.
--   Q17. Average days between first and last order (customer lifespan).
--   Q18. Customer state distribution.
--   Q19. Customer order frequency distribution.
--   Q20. High-value customer profile (top 5% spenders).
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- Q11. RFM Segmentation
-- Uses: CTE, NTILE, Window Function, CASE
-- ============================================================
WITH customer_metrics AS (
    SELECT
        c.customer_unique_id,
        MAX(o.order_purchase_timestamp)::DATE AS last_purchase,
        COUNT(DISTINCT o.order_id)             AS frequency,
        SUM(oi.price + oi.freight_value)       AS monetary
    FROM customers c
    INNER JOIN orders o       ON c.customer_id = o.customer_id
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),
rfm AS (
    SELECT
        *,
        (SELECT MAX(order_purchase_timestamp)::DATE FROM orders) - last_purchase AS recency_days,
        NTILE(5) OVER (ORDER BY last_purchase ASC)  AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC)       AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC)         AS m_score
    FROM customer_metrics
)
SELECT
    *,
    r_score + f_score + m_score AS rfm_total,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
        WHEN r_score >= 4 AND f_score >= 3                   THEN 'Loyal Customers'
        WHEN r_score >= 4 AND f_score <= 2                   THEN 'New Customers'
        WHEN r_score >= 3 AND f_score >= 3                   THEN 'Potential Loyalists'
        WHEN r_score >= 3 AND f_score <= 2                   THEN 'Promising'
        WHEN r_score = 2  AND f_score >= 3                   THEN 'At Risk'
        WHEN r_score = 2  AND f_score <= 2                   THEN 'About to Sleep'
        WHEN r_score = 1  AND f_score >= 3                   THEN 'Cannot Lose Them'
        WHEN r_score = 1  AND f_score <= 2                   THEN 'Lost'
        ELSE 'Others'
    END AS segment
FROM rfm
ORDER BY rfm_total DESC;


-- ============================================================
-- Q12. Customer Lifetime Value (CLV)
-- Uses: SUM, COUNT, AVG, JOIN
-- ============================================================
SELECT
    c.customer_unique_id,
    COUNT(DISTINCT o.order_id)                AS total_orders,
    SUM(oi.price + oi.freight_value)          AS lifetime_value,
    ROUND(AVG(oi.price + oi.freight_value), 2) AS avg_order_value,
    MIN(o.order_purchase_timestamp)::DATE     AS first_order,
    MAX(o.order_purchase_timestamp)::DATE     AS last_order,
    EXTRACT(DAY FROM MAX(o.order_purchase_timestamp) - MIN(o.order_purchase_timestamp))
        AS customer_lifespan_days
FROM customers c
INNER JOIN orders o       ON c.customer_id = o.customer_id
INNER JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_unique_id
ORDER BY lifetime_value DESC;


-- ============================================================
-- Q13. Top 20 Customers by Spend
-- Uses: SUM, ROW_NUMBER, LIMIT
-- ============================================================
SELECT
    ROW_NUMBER() OVER (ORDER BY SUM(oi.price + oi.freight_value) DESC) AS rank,
    c.customer_unique_id,
    c.customer_city,
    c.customer_state,
    COUNT(DISTINCT o.order_id)            AS total_orders,
    SUM(oi.price + oi.freight_value)      AS total_spent,
    AVG(r.review_score)                   AS avg_review
FROM customers c
INNER JOIN orders o       ON c.customer_id = o.customer_id
INNER JOIN order_items oi ON o.order_id = oi.order_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_unique_id, c.customer_city, c.customer_state
ORDER BY total_spent DESC
LIMIT 20;


-- ============================================================
-- Q14. New vs. Returning Customers by Month
-- Uses: CTE, CASE, window function (MIN OVER)
-- ============================================================
WITH customer_first_order AS (
    SELECT
        c.customer_unique_id,
        MIN(o.order_purchase_timestamp) AS first_order_ts
    FROM customers c
    INNER JOIN orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_unique_id
),
order_classification AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS order_month,
        c.customer_unique_id,
        CASE
            WHEN DATE_TRUNC('month', o.order_purchase_timestamp)
                 = DATE_TRUNC('month', cfo.first_order_ts)
            THEN 'New'
            ELSE 'Returning'
        END AS customer_type
    FROM orders o
    INNER JOIN customers c ON o.customer_id = c.customer_id
    INNER JOIN customer_first_order cfo ON c.customer_unique_id = cfo.customer_unique_id
)
SELECT
    order_month,
    COUNT(DISTINCT CASE WHEN customer_type = 'New' THEN customer_unique_id END)       AS new_customers,
    COUNT(DISTINCT CASE WHEN customer_type = 'Returning' THEN customer_unique_id END)  AS returning_customers,
    COUNT(DISTINCT customer_unique_id) AS total_customers
FROM order_classification
GROUP BY order_month
ORDER BY order_month;


-- ============================================================
-- Q15. Cohort Retention Analysis
-- Uses: CTE, DATE_TRUNC, CROSS JOIN lateral concept, COUNT DISTINCT
-- ============================================================
WITH cohort AS (
    SELECT
        c.customer_unique_id,
        DATE_TRUNC('month', MIN(o.order_purchase_timestamp))::DATE AS cohort_month
    FROM customers c
    INNER JOIN orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_unique_id
),
activity AS (
    SELECT
        c.customer_unique_id,
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS activity_month
    FROM customers c
    INNER JOIN orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_unique_id, DATE_TRUNC('month', o.order_purchase_timestamp)::DATE
)
SELECT
    co.cohort_month,
    EXTRACT(MONTH FROM AGE(a.activity_month, co.cohort_month))
        + EXTRACT(YEAR FROM AGE(a.activity_month, co.cohort_month)) * 12
        AS months_since_first,
    COUNT(DISTINCT a.customer_unique_id) AS active_customers,
    ROUND(
        COUNT(DISTINCT a.customer_unique_id)::NUMERIC
        / NULLIF((SELECT COUNT(DISTINCT customer_unique_id) FROM cohort WHERE cohort_month = co.cohort_month), 0) * 100,
        2
    ) AS retention_pct
FROM cohort co
INNER JOIN activity a ON co.customer_unique_id = a.customer_unique_id
GROUP BY co.cohort_month, months_since_first
ORDER BY co.cohort_month, months_since_first;


-- ============================================================
-- Q16. New Unique Customers per Month (Acquisition Trend)
-- Uses: MIN, DATE_TRUNC, COUNT
-- ============================================================
WITH first_purchase AS (
    SELECT
        c.customer_unique_id,
        DATE_TRUNC('month', MIN(o.order_purchase_timestamp))::DATE AS acquisition_month
    FROM customers c
    INNER JOIN orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_unique_id
)
SELECT
    acquisition_month,
    COUNT(*) AS new_customers,
    SUM(COUNT(*)) OVER (ORDER BY acquisition_month) AS cumulative_customers
FROM first_purchase
GROUP BY acquisition_month
ORDER BY acquisition_month;


-- ============================================================
-- Q17. Customer Lifespan (days between first and last order)
-- Uses: EXTRACT, AVG, PERCENTILE_CONT
-- ============================================================
WITH lifespan AS (
    SELECT
        c.customer_unique_id,
        EXTRACT(DAY FROM MAX(o.order_purchase_timestamp) - MIN(o.order_purchase_timestamp))
            AS lifespan_days,
        COUNT(DISTINCT o.order_id) AS order_count
    FROM customers c
    INNER JOIN orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_unique_id
    HAVING COUNT(DISTINCT o.order_id) > 1
)
SELECT
    COUNT(*) AS multi_order_customers,
    ROUND(AVG(lifespan_days), 1)     AS avg_lifespan_days,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY lifespan_days) AS median_lifespan_days,
    MAX(lifespan_days)               AS max_lifespan_days
FROM lifespan;


-- ============================================================
-- Q18. Customer Distribution by State
-- Uses: COUNT DISTINCT, percentage
-- ============================================================
WITH total AS (
    SELECT COUNT(DISTINCT customer_unique_id) AS grand_total FROM customers
)
SELECT
    c.customer_state,
    COUNT(DISTINCT c.customer_unique_id)       AS unique_customers,
    ROUND(
        COUNT(DISTINCT c.customer_unique_id)::NUMERIC / t.grand_total * 100, 2
    ) AS customer_pct
FROM customers c
CROSS JOIN total t
GROUP BY c.customer_state, t.grand_total
ORDER BY unique_customers DESC;


-- ============================================================
-- Q19. Order Frequency Distribution
-- Uses: CTE, CASE, bucket classification
-- ============================================================
WITH customer_freq AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS order_count
    FROM customers c
    INNER JOIN orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_unique_id
)
SELECT
    CASE
        WHEN order_count = 1  THEN '1 order'
        WHEN order_count = 2  THEN '2 orders'
        WHEN order_count = 3  THEN '3 orders'
        WHEN order_count <= 5 THEN '4-5 orders'
        ELSE '6+ orders'
    END AS frequency_bucket,
    COUNT(*) AS customer_count,
    ROUND(COUNT(*)::NUMERIC / SUM(COUNT(*)) OVER () * 100, 2) AS pct
FROM customer_freq
GROUP BY
    CASE
        WHEN order_count = 1  THEN '1 order'
        WHEN order_count = 2  THEN '2 orders'
        WHEN order_count = 3  THEN '3 orders'
        WHEN order_count <= 5 THEN '4-5 orders'
        ELSE '6+ orders'
    END
ORDER BY customer_count DESC;


-- ============================================================
-- Q20. High-Value Customer Profile (Top 5% Spenders)
-- Uses: PERCENTILE_CONT, CTE, subquery filter
-- ============================================================
WITH customer_spend AS (
    SELECT
        c.customer_unique_id,
        c.customer_state,
        SUM(oi.price + oi.freight_value) AS total_spent,
        COUNT(DISTINCT o.order_id) AS total_orders,
        AVG(r.review_score) AS avg_review
    FROM customers c
    INNER JOIN orders o       ON c.customer_id = o.customer_id
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    LEFT  JOIN order_reviews r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id, c.customer_state
),
threshold AS (
    SELECT PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY total_spent) AS p95
    FROM customer_spend
)
SELECT
    cs.*,
    'Top 5%' AS customer_tier
FROM customer_spend cs
CROSS JOIN threshold t
WHERE cs.total_spent >= t.p95
ORDER BY cs.total_spent DESC;

RESET search_path;
