-- ============================================================
-- ProcessIQ — Staging Tables
-- ============================================================
-- Mirror the Olist CSV column structure with all TEXT columns.
-- No constraints, no foreign keys — this is the raw landing zone.
-- The ETL pipeline loads CSVs here, then cleans and promotes
-- data into the analytics schema.
-- ============================================================

-- ----- Customers -----
DROP TABLE IF EXISTS staging.stg_customers;
CREATE TABLE staging.stg_customers (
    customer_id                TEXT,
    customer_unique_id         TEXT,
    customer_zip_code_prefix   TEXT,
    customer_city              TEXT,
    customer_state             TEXT
);

-- ----- Geolocation -----
DROP TABLE IF EXISTS staging.stg_geolocation;
CREATE TABLE staging.stg_geolocation (
    geolocation_zip_code_prefix  TEXT,
    geolocation_lat              TEXT,
    geolocation_lng              TEXT,
    geolocation_city             TEXT,
    geolocation_state            TEXT
);

-- ----- Order Items -----
DROP TABLE IF EXISTS staging.stg_order_items;
CREATE TABLE staging.stg_order_items (
    order_id             TEXT,
    order_item_id        TEXT,
    product_id           TEXT,
    seller_id            TEXT,
    shipping_limit_date  TEXT,
    price                TEXT,
    freight_value        TEXT
);

-- ----- Order Payments -----
DROP TABLE IF EXISTS staging.stg_order_payments;
CREATE TABLE staging.stg_order_payments (
    order_id              TEXT,
    payment_sequential    TEXT,
    payment_type          TEXT,
    payment_installments  TEXT,
    payment_value         TEXT
);

-- ----- Order Reviews -----
DROP TABLE IF EXISTS staging.stg_order_reviews;
CREATE TABLE staging.stg_order_reviews (
    review_id               TEXT,
    order_id                TEXT,
    review_score            TEXT,
    review_comment_title    TEXT,
    review_comment_message  TEXT,
    review_creation_date    TEXT,
    review_answer_timestamp TEXT
);

-- ----- Orders -----
DROP TABLE IF EXISTS staging.stg_orders;
CREATE TABLE staging.stg_orders (
    order_id                      TEXT,
    customer_id                   TEXT,
    order_status                  TEXT,
    order_purchase_timestamp      TEXT,
    order_approved_at             TEXT,
    order_delivered_carrier_date  TEXT,
    order_delivered_customer_date TEXT,
    order_estimated_delivery_date TEXT
);

-- ----- Products -----
DROP TABLE IF EXISTS staging.stg_products;
CREATE TABLE staging.stg_products (
    product_id                  TEXT,
    product_category_name       TEXT,
    product_name_lenght         TEXT,
    product_description_lenght  TEXT,
    product_photos_qty          TEXT,
    product_weight_g            TEXT,
    product_length_cm           TEXT,
    product_height_cm           TEXT,
    product_width_cm            TEXT
);

-- ----- Sellers -----
DROP TABLE IF EXISTS staging.stg_sellers;
CREATE TABLE staging.stg_sellers (
    seller_id                TEXT,
    seller_zip_code_prefix   TEXT,
    seller_city              TEXT,
    seller_state             TEXT
);

-- ----- Product Category Translation -----
DROP TABLE IF EXISTS staging.stg_product_category_translation;
CREATE TABLE staging.stg_product_category_translation (
    product_category_name          TEXT,
    product_category_name_english  TEXT
);
