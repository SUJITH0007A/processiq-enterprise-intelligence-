-- ============================================================
-- ProcessIQ — Product Analytics (8 queries)
-- ============================================================
-- Business questions answered:
--   Q21. Top 15 products by units sold.
--   Q22. Category performance — revenue, units, AOV, review score.
--   Q23. Product revenue contribution (cumulative % — Pareto).
--   Q24. Category monthly trend — time-series per category.
--   Q25. Products with highest freight-to-price ratio.
--   Q26. Product dimension analysis (weight vs. review score).
--   Q27. Cross-category basket analysis (orders with 2+ categories).
--   Q28. Category growth — month-over-month by category.
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- Q21. Top 15 Products by Units Sold
-- Uses: COUNT, RANK, JOIN, LIMIT
-- ============================================================
SELECT
    RANK() OVER (ORDER BY COUNT(*) DESC) AS rank,
    p.product_id,
    COALESCE(pct.product_category_name_english, p.product_category_name) AS category,
    COUNT(*)                              AS units_sold,
    SUM(oi.price)                         AS total_revenue,
    ROUND(AVG(oi.price), 2)               AS avg_price,
    ROUND(AVG(r.review_score), 2)         AS avg_review
FROM order_items oi
INNER JOIN orders o    ON oi.order_id = o.order_id
INNER JOIN products p  ON oi.product_id = p.product_id
LEFT  JOIN product_category_translation pct
    ON p.product_category_name = pct.product_category_name
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY p.product_id, COALESCE(pct.product_category_name_english, p.product_category_name)
ORDER BY units_sold DESC
LIMIT 15;


-- ============================================================
-- Q22. Category Performance Scorecard
-- Uses: DENSE_RANK, multiple aggregations, JOIN
-- ============================================================
SELECT
    COALESCE(pct.product_category_name_english, p.product_category_name) AS category,
    COUNT(DISTINCT oi.order_id)            AS order_count,
    COUNT(oi.order_item_id)                AS units_sold,
    SUM(oi.price)                          AS total_revenue,
    ROUND(AVG(oi.price), 2)               AS avg_unit_price,
    SUM(oi.freight_value)                  AS total_freight,
    ROUND(AVG(r.review_score), 2)         AS avg_review,
    DENSE_RANK() OVER (ORDER BY SUM(oi.price) DESC) AS revenue_rank
FROM order_items oi
INNER JOIN orders o    ON oi.order_id = o.order_id
INNER JOIN products p  ON oi.product_id = p.product_id
LEFT  JOIN product_category_translation pct
    ON p.product_category_name = pct.product_category_name
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY COALESCE(pct.product_category_name_english, p.product_category_name)
ORDER BY total_revenue DESC;


-- ============================================================
-- Q23. Product Revenue Contribution — Pareto Analysis
-- Uses: CTE, Window Function (SUM OVER), cumulative percentage
-- ============================================================
WITH product_revenue AS (
    SELECT
        p.product_id,
        COALESCE(pct.product_category_name_english, p.product_category_name) AS category,
        SUM(oi.price) AS revenue
    FROM order_items oi
    INNER JOIN products p ON oi.product_id = p.product_id
    LEFT  JOIN product_category_translation pct
        ON p.product_category_name = pct.product_category_name
    GROUP BY p.product_id, COALESCE(pct.product_category_name_english, p.product_category_name)
),
ranked AS (
    SELECT
        *,
        SUM(revenue) OVER (ORDER BY revenue DESC) AS cumulative_revenue,
        SUM(revenue) OVER ()                       AS grand_total,
        ROW_NUMBER() OVER (ORDER BY revenue DESC)  AS product_rank
    FROM product_revenue
)
SELECT
    product_rank,
    product_id,
    category,
    revenue,
    cumulative_revenue,
    ROUND(cumulative_revenue / grand_total * 100, 2) AS cumulative_pct
FROM ranked
WHERE cumulative_revenue / grand_total <= 0.80
ORDER BY product_rank;


-- ============================================================
-- Q24. Category Monthly Revenue Trend (top 5 categories)
-- Uses: CTE, subquery, DATE_TRUNC
-- ============================================================
WITH top_categories AS (
    SELECT COALESCE(pct.product_category_name_english, p.product_category_name) AS category
    FROM order_items oi
    INNER JOIN products p ON oi.product_id = p.product_id
    LEFT  JOIN product_category_translation pct
        ON p.product_category_name = pct.product_category_name
    GROUP BY COALESCE(pct.product_category_name_english, p.product_category_name)
    ORDER BY SUM(oi.price) DESC
    LIMIT 5
)
SELECT
    DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS month,
    COALESCE(pct.product_category_name_english, p.product_category_name) AS category,
    SUM(oi.price) AS monthly_revenue,
    COUNT(*)      AS units_sold
FROM order_items oi
INNER JOIN orders o   ON oi.order_id = o.order_id
INNER JOIN products p ON oi.product_id = p.product_id
LEFT  JOIN product_category_translation pct
    ON p.product_category_name = pct.product_category_name
WHERE COALESCE(pct.product_category_name_english, p.product_category_name) IN (SELECT category FROM top_categories)
  AND o.order_status = 'delivered'
GROUP BY DATE_TRUNC('month', o.order_purchase_timestamp)::DATE,
         COALESCE(pct.product_category_name_english, p.product_category_name)
ORDER BY month, category;


-- ============================================================
-- Q25. Products with Highest Freight-to-Price Ratio
-- Uses: CASE, ROUND, HAVING, ratio
-- ============================================================
SELECT
    p.product_id,
    COALESCE(pct.product_category_name_english, 'Unknown') AS category,
    p.product_weight_g,
    ROUND(AVG(oi.price), 2)          AS avg_price,
    ROUND(AVG(oi.freight_value), 2)  AS avg_freight,
    ROUND(
        CASE WHEN AVG(oi.price) > 0
             THEN AVG(oi.freight_value) / AVG(oi.price) * 100
             ELSE 0
        END, 2
    ) AS freight_price_ratio_pct
FROM order_items oi
INNER JOIN products p ON oi.product_id = p.product_id
LEFT  JOIN product_category_translation pct
    ON p.product_category_name = pct.product_category_name
GROUP BY p.product_id, COALESCE(pct.product_category_name_english, 'Unknown'), p.product_weight_g
HAVING AVG(oi.price) > 0
ORDER BY freight_price_ratio_pct DESC
LIMIT 20;


-- ============================================================
-- Q26. Product Weight vs. Review Score Analysis
-- Uses: CASE bucket, AVG, GROUP BY
-- ============================================================
SELECT
    CASE
        WHEN p.product_weight_g < 500   THEN 'Light (<500g)'
        WHEN p.product_weight_g < 2000  THEN 'Medium (500g-2kg)'
        WHEN p.product_weight_g < 10000 THEN 'Heavy (2kg-10kg)'
        ELSE 'Very Heavy (>10kg)'
    END AS weight_bucket,
    COUNT(DISTINCT p.product_id)    AS product_count,
    COUNT(oi.order_item_id)         AS total_units_sold,
    ROUND(AVG(oi.price), 2)        AS avg_price,
    ROUND(AVG(oi.freight_value), 2) AS avg_freight,
    ROUND(AVG(r.review_score), 2)  AS avg_review_score
FROM order_items oi
INNER JOIN orders o    ON oi.order_id = o.order_id
INNER JOIN products p  ON oi.product_id = p.product_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
  AND p.product_weight_g IS NOT NULL
GROUP BY
    CASE
        WHEN p.product_weight_g < 500   THEN 'Light (<500g)'
        WHEN p.product_weight_g < 2000  THEN 'Medium (500g-2kg)'
        WHEN p.product_weight_g < 10000 THEN 'Heavy (2kg-10kg)'
        ELSE 'Very Heavy (>10kg)'
    END
ORDER BY avg_review_score DESC;


-- ============================================================
-- Q27. Cross-Category Basket Analysis
-- Uses: CTE, COUNT DISTINCT, HAVING, multi-category orders
-- ============================================================
WITH multi_cat_orders AS (
    SELECT
        oi.order_id,
        COUNT(DISTINCT p.product_category_name) AS category_count
    FROM order_items oi
    INNER JOIN products p ON oi.product_id = p.product_id
    GROUP BY oi.order_id
    HAVING COUNT(DISTINCT p.product_category_name) >= 2
)
SELECT
    COALESCE(pct.product_category_name_english, p.product_category_name) AS category,
    COUNT(DISTINCT mco.order_id) AS multi_cat_appearances,
    ROUND(
        COUNT(DISTINCT mco.order_id)::NUMERIC
        / NULLIF((SELECT COUNT(*) FROM multi_cat_orders), 0) * 100,
        2
    ) AS pct_of_multi_cat_orders
FROM multi_cat_orders mco
INNER JOIN order_items oi ON mco.order_id = oi.order_id
INNER JOIN products p     ON oi.product_id = p.product_id
LEFT  JOIN product_category_translation pct
    ON p.product_category_name = pct.product_category_name
GROUP BY COALESCE(pct.product_category_name_english, p.product_category_name)
ORDER BY multi_cat_appearances DESC
LIMIT 15;


-- ============================================================
-- Q28. Category Growth — Month-over-Month
-- Uses: CTE, LAG, growth percentage
-- ============================================================
WITH category_monthly AS (
    SELECT
        COALESCE(pct.product_category_name_english, p.product_category_name) AS category,
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS month,
        SUM(oi.price) AS revenue
    FROM order_items oi
    INNER JOIN orders o    ON oi.order_id = o.order_id
    INNER JOIN products p  ON oi.product_id = p.product_id
    LEFT  JOIN product_category_translation pct
        ON p.product_category_name = pct.product_category_name
    WHERE o.order_status = 'delivered'
    GROUP BY COALESCE(pct.product_category_name_english, p.product_category_name),
             DATE_TRUNC('month', o.order_purchase_timestamp)::DATE
)
SELECT
    category,
    month,
    revenue,
    LAG(revenue) OVER (PARTITION BY category ORDER BY month) AS prev_month_revenue,
    ROUND(
        (revenue - LAG(revenue) OVER (PARTITION BY category ORDER BY month))
        / NULLIF(LAG(revenue) OVER (PARTITION BY category ORDER BY month), 0) * 100,
        2
    ) AS growth_pct
FROM category_monthly
ORDER BY category, month;

RESET search_path;
