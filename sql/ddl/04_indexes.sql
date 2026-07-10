-- ============================================================
-- ProcessIQ — Indexes
-- ============================================================
-- B-tree indexes for the most common query patterns:
--   • Date-range scans (monthly revenue, delivery windows)
--   • FK lookups (order → customer, order → product)
--   • Status filters (order_status, payment_type)
--   • Geographical grouping (state, zip code)
--
-- Index names follow the convention: idx_<table>_<column(s)>
-- ============================================================

SET search_path TO analytics;

-- ----- orders -----
CREATE INDEX IF NOT EXISTS idx_orders_purchase_ts
    ON orders (order_purchase_timestamp);

CREATE INDEX IF NOT EXISTS idx_orders_status
    ON orders (order_status);

CREATE INDEX IF NOT EXISTS idx_orders_customer
    ON orders (customer_id);

CREATE INDEX IF NOT EXISTS idx_orders_delivered_ts
    ON orders (order_delivered_customer_date);

CREATE INDEX IF NOT EXISTS idx_orders_approved_at
    ON orders (order_approved_at);

-- Composite: status + purchase date for filtered date-range queries
CREATE INDEX IF NOT EXISTS idx_orders_status_purchase
    ON orders (order_status, order_purchase_timestamp);

-- ----- order_items -----
CREATE INDEX IF NOT EXISTS idx_oi_product
    ON order_items (product_id);

CREATE INDEX IF NOT EXISTS idx_oi_seller
    ON order_items (seller_id);

CREATE INDEX IF NOT EXISTS idx_oi_order
    ON order_items (order_id);

-- ----- order_payments -----
CREATE INDEX IF NOT EXISTS idx_op_order
    ON order_payments (order_id);

CREATE INDEX IF NOT EXISTS idx_op_type
    ON order_payments (payment_type);

-- ----- order_reviews -----
CREATE INDEX IF NOT EXISTS idx_or_order
    ON order_reviews (order_id);

CREATE INDEX IF NOT EXISTS idx_or_score
    ON order_reviews (review_score);

CREATE INDEX IF NOT EXISTS idx_or_creation
    ON order_reviews (review_creation_date);

-- ----- customers -----
CREATE INDEX IF NOT EXISTS idx_cust_state
    ON customers (customer_state);

CREATE INDEX IF NOT EXISTS idx_cust_unique
    ON customers (customer_unique_id);

CREATE INDEX IF NOT EXISTS idx_cust_zip
    ON customers (customer_zip_code_prefix);

-- ----- sellers -----
CREATE INDEX IF NOT EXISTS idx_seller_state
    ON sellers (seller_state);

CREATE INDEX IF NOT EXISTS idx_seller_zip
    ON sellers (seller_zip_code_prefix);

-- ----- products -----
CREATE INDEX IF NOT EXISTS idx_prod_category
    ON products (product_category_name);

-- ----- geolocation -----
CREATE INDEX IF NOT EXISTS idx_geo_zip
    ON geolocation (geolocation_zip_code_prefix);

CREATE INDEX IF NOT EXISTS idx_geo_state
    ON geolocation (geolocation_state);

RESET search_path;
