"""
Data cleaning functions — one per Olist table.

Each function receives a raw pandas DataFrame (as loaded from staging)
and returns a cleaned DataFrame ready for insertion into the analytics
schema. Cleaning operations include:

  • Type casting (str → int, float, datetime)
  • Null handling (fill or drop depending on business rules)
  • String normalisation (strip, lowercase for cities)
  • Deduplication
  • Column renaming (fixes Olist typos like 'lenght' → 'length')
"""

import pandas as pd
import numpy as np

from src.logger import get_logger

logger = get_logger(__name__)


def _log_cleaning(table: str, before: int, after: int) -> None:
    dropped = before - after
    if dropped:
        logger.info(
            "Cleaned %s: %d → %d rows (%d dropped)",
            table, before, after, dropped,
        )
    else:
        logger.info("Cleaned %s: %d rows (no rows dropped)", table, after)


# ============================================================
# Customers
# ============================================================
def clean_customers(df: pd.DataFrame) -> pd.DataFrame:
    before = len(df)
    df = df.drop_duplicates(subset=["customer_id"])
    df = df.dropna(subset=["customer_id", "customer_unique_id"])

    df["customer_zip_code_prefix"] = (
        df["customer_zip_code_prefix"].astype(str).str.strip().str.zfill(5)
    )
    df["customer_city"] = df["customer_city"].str.strip().str.lower()
    df["customer_state"] = df["customer_state"].str.strip().str.upper()

    _log_cleaning("customers", before, len(df))
    return df


# ============================================================
# Sellers
# ============================================================
def clean_sellers(df: pd.DataFrame) -> pd.DataFrame:
    before = len(df)
    df = df.drop_duplicates(subset=["seller_id"])
    df = df.dropna(subset=["seller_id"])

    df["seller_zip_code_prefix"] = (
        df["seller_zip_code_prefix"].astype(str).str.strip().str.zfill(5)
    )
    df["seller_city"] = df["seller_city"].str.strip().str.lower()
    df["seller_state"] = df["seller_state"].str.strip().str.upper()

    _log_cleaning("sellers", before, len(df))
    return df


# ============================================================
# Geolocation
# ============================================================
def clean_geolocation(df: pd.DataFrame) -> pd.DataFrame:
    before = len(df)

    df["geolocation_zip_code_prefix"] = (
        df["geolocation_zip_code_prefix"].astype(str).str.strip().str.zfill(5)
    )
    df["geolocation_lat"] = pd.to_numeric(df["geolocation_lat"], errors="coerce")
    df["geolocation_lng"] = pd.to_numeric(df["geolocation_lng"], errors="coerce")

    # Drop rows with invalid coordinates
    df = df.dropna(subset=["geolocation_lat", "geolocation_lng"])

    # Filter out obviously wrong coordinates (outside Brazil bounding box)
    df = df[
        (df["geolocation_lat"].between(-34.0, 6.0))
        & (df["geolocation_lng"].between(-74.0, -35.0))
    ]

    df["geolocation_city"] = df["geolocation_city"].str.strip().str.lower()
    df["geolocation_state"] = df["geolocation_state"].str.strip().str.upper()

    # Deduplicate on zip+lat+lng to reduce bulk
    df = df.drop_duplicates(
        subset=["geolocation_zip_code_prefix", "geolocation_lat", "geolocation_lng"]
    )

    _log_cleaning("geolocation", before, len(df))
    return df


# ============================================================
# Product Category Translation
# ============================================================
def clean_product_category_translation(df: pd.DataFrame) -> pd.DataFrame:
    before = len(df)
    df = df.dropna(subset=["product_category_name"])
    df = df.drop_duplicates(subset=["product_category_name"])

    df["product_category_name"] = df["product_category_name"].str.strip()
    df["product_category_name_english"] = (
        df["product_category_name_english"].str.strip()
    )

    _log_cleaning("product_category_translation", before, len(df))
    return df


# ============================================================
# Products
# ============================================================
def clean_products(df: pd.DataFrame) -> pd.DataFrame:
    before = len(df)
    df = df.drop_duplicates(subset=["product_id"])
    df = df.dropna(subset=["product_id"])

    # Fix the Olist typo: 'lenght' → 'length'
    rename_map = {
        "product_name_lenght": "product_name_length",
        "product_description_lenght": "product_description_length",
    }
    df = df.rename(columns=rename_map)

    int_cols = [
        "product_name_length",
        "product_description_length",
        "product_photos_qty",
        "product_weight_g",
        "product_length_cm",
        "product_height_cm",
        "product_width_cm",
    ]
    for col in int_cols:
        df[col] = pd.to_numeric(df[col], errors="coerce")
        df[col] = df[col].where(df[col] >= 0)  # negative dimensions are invalid

    df["product_category_name"] = df["product_category_name"].str.strip()

    _log_cleaning("products", before, len(df))
    return df


# ============================================================
# Orders
# ============================================================
def clean_orders(df: pd.DataFrame) -> pd.DataFrame:
    before = len(df)
    df = df.drop_duplicates(subset=["order_id"])
    df = df.dropna(subset=["order_id", "customer_id", "order_purchase_timestamp"])

    # Parse timestamps
    ts_cols = [
        "order_purchase_timestamp",
        "order_approved_at",
        "order_delivered_carrier_date",
        "order_delivered_customer_date",
        "order_estimated_delivery_date",
    ]
    for col in ts_cols:
        df[col] = pd.to_datetime(df[col], errors="coerce")

    # Normalise status values
    df["order_status"] = df["order_status"].str.strip().str.lower()

    _log_cleaning("orders", before, len(df))
    return df


# ============================================================
# Order Items
# ============================================================
def clean_order_items(df: pd.DataFrame) -> pd.DataFrame:
    before = len(df)
    df = df.dropna(subset=["order_id", "product_id", "seller_id"])

    df["order_item_id"] = pd.to_numeric(df["order_item_id"], errors="coerce").astype(int)
    df["price"] = pd.to_numeric(df["price"], errors="coerce")
    df["freight_value"] = pd.to_numeric(df["freight_value"], errors="coerce")
    df["shipping_limit_date"] = pd.to_datetime(
        df["shipping_limit_date"], errors="coerce"
    )

    # Drop rows with negative prices
    df = df[df["price"] >= 0]
    df["freight_value"] = df["freight_value"].fillna(0).clip(lower=0)

    df = df.drop_duplicates(subset=["order_id", "order_item_id"])

    _log_cleaning("order_items", before, len(df))
    return df


# ============================================================
# Order Payments
# ============================================================
def clean_order_payments(df: pd.DataFrame) -> pd.DataFrame:
    before = len(df)
    df = df.dropna(subset=["order_id"])

    df["payment_sequential"] = pd.to_numeric(
        df["payment_sequential"], errors="coerce"
    ).astype(int)
    df["payment_installments"] = pd.to_numeric(
        df["payment_installments"], errors="coerce"
    ).fillna(0).astype(int)
    df["payment_value"] = pd.to_numeric(df["payment_value"], errors="coerce").fillna(0)

    df["payment_type"] = df["payment_type"].str.strip().str.lower()
    # Standardise undocumented types
    valid_types = {"credit_card", "boleto", "voucher", "debit_card", "not_defined"}
    df.loc[~df["payment_type"].isin(valid_types), "payment_type"] = "not_defined"

    df = df[df["payment_value"] >= 0]
    df = df.drop_duplicates(subset=["order_id", "payment_sequential"])

    _log_cleaning("order_payments", before, len(df))
    return df


# ============================================================
# Order Reviews
# ============================================================
def clean_order_reviews(df: pd.DataFrame) -> pd.DataFrame:
    before = len(df)
    df = df.dropna(subset=["review_id", "order_id", "review_score"])

    df["review_score"] = pd.to_numeric(df["review_score"], errors="coerce")
    df = df[df["review_score"].between(1, 5)]
    df["review_score"] = df["review_score"].astype(int)

    df["review_creation_date"] = pd.to_datetime(
        df["review_creation_date"], errors="coerce"
    )
    df["review_answer_timestamp"] = pd.to_datetime(
        df["review_answer_timestamp"], errors="coerce"
    )

    # Fill null comment fields with empty string (they're optional)
    df["review_comment_title"] = df["review_comment_title"].fillna("")
    df["review_comment_message"] = df["review_comment_message"].fillna("")

    df = df.drop_duplicates(subset=["review_id", "order_id"])

    _log_cleaning("order_reviews", before, len(df))
    return df


from typing import Dict, Callable

# Registry mapping production table names to their cleaning function
CLEANING_REGISTRY: Dict[str, Callable] = {
    "customers": clean_customers,
    "sellers": clean_sellers,
    "geolocation": clean_geolocation,
    "product_category_translation": clean_product_category_translation,
    "products": clean_products,
    "orders": clean_orders,
    "order_items": clean_order_items,
    "order_payments": clean_order_payments,
    "order_reviews": clean_order_reviews,
}
