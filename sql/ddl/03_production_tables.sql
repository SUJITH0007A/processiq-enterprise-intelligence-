-- ============================================================
-- ProcessIQ — Production Tables (analytics schema)
-- ============================================================
-- Fully typed, normalised tables with:
--   • Primary keys
--   • Foreign keys (where referential integrity is meaningful)
--   • CHECK constraints
--   • NOT NULL on mandatory columns
--   • Column comments for data dictionary generation
--
-- Tables are listed in FK-safe creation order so this script
-- can be run top-to-bottom without dependency errors.
-- ============================================================

SET search_path TO analytics;

-- ============================================================
-- 1. customers
-- ============================================================
DROP TABLE IF EXISTS analytics.order_reviews CASCADE;
DROP TABLE IF EXISTS analytics.order_payments CASCADE;
DROP TABLE IF EXISTS analytics.order_items CASCADE;
DROP TABLE IF EXISTS analytics.orders CASCADE;
DROP TABLE IF EXISTS analytics.products CASCADE;
DROP TABLE IF EXISTS analytics.product_category_translation CASCADE;
DROP TABLE IF EXISTS analytics.geolocation CASCADE;
DROP TABLE IF EXISTS analytics.sellers CASCADE;
DROP TABLE IF EXISTS analytics.customers CASCADE;

CREATE TABLE analytics.customers (
    customer_id              VARCHAR(32)  PRIMARY KEY,
    customer_unique_id       VARCHAR(32)  NOT NULL,
    customer_zip_code_prefix VARCHAR(5)   NOT NULL,
    customer_city            VARCHAR(100) NOT NULL,
    customer_state           CHAR(2)      NOT NULL
);

COMMENT ON TABLE  analytics.customers IS 'Unique per order — one customer_id may map to multiple orders but represents the same person via customer_unique_id.';
COMMENT ON COLUMN analytics.customers.customer_id IS 'Order-level customer identifier (PK).';
COMMENT ON COLUMN analytics.customers.customer_unique_id IS 'Persistent customer identifier across orders.';
COMMENT ON COLUMN analytics.customers.customer_zip_code_prefix IS 'First 5 digits of the customer ZIP code.';
COMMENT ON COLUMN analytics.customers.customer_city IS 'City name (lowercase, Portuguese).';
COMMENT ON COLUMN analytics.customers.customer_state IS 'Two-letter Brazilian state code.';


-- ============================================================
-- 2. sellers
-- ============================================================
CREATE TABLE analytics.sellers (
    seller_id              VARCHAR(32)  PRIMARY KEY,
    seller_zip_code_prefix VARCHAR(5)   NOT NULL,
    seller_city            VARCHAR(100) NOT NULL,
    seller_state           CHAR(2)      NOT NULL
);

COMMENT ON TABLE  analytics.sellers IS 'Marketplace sellers fulfilling orders.';
COMMENT ON COLUMN analytics.sellers.seller_id IS 'Unique seller identifier.';
COMMENT ON COLUMN analytics.sellers.seller_zip_code_prefix IS 'First 5 digits of the seller ZIP code.';


-- ============================================================
-- 3. geolocation
-- ============================================================
CREATE TABLE analytics.geolocation (
    geolocation_id              SERIAL       PRIMARY KEY,
    geolocation_zip_code_prefix VARCHAR(5)   NOT NULL,
    geolocation_lat             NUMERIC(9,6) NOT NULL,
    geolocation_lng             NUMERIC(9,6) NOT NULL,
    geolocation_city            VARCHAR(100) NOT NULL,
    geolocation_state           CHAR(2)      NOT NULL
);

COMMENT ON TABLE  analytics.geolocation IS 'Brazilian ZIP code centroids. Multiple rows per ZIP (one per data source record).';
COMMENT ON COLUMN analytics.geolocation.geolocation_lat IS 'Latitude of the ZIP code centroid.';
COMMENT ON COLUMN analytics.geolocation.geolocation_lng IS 'Longitude of the ZIP code centroid.';


-- ============================================================
-- 4. product_category_translation
-- ============================================================
CREATE TABLE analytics.product_category_translation (
    product_category_name         VARCHAR(100) PRIMARY KEY,
    product_category_name_english VARCHAR(100) NOT NULL
);

COMMENT ON TABLE analytics.product_category_translation IS 'Maps Portuguese product category names to English equivalents.';


-- ============================================================
-- 5. products
-- ============================================================
CREATE TABLE analytics.products (
    product_id                 VARCHAR(32)  PRIMARY KEY,
    product_category_name      VARCHAR(100),
    product_name_length        INT,
    product_description_length INT,
    product_photos_qty         INT,
    product_weight_g           INT,
    product_length_cm          INT,
    product_height_cm          INT,
    product_width_cm           INT,

    CONSTRAINT fk_products_category
        FOREIGN KEY (product_category_name)
        REFERENCES analytics.product_category_translation (product_category_name)
        ON DELETE SET NULL
);

COMMENT ON TABLE  analytics.products IS 'Product catalog with physical dimensions and category linkage.';
COMMENT ON COLUMN analytics.products.product_name_length IS 'Character count of the product title.';
COMMENT ON COLUMN analytics.products.product_weight_g IS 'Product weight in grams.';


-- ============================================================
-- 6. orders
-- ============================================================
CREATE TABLE analytics.orders (
    order_id                      VARCHAR(32) PRIMARY KEY,
    customer_id                   VARCHAR(32) NOT NULL,
    order_status                  VARCHAR(20) NOT NULL,
    order_purchase_timestamp      TIMESTAMP   NOT NULL,
    order_approved_at             TIMESTAMP,
    order_delivered_carrier_date  TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP,

    CONSTRAINT fk_orders_customer
        FOREIGN KEY (customer_id)
        REFERENCES analytics.customers (customer_id),

    CONSTRAINT chk_order_status
        CHECK (order_status IN (
            'created', 'approved', 'invoiced', 'processing',
            'shipped', 'delivered', 'unavailable', 'canceled'
        ))
);

COMMENT ON TABLE  analytics.orders IS 'Core order header with lifecycle timestamps.';
COMMENT ON COLUMN analytics.orders.order_status IS 'Current order status: created → approved → invoiced → processing → shipped → delivered.';
COMMENT ON COLUMN analytics.orders.order_purchase_timestamp IS 'Timestamp when the customer placed the order.';
COMMENT ON COLUMN analytics.orders.order_approved_at IS 'Timestamp when payment was approved.';
COMMENT ON COLUMN analytics.orders.order_delivered_carrier_date IS 'Timestamp when the seller handed the order to the carrier.';
COMMENT ON COLUMN analytics.orders.order_delivered_customer_date IS 'Timestamp when the customer received the order.';
COMMENT ON COLUMN analytics.orders.order_estimated_delivery_date IS 'Estimated delivery date shown to the customer at purchase.';


-- ============================================================
-- 7. order_items
-- ============================================================
CREATE TABLE analytics.order_items (
    order_id            VARCHAR(32) NOT NULL,
    order_item_id       INT         NOT NULL,
    product_id          VARCHAR(32) NOT NULL,
    seller_id           VARCHAR(32) NOT NULL,
    shipping_limit_date TIMESTAMP   NOT NULL,
    price               NUMERIC(10,2) NOT NULL,
    freight_value       NUMERIC(10,2) NOT NULL,

    CONSTRAINT pk_order_items
        PRIMARY KEY (order_id, order_item_id),

    CONSTRAINT fk_oi_order
        FOREIGN KEY (order_id)
        REFERENCES analytics.orders (order_id),

    CONSTRAINT fk_oi_product
        FOREIGN KEY (product_id)
        REFERENCES analytics.products (product_id),

    CONSTRAINT fk_oi_seller
        FOREIGN KEY (seller_id)
        REFERENCES analytics.sellers (seller_id),

    CONSTRAINT chk_price_positive
        CHECK (price >= 0),

    CONSTRAINT chk_freight_positive
        CHECK (freight_value >= 0)
);

COMMENT ON TABLE  analytics.order_items IS 'Line items within an order. Composite PK (order_id, order_item_id).';
COMMENT ON COLUMN analytics.order_items.order_item_id IS 'Sequential item number within the order (1-based).';
COMMENT ON COLUMN analytics.order_items.shipping_limit_date IS 'Seller must hand the item to the carrier by this date.';


-- ============================================================
-- 8. order_payments
-- ============================================================
CREATE TABLE analytics.order_payments (
    order_id             VARCHAR(32)   NOT NULL,
    payment_sequential   INT           NOT NULL,
    payment_type         VARCHAR(20)   NOT NULL,
    payment_installments INT           NOT NULL,
    payment_value        NUMERIC(10,2) NOT NULL,

    CONSTRAINT pk_order_payments
        PRIMARY KEY (order_id, payment_sequential),

    CONSTRAINT fk_op_order
        FOREIGN KEY (order_id)
        REFERENCES analytics.orders (order_id),

    CONSTRAINT chk_payment_type
        CHECK (payment_type IN (
            'credit_card', 'boleto', 'voucher', 'debit_card', 'not_defined'
        )),

    CONSTRAINT chk_installments_positive
        CHECK (payment_installments >= 0),

    CONSTRAINT chk_payment_value_positive
        CHECK (payment_value >= 0)
);

COMMENT ON TABLE  analytics.order_payments IS 'Payment transactions — an order can have multiple payment methods.';
COMMENT ON COLUMN analytics.order_payments.payment_sequential IS 'Sequence number when an order uses multiple payment methods.';
COMMENT ON COLUMN analytics.order_payments.payment_type IS 'Payment method: credit_card, boleto, voucher, debit_card.';


-- ============================================================
-- 9. order_reviews
-- ============================================================
CREATE TABLE analytics.order_reviews (
    review_id               VARCHAR(32) NOT NULL,
    order_id                VARCHAR(32) NOT NULL,
    review_score            INT         NOT NULL,
    review_comment_title    TEXT,
    review_comment_message  TEXT,
    review_creation_date    TIMESTAMP   NOT NULL,
    review_answer_timestamp TIMESTAMP,

    CONSTRAINT pk_order_reviews
        PRIMARY KEY (review_id, order_id),

    CONSTRAINT fk_or_order
        FOREIGN KEY (order_id)
        REFERENCES analytics.orders (order_id),

    CONSTRAINT chk_review_score
        CHECK (review_score BETWEEN 1 AND 5)
);

COMMENT ON TABLE  analytics.order_reviews IS 'Customer satisfaction reviews submitted after delivery.';
COMMENT ON COLUMN analytics.order_reviews.review_score IS 'Rating from 1 (worst) to 5 (best).';

RESET search_path;
