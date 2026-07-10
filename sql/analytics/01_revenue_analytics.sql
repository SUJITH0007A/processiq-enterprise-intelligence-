-- ============================================================
-- ProcessIQ — Revenue Analytics (10 queries)
-- ============================================================
-- Business questions answered:
--   Q1.  What is the monthly revenue trend?
--   Q2.  What is the quarter-over-quarter revenue growth?
--   Q3.  What is the cumulative (running total) revenue?
--   Q4.  What are the top 10 revenue-generating product categories?
--   Q5.  What is the average order value (AOV) by month?
--   Q6.  What is the revenue breakdown by payment type?
--   Q7.  What is the revenue contribution by state?
--   Q8.  What percentage of total revenue does the top 20% of orders produce?
--   Q9.  What is the freight-to-revenue ratio by category?
--   Q10. Daily revenue with 7-day moving average.
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- Q1. Monthly Revenue Trend
-- Uses: DATE_TRUNC, SUM, GROUP BY, ORDER BY
-- ============================================================
SELECT
    DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS revenue_month,
    COUNT(DISTINCT o.order_id)                            AS total_orders,
    SUM(oi.price)                                         AS product_revenue,
    SUM(oi.freight_value)                                 AS freight_revenue,
    SUM(oi.price + oi.freight_value)                      AS total_revenue
FROM orders o
INNER JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.order_status NOT IN ('canceled', 'unavailable')
GROUP BY DATE_TRUNC('month', o.order_purchase_timestamp)::DATE
ORDER BY revenue_month;


-- ============================================================
-- Q2. Quarter-over-Quarter Revenue Growth
-- Uses: CTE, DATE_TRUNC, LAG, Window Function
-- ============================================================
WITH quarterly_revenue AS (
    SELECT
        DATE_TRUNC('quarter', o.order_purchase_timestamp)::DATE AS revenue_quarter,
        SUM(oi.price + oi.freight_value) AS total_revenue
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY DATE_TRUNC('quarter', o.order_purchase_timestamp)::DATE
)
SELECT
    revenue_quarter,
    total_revenue,
    LAG(total_revenue) OVER (ORDER BY revenue_quarter) AS prev_quarter_revenue,
    ROUND(
        (total_revenue - LAG(total_revenue) OVER (ORDER BY revenue_quarter))
        / NULLIF(LAG(total_revenue) OVER (ORDER BY revenue_quarter), 0) * 100,
        2
    ) AS growth_pct
FROM quarterly_revenue
ORDER BY revenue_quarter;


-- ============================================================
-- Q3. Cumulative (Running Total) Revenue
-- Uses: Window Function (SUM OVER), ORDER BY
-- ============================================================
WITH monthly AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS revenue_month,
        SUM(oi.price + oi.freight_value) AS monthly_revenue
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY DATE_TRUNC('month', o.order_purchase_timestamp)::DATE
)
SELECT
    revenue_month,
    monthly_revenue,
    SUM(monthly_revenue) OVER (ORDER BY revenue_month) AS cumulative_revenue
FROM monthly
ORDER BY revenue_month;


-- ============================================================
-- Q4. Top 10 Revenue Categories
-- Uses: JOIN, SUM, GROUP BY, RANK, LIMIT
-- ============================================================
SELECT
    COALESCE(pct.product_category_name_english, p.product_category_name) AS category,
    SUM(oi.price)                   AS category_revenue,
    COUNT(DISTINCT o.order_id)      AS order_count,
    RANK() OVER (ORDER BY SUM(oi.price) DESC) AS revenue_rank
FROM order_items oi
INNER JOIN orders o    ON oi.order_id = o.order_id
INNER JOIN products p  ON oi.product_id = p.product_id
LEFT  JOIN product_category_translation pct
    ON p.product_category_name = pct.product_category_name
WHERE o.order_status = 'delivered'
GROUP BY COALESCE(pct.product_category_name_english, p.product_category_name)
ORDER BY category_revenue DESC
LIMIT 10;


-- ============================================================
-- Q5. Average Order Value (AOV) by Month
-- Uses: CTE, AVG, subquery
-- ============================================================
WITH order_totals AS (
    SELECT
        o.order_id,
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS order_month,
        SUM(oi.price + oi.freight_value) AS order_value
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY o.order_id, DATE_TRUNC('month', o.order_purchase_timestamp)::DATE
)
SELECT
    order_month,
    COUNT(order_id)              AS total_orders,
    ROUND(AVG(order_value), 2)   AS avg_order_value,
    ROUND(MIN(order_value), 2)   AS min_order_value,
    ROUND(MAX(order_value), 2)   AS max_order_value
FROM order_totals
GROUP BY order_month
ORDER BY order_month;


-- ============================================================
-- Q6. Revenue by Payment Type
-- Uses: CASE, SUM, GROUP BY, percentage calculation
-- ============================================================
WITH total AS (
    SELECT SUM(payment_value) AS grand_total FROM order_payments
)
SELECT
    op.payment_type,
    COUNT(*)                          AS transaction_count,
    SUM(op.payment_value)             AS payment_revenue,
    ROUND(
        SUM(op.payment_value) / t.grand_total * 100, 2
    )                                 AS revenue_pct
FROM order_payments op
CROSS JOIN total t
GROUP BY op.payment_type, t.grand_total
ORDER BY payment_revenue DESC;


-- ============================================================
-- Q7. Revenue by State (Top 10)
-- Uses: JOIN, SUM, GROUP BY, DENSE_RANK
-- ============================================================
SELECT
    c.customer_state,
    COUNT(DISTINCT o.order_id)           AS total_orders,
    SUM(oi.price + oi.freight_value)     AS total_revenue,
    ROUND(AVG(oi.price + oi.freight_value), 2) AS avg_item_value,
    DENSE_RANK() OVER (ORDER BY SUM(oi.price + oi.freight_value) DESC) AS state_rank
FROM orders o
INNER JOIN customers c   ON o.customer_id = c.customer_id
INNER JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY total_revenue DESC
LIMIT 10;


-- ============================================================
-- Q8. Pareto Analysis — Top 20% Orders Revenue Contribution
-- Uses: CTE, NTILE, Window Function, percentage
-- ============================================================
WITH order_values AS (
    SELECT
        o.order_id,
        SUM(oi.price + oi.freight_value) AS order_total,
        NTILE(5) OVER (ORDER BY SUM(oi.price + oi.freight_value) DESC) AS quintile
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY o.order_id
),
summary AS (
    SELECT SUM(order_total) AS grand_total FROM order_values
)
SELECT
    quintile,
    COUNT(*)                AS order_count,
    SUM(ov.order_total)     AS quintile_revenue,
    ROUND(SUM(ov.order_total) / s.grand_total * 100, 2) AS revenue_pct
FROM order_values ov
CROSS JOIN summary s
GROUP BY quintile, s.grand_total
ORDER BY quintile;


-- ============================================================
-- Q9. Freight-to-Revenue Ratio by Category
-- Uses: CASE, ROUND, ratio calculation
-- ============================================================
SELECT
    COALESCE(pct.product_category_name_english, 'Unknown') AS category,
    SUM(oi.price)          AS product_revenue,
    SUM(oi.freight_value)  AS freight_cost,
    ROUND(
        CASE WHEN SUM(oi.price) > 0
             THEN SUM(oi.freight_value) / SUM(oi.price) * 100
             ELSE 0
        END, 2
    ) AS freight_revenue_ratio_pct
FROM order_items oi
INNER JOIN products p ON oi.product_id = p.product_id
LEFT  JOIN product_category_translation pct
    ON p.product_category_name = pct.product_category_name
GROUP BY COALESCE(pct.product_category_name_english, 'Unknown')
HAVING SUM(oi.price) > 0
ORDER BY freight_revenue_ratio_pct DESC;


-- ============================================================
-- Q10. Daily Revenue with 7-Day Moving Average
-- Uses: Window Function (AVG OVER ROWS BETWEEN)
-- ============================================================
WITH daily_revenue AS (
    SELECT
        o.order_purchase_timestamp::DATE AS revenue_date,
        SUM(oi.price + oi.freight_value) AS daily_total
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY o.order_purchase_timestamp::DATE
)
SELECT
    revenue_date,
    daily_total,
    ROUND(
        AVG(daily_total) OVER (
            ORDER BY revenue_date
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ), 2
    ) AS moving_avg_7d
FROM daily_revenue
ORDER BY revenue_date;

RESET search_path;
