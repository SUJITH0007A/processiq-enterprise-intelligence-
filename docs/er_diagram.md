# ProcessIQ — Entity-Relationship Diagram

## Production Schema (analytics)

```mermaid
erDiagram
    customers {
        varchar(32) customer_id PK
        varchar(32) customer_unique_id
        varchar(5) customer_zip_code_prefix
        varchar(100) customer_city
        char(2) customer_state
    }

    sellers {
        varchar(32) seller_id PK
        varchar(5) seller_zip_code_prefix
        varchar(100) seller_city
        char(2) seller_state
    }

    geolocation {
        serial geolocation_id PK
        varchar(5) geolocation_zip_code_prefix
        numeric geolocation_lat
        numeric geolocation_lng
        varchar(100) geolocation_city
        char(2) geolocation_state
    }

    product_category_translation {
        varchar(100) product_category_name PK
        varchar(100) product_category_name_english
    }

    products {
        varchar(32) product_id PK
        varchar(100) product_category_name FK
        int product_name_length
        int product_description_length
        int product_photos_qty
        int product_weight_g
        int product_length_cm
        int product_height_cm
        int product_width_cm
    }

    orders {
        varchar(32) order_id PK
        varchar(32) customer_id FK
        varchar(20) order_status
        timestamp order_purchase_timestamp
        timestamp order_approved_at
        timestamp order_delivered_carrier_date
        timestamp order_delivered_customer_date
        timestamp order_estimated_delivery_date
    }

    order_items {
        varchar(32) order_id PK_FK
        int order_item_id PK
        varchar(32) product_id FK
        varchar(32) seller_id FK
        timestamp shipping_limit_date
        numeric price
        numeric freight_value
    }

    order_payments {
        varchar(32) order_id PK_FK
        int payment_sequential PK
        varchar(20) payment_type
        int payment_installments
        numeric payment_value
    }

    order_reviews {
        varchar(32) review_id PK
        varchar(32) order_id PK_FK
        int review_score
        text review_comment_title
        text review_comment_message
        timestamp review_creation_date
        timestamp review_answer_timestamp
    }

    customers ||--o{ orders : "places"
    orders ||--o{ order_items : "contains"
    orders ||--o{ order_payments : "paid_via"
    orders ||--o{ order_reviews : "reviewed_in"
    products ||--o{ order_items : "sold_as"
    sellers ||--o{ order_items : "fulfilled_by"
    product_category_translation ||--o{ products : "categorizes"
```

---

## Relationship Summary

| Parent Table | Child Table | Relationship | FK Column |
|-------------|-------------|-------------|-----------|
| `customers` | `orders` | 1:N | `customer_id` |
| `orders` | `order_items` | 1:N | `order_id` |
| `orders` | `order_payments` | 1:N | `order_id` |
| `orders` | `order_reviews` | 1:N | `order_id` |
| `products` | `order_items` | 1:N | `product_id` |
| `sellers` | `order_items` | 1:N | `seller_id` |
| `product_category_translation` | `products` | 1:N | `product_category_name` |

---

## Key Observations

- **`customers`**: One `customer_id` per order; `customer_unique_id` identifies the person across orders.
- **`order_items`**: Composite PK `(order_id, order_item_id)` — an order can have multiple line items from different sellers.
- **`order_payments`**: Composite PK `(order_id, payment_sequential)` — an order can split payment across multiple methods.
- **`order_reviews`**: Composite PK `(review_id, order_id)` — allows for deduplication.
- **`geolocation`**: No direct FK to other tables; joined via `zip_code_prefix` for geographical analysis.
