# ProcessIQ — Data Dictionary

Complete column-level documentation for every table in the `analytics` schema.

---

## customers

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `customer_id` | VARCHAR(32) | NO | **PK.** Order-level customer identifier. Unique per order. |
| `customer_unique_id` | VARCHAR(32) | NO | Persistent customer identifier across orders. Use this for customer-level aggregation. |
| `customer_zip_code_prefix` | VARCHAR(5) | NO | First 5 digits of the customer's ZIP code. Links to geolocation. |
| `customer_city` | VARCHAR(100) | NO | Customer city name (lowercase, Portuguese). |
| `customer_state` | CHAR(2) | NO | Two-letter Brazilian state abbreviation (e.g., SP, RJ, MG). |

---

## sellers

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `seller_id` | VARCHAR(32) | NO | **PK.** Unique seller identifier. |
| `seller_zip_code_prefix` | VARCHAR(5) | NO | First 5 digits of the seller's ZIP code. |
| `seller_city` | VARCHAR(100) | NO | Seller city name (lowercase, Portuguese). |
| `seller_state` | CHAR(2) | NO | Two-letter Brazilian state abbreviation. |

---

## geolocation

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `geolocation_id` | SERIAL | NO | **PK.** Auto-generated surrogate key. |
| `geolocation_zip_code_prefix` | VARCHAR(5) | NO | ZIP code prefix. Multiple rows per ZIP may exist. |
| `geolocation_lat` | NUMERIC(9,6) | NO | Latitude of the ZIP code centroid. Range: -34.0 to 6.0. |
| `geolocation_lng` | NUMERIC(9,6) | NO | Longitude of the ZIP code centroid. Range: -74.0 to -35.0. |
| `geolocation_city` | VARCHAR(100) | NO | City name (lowercase, Portuguese). |
| `geolocation_state` | CHAR(2) | NO | Two-letter state abbreviation. |

---

## product_category_translation

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `product_category_name` | VARCHAR(100) | NO | **PK.** Portuguese category name (original). |
| `product_category_name_english` | VARCHAR(100) | NO | English translation of the category name. |

---

## products

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `product_id` | VARCHAR(32) | NO | **PK.** Unique product identifier. |
| `product_category_name` | VARCHAR(100) | YES | **FK → product_category_translation.** Portuguese category name. NULL for uncategorized products. |
| `product_name_length` | INT | YES | Character count of the product listing title. |
| `product_description_length` | INT | YES | Character count of the product description. |
| `product_photos_qty` | INT | YES | Number of product photos in the listing. |
| `product_weight_g` | INT | YES | Product weight in grams. Used for freight estimation. |
| `product_length_cm` | INT | YES | Product length in centimeters. |
| `product_height_cm` | INT | YES | Product height in centimeters. |
| `product_width_cm` | INT | YES | Product width in centimeters. |

---

## orders

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `order_id` | VARCHAR(32) | NO | **PK.** Unique order identifier. |
| `customer_id` | VARCHAR(32) | NO | **FK → customers.** The customer who placed this order. |
| `order_status` | VARCHAR(20) | NO | Current status. Values: `created`, `approved`, `invoiced`, `processing`, `shipped`, `delivered`, `unavailable`, `canceled`. |
| `order_purchase_timestamp` | TIMESTAMP | NO | When the customer placed the order. |
| `order_approved_at` | TIMESTAMP | YES | When payment was approved. NULL if not yet approved. |
| `order_delivered_carrier_date` | TIMESTAMP | YES | When the seller handed the package to the carrier. |
| `order_delivered_customer_date` | TIMESTAMP | YES | When the customer received the package. |
| `order_estimated_delivery_date` | TIMESTAMP | YES | Estimated delivery date shown to the customer at purchase time. |

**Order lifecycle**: `created` → `approved` → `invoiced` → `processing` → `shipped` → `delivered`

---

## order_items

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `order_id` | VARCHAR(32) | NO | **PK (composite), FK → orders.** Parent order. |
| `order_item_id` | INT | NO | **PK (composite).** Sequential item number within the order (1-based). |
| `product_id` | VARCHAR(32) | NO | **FK → products.** The product purchased. |
| `seller_id` | VARCHAR(32) | NO | **FK → sellers.** The seller fulfilling this item. |
| `shipping_limit_date` | TIMESTAMP | NO | Deadline for the seller to hand the item to the carrier. |
| `price` | NUMERIC(10,2) | NO | Item price in BRL. CHECK: ≥ 0. |
| `freight_value` | NUMERIC(10,2) | NO | Shipping cost for this item in BRL. CHECK: ≥ 0. |

---

## order_payments

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `order_id` | VARCHAR(32) | NO | **PK (composite), FK → orders.** Parent order. |
| `payment_sequential` | INT | NO | **PK (composite).** Sequence number when an order uses multiple payment methods. |
| `payment_type` | VARCHAR(20) | NO | Payment method: `credit_card`, `boleto`, `voucher`, `debit_card`, `not_defined`. |
| `payment_installments` | INT | NO | Number of installments (1 = full payment). CHECK: ≥ 0. |
| `payment_value` | NUMERIC(10,2) | NO | Payment amount in BRL. CHECK: ≥ 0. |

---

## order_reviews

| Column | Type | Nullable | Description |
|--------|------|----------|-------------|
| `review_id` | VARCHAR(32) | NO | **PK (composite).** Unique review identifier. |
| `order_id` | VARCHAR(32) | NO | **PK (composite), FK → orders.** The reviewed order. |
| `review_score` | INT | NO | Customer rating from 1 (worst) to 5 (best). CHECK: 1–5. |
| `review_comment_title` | TEXT | YES | Optional review title. Empty string if not provided. |
| `review_comment_message` | TEXT | YES | Optional review body text. Empty string if not provided. |
| `review_creation_date` | TIMESTAMP | NO | When the customer submitted the review. |
| `review_answer_timestamp` | TIMESTAMP | YES | When the review was answered / acknowledged. |
