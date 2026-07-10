-- ============================================================
-- ProcessIQ — Views
-- ============================================================
-- Pre-joined views that flatten the normalised schema for
-- common analytical access patterns. These are lightweight
-- (no materialisation) and always reflect current data.
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- v_order_details
-- Denormalised order-level fact table joining orders, items,
-- payments, customers, products, sellers, and categories.
-- This is the primary view for Power BI and ad-hoc analytics.
-- ============================================================
CREATE OR REPLACE VIEW analytics.v_order_details AS
SELECT
    o.order_id,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,

    -- Customer
    c.customer_id,
    c.customer_unique_id,
    c.customer_city,
    c.customer_state,
    c.customer_zip_code_prefix,

    -- Item
    oi.order_item_id,
    oi.price,
    oi.freight_value,
    oi.price + oi.freight_value AS total_item_value,
    oi.shipping_limit_date,

    -- Product
    p.product_id,
    p.product_category_name,
    pct.product_category_name_english,
    p.product_weight_g,

    -- Seller
    s.seller_id,
    s.seller_city,
    s.seller_state,

    -- Derived timestamps
    EXTRACT(YEAR  FROM o.order_purchase_timestamp) AS order_year,
    EXTRACT(MONTH FROM o.order_purchase_timestamp) AS order_month,
    DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS order_month_start

FROM orders o
INNER JOIN customers c   ON o.customer_id = c.customer_id
INNER JOIN order_items oi ON o.order_id = oi.order_id
INNER JOIN products p     ON oi.product_id = p.product_id
INNER JOIN sellers s      ON oi.seller_id = s.seller_id
LEFT  JOIN product_category_translation pct
    ON p.product_category_name = pct.product_category_name;


-- ============================================================
-- v_customer_orders
-- Customer-level aggregation: total orders, spend, avg review.
-- ============================================================
CREATE OR REPLACE VIEW analytics.v_customer_orders AS
SELECT
    c.customer_unique_id,
    COUNT(DISTINCT o.order_id)               AS total_orders,
    SUM(oi.price + oi.freight_value)         AS total_spent,
    AVG(oi.price + oi.freight_value)         AS avg_order_value,
    MIN(o.order_purchase_timestamp)          AS first_order_date,
    MAX(o.order_purchase_timestamp)          AS last_order_date,
    AVG(r.review_score)                      AS avg_review_score

FROM customers c
INNER JOIN orders o       ON c.customer_id = o.customer_id
INNER JOIN order_items oi ON o.order_id = oi.order_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_unique_id;


-- ============================================================
-- v_seller_performance
-- Seller KPIs: revenue, items sold, avg delivery time, reviews.
-- ============================================================
CREATE OR REPLACE VIEW analytics.v_seller_performance AS
SELECT
    s.seller_id,
    s.seller_city,
    s.seller_state,
    COUNT(DISTINCT o.order_id)                         AS total_orders,
    COUNT(oi.order_item_id)                            AS total_items_sold,
    SUM(oi.price)                                      AS total_revenue,
    SUM(oi.freight_value)                               AS total_freight,
    AVG(r.review_score)                                AS avg_review_score,
    AVG(EXTRACT(EPOCH FROM (
        o.order_delivered_customer_date - o.order_purchase_timestamp
    )) / 86400.0)                                      AS avg_delivery_days

FROM sellers s
INNER JOIN order_items oi ON s.seller_id = oi.seller_id
INNER JOIN orders o       ON oi.order_id = o.order_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY s.seller_id, s.seller_city, s.seller_state;


-- ============================================================
-- v_product_performance
-- Product-level KPIs: units sold, revenue, avg score.
-- ============================================================
CREATE OR REPLACE VIEW analytics.v_product_performance AS
SELECT
    p.product_id,
    p.product_category_name,
    pct.product_category_name_english,
    COUNT(oi.order_item_id)               AS units_sold,
    SUM(oi.price)                         AS total_revenue,
    AVG(oi.price)                         AS avg_price,
    AVG(r.review_score)                   AS avg_review_score

FROM products p
INNER JOIN order_items oi ON p.product_id = oi.product_id
INNER JOIN orders o       ON oi.order_id = o.order_id
LEFT  JOIN order_reviews r ON o.order_id = r.order_id
LEFT  JOIN product_category_translation pct
    ON p.product_category_name = pct.product_category_name
WHERE o.order_status = 'delivered'
GROUP BY p.product_id, p.product_category_name, pct.product_category_name_english;


-- ============================================================
-- v_delivery_performance
-- Order-level delivery metrics for process intelligence.
-- ============================================================
CREATE OR REPLACE VIEW analytics.v_delivery_performance AS
SELECT
    o.order_id,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,

    -- Cycle time components (in days)
    EXTRACT(EPOCH FROM (o.order_approved_at - o.order_purchase_timestamp))
        / 86400.0 AS approval_time_days,

    EXTRACT(EPOCH FROM (o.order_delivered_carrier_date - o.order_approved_at))
        / 86400.0 AS processing_time_days,

    EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_delivered_carrier_date))
        / 86400.0 AS transit_time_days,

    EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp))
        / 86400.0 AS total_delivery_days,

    -- SLA: was it delivered before or on the estimated date?
    CASE
        WHEN o.order_delivered_customer_date <= o.order_estimated_delivery_date THEN TRUE
        ELSE FALSE
    END AS sla_met,

    -- Days early (positive) or late (negative relative to SLA)
    EXTRACT(EPOCH FROM (o.order_estimated_delivery_date - o.order_delivered_customer_date))
        / 86400.0 AS days_vs_estimate,

    c.customer_state,
    c.customer_city

FROM orders o
INNER JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;

RESET search_path;
