-- ============================================================
-- ProcessIQ — Process Intelligence: Customer Journey
-- ============================================================
-- Celonis-inspired metrics:
--   • Customer journey mapping (touchpoints per order)
--   • Repeat purchase behaviour
--   • Time between orders for repeat customers
--   • Churn risk signals
--   • Customer satisfaction journey (score evolution)
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- PI-19. Customer Journey Touchpoints
-- Maps each order to its lifecycle events as a journey.
-- Uses: CTE, CASE, timestamp progression
-- ============================================================
SELECT
    o.order_id,
    c.customer_unique_id,

    -- Touchpoint 1: Purchase
    o.order_purchase_timestamp AS tp1_purchase,

    -- Touchpoint 2: Payment approved
    o.order_approved_at AS tp2_approval,
    ROUND(EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp)) / 3600.0, 2)
        AS hours_to_approval,

    -- Touchpoint 3: Shipped
    o.order_delivered_carrier_date AS tp3_shipped,

    -- Touchpoint 4: Delivered
    o.order_delivered_customer_date AS tp4_delivered,

    -- Touchpoint 5: Review submitted
    r.review_creation_date AS tp5_review,
    r.review_score,

    -- Total journey duration (purchase → review)
    ROUND(EXTRACT(EPOCH FROM (
        COALESCE(r.review_creation_date, o.order_delivered_customer_date)
        - o.order_purchase_timestamp
    )) / 86400.0, 1) AS journey_days,

    -- Final status
    o.order_status

FROM orders o
INNER JOIN customers c ON o.customer_id = c.customer_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
ORDER BY o.order_purchase_timestamp DESC;


-- ============================================================
-- PI-20. Repeat Purchase Behaviour
-- Analyses customers with multiple orders.
-- Uses: COUNT, HAVING, LAG, Window Function
-- ============================================================
WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp
        ) AS order_sequence,
        LAG(o.order_purchase_timestamp) OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp
        ) AS prev_order_ts
    FROM customers c
    INNER JOIN orders o ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
),
repeat_customers AS (
    SELECT
        customer_unique_id,
        MAX(order_sequence) AS total_orders,
        AVG(
            EXTRACT(EPOCH FROM (order_purchase_timestamp - prev_order_ts)) / 86400.0
        ) AS avg_days_between_orders
    FROM customer_orders
    WHERE prev_order_ts IS NOT NULL
    GROUP BY customer_unique_id
)
SELECT
    CASE
        WHEN total_orders = 2 THEN '2 orders'
        WHEN total_orders = 3 THEN '3 orders'
        WHEN total_orders <= 5 THEN '4-5 orders'
        ELSE '6+ orders'
    END AS repeat_bucket,
    COUNT(*) AS customer_count,
    ROUND(AVG(avg_days_between_orders), 1) AS avg_repurchase_days,
    ROUND(MIN(avg_days_between_orders), 1) AS min_repurchase_days,
    ROUND(MAX(avg_days_between_orders), 1) AS max_repurchase_days
FROM repeat_customers
GROUP BY
    CASE
        WHEN total_orders = 2 THEN '2 orders'
        WHEN total_orders = 3 THEN '3 orders'
        WHEN total_orders <= 5 THEN '4-5 orders'
        ELSE '6+ orders'
    END
ORDER BY customer_count DESC;


-- ============================================================
-- PI-21. Inter-Order Time Analysis
-- Time gap between consecutive orders for repeat buyers.
-- Uses: LAG, EXTRACT, PERCENTILE_CONT
-- ============================================================
WITH order_gaps AS (
    SELECT
        c.customer_unique_id,
        o.order_purchase_timestamp,
        LAG(o.order_purchase_timestamp) OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp
        ) AS prev_purchase,
        EXTRACT(EPOCH FROM (
            o.order_purchase_timestamp - LAG(o.order_purchase_timestamp) OVER (
                PARTITION BY c.customer_unique_id
                ORDER BY o.order_purchase_timestamp
            )
        )) / 86400.0 AS days_since_last
    FROM customers c
    INNER JOIN orders o ON c.customer_id = o.customer_id
)
SELECT
    COUNT(*) AS repeat_purchases,
    ROUND(AVG(days_since_last), 1) AS avg_days_between,
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY days_since_last)::NUMERIC, 1)
        AS median_days_between,
    ROUND(PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY days_since_last)::NUMERIC, 1)
        AS p25_days,
    ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY days_since_last)::NUMERIC, 1)
        AS p75_days
FROM order_gaps
WHERE days_since_last IS NOT NULL;


-- ============================================================
-- PI-22. Churn Risk Signals
-- Customers whose recency is above the 90th percentile.
-- Uses: CTE, PERCENTILE_CONT, CASE
-- ============================================================
WITH customer_recency AS (
    SELECT
        c.customer_unique_id,
        MAX(o.order_purchase_timestamp)::DATE AS last_order,
        (SELECT MAX(order_purchase_timestamp)::DATE FROM orders)
            - MAX(o.order_purchase_timestamp)::DATE AS days_inactive,
        COUNT(DISTINCT o.order_id) AS total_orders,
        SUM(oi.price + oi.freight_value) AS total_spent,
        AVG(r.review_score) AS avg_review
    FROM customers c
    INNER JOIN orders o       ON c.customer_id = o.customer_id
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    LEFT  JOIN order_reviews r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),
thresholds AS (
    SELECT
        PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY days_inactive) AS p90_inactive
    FROM customer_recency
)
SELECT
    cr.*,
    CASE
        WHEN cr.days_inactive >= t.p90_inactive AND cr.total_orders >= 2 THEN 'High Churn Risk - Valuable'
        WHEN cr.days_inactive >= t.p90_inactive                          THEN 'High Churn Risk'
        WHEN cr.days_inactive >= t.p90_inactive * 0.7                    THEN 'Medium Churn Risk'
        ELSE 'Low Risk'
    END AS churn_risk_level
FROM customer_recency cr
CROSS JOIN thresholds t
ORDER BY days_inactive DESC;


-- ============================================================
-- PI-23. Customer Satisfaction Journey
-- How review scores evolve across a customer's orders.
-- Uses: ROW_NUMBER, AVG, Window Function
-- ============================================================
WITH scored_orders AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp,
        r.review_score,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp
        ) AS order_number,
        AVG(r.review_score) OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS running_avg_score
    FROM customers c
    INNER JOIN orders o ON c.customer_id = o.customer_id
    INNER JOIN order_reviews r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered'
)
SELECT
    order_number,
    COUNT(*)                          AS customers_at_this_order,
    ROUND(AVG(review_score), 2)       AS avg_score,
    ROUND(AVG(running_avg_score), 2)  AS avg_running_score,
    COUNT(*) FILTER (WHERE review_score = 5) AS five_star,
    COUNT(*) FILTER (WHERE review_score = 1) AS one_star
FROM scored_orders
GROUP BY order_number
HAVING COUNT(*) >= 10
ORDER BY order_number;

RESET search_path;
