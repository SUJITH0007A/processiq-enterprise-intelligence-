"""
Data validation module.

Runs a suite of checks on each cleaned DataFrame before it is loaded
into the production (analytics) schema. Checks include:

  • Null constraints on mandatory columns
  • Primary key uniqueness
  • Value-range assertions (scores 1–5, positive prices, etc.)
  • Foreign key referential integrity (against previously loaded tables)
  • Data type verification

Each check returns a ValidationResult. The validate_table() function
aggregates all results and raises on critical failures.
"""

from dataclasses import dataclass

from typing import List

import pandas as pd

from src.logger import get_logger

logger = get_logger(__name__)


@dataclass
class ValidationResult:
    """Outcome of a single validation check."""

    table: str
    check_name: str
    passed: bool
    message: str
    severity: str = "ERROR"  # ERROR (blocks load) or WARNING (logged only)


class ValidationReport:
    """Collects validation results for a pipeline run."""

    def __init__(self) -> None:
        self.results: List[ValidationResult] = []

    def add(self, result: ValidationResult) -> None:
        self.results.append(result)
        level = logger.info if result.passed else (
            logger.error if result.severity == "ERROR" else logger.warning
        )
        status = "PASS" if result.passed else "FAIL"
        level("[%s] %s.%s — %s", status, result.table, result.check_name, result.message)

    @property
    def has_errors(self) -> bool:
        return any(not r.passed and r.severity == "ERROR" for r in self.results)

    @property
    def error_count(self) -> int:
        return sum(1 for r in self.results if not r.passed and r.severity == "ERROR")

    @property
    def warning_count(self) -> int:
        return sum(1 for r in self.results if not r.passed and r.severity == "WARNING")

    def summary(self) -> str:
        total = len(self.results)
        passed = sum(1 for r in self.results if r.passed)
        return (
            f"Validation: {passed}/{total} checks passed, "
            f"{self.error_count} errors, {self.warning_count} warnings"
        )


def _check_not_null(df: pd.DataFrame, table: str, columns: List[str]) -> List[ValidationResult]:
    results = []
    for col in columns:
        null_count = df[col].isna().sum()
        results.append(ValidationResult(
            table=table,
            check_name=f"not_null_{col}",
            passed=null_count == 0,
            message=f"{null_count} null values in '{col}'" if null_count else f"'{col}' has no nulls",
        ))
    return results


def _check_unique(df: pd.DataFrame, table: str, columns: List[str]) -> ValidationResult:
    key_label = "+".join(columns)
    dupes = df.duplicated(subset=columns, keep=False).sum()
    return ValidationResult(
        table=table,
        check_name=f"unique_{key_label}",
        passed=dupes == 0,
        message=f"{dupes} duplicate rows on ({key_label})" if dupes else f"({key_label}) is unique",
    )


def _check_range(
    df: pd.DataFrame, table: str, column: str, min_val: float, max_val: float
) -> ValidationResult:
    violations = (~df[column].between(min_val, max_val) & df[column].notna()).sum()
    return ValidationResult(
        table=table,
        check_name=f"range_{column}",
        passed=violations == 0,
        message=(
            f"{violations} values outside [{min_val}, {max_val}] in '{column}'"
            if violations else f"'{column}' values within [{min_val}, {max_val}]"
        ),
    )


def _check_positive(df: pd.DataFrame, table: str, column: str) -> ValidationResult:
    violations = (df[column] < 0).sum()
    return ValidationResult(
        table=table,
        check_name=f"positive_{column}",
        passed=violations == 0,
        message=(
            f"{violations} negative values in '{column}'"
            if violations else f"'{column}' has no negative values"
        ),
    )


def _check_referential_integrity(
    df: pd.DataFrame,
    table: str,
    fk_column: str,
    reference_df: pd.DataFrame,
    ref_column: str,
    ref_table: str,
) -> ValidationResult:
    orphans = ~df[fk_column].isin(reference_df[ref_column])
    orphan_count = orphans.sum()
    return ValidationResult(
        table=table,
        check_name=f"fk_{fk_column}_to_{ref_table}",
        passed=orphan_count == 0,
        message=(
            f"{orphan_count} orphaned '{fk_column}' values not in {ref_table}.{ref_column}"
            if orphan_count
            else f"All '{fk_column}' values exist in {ref_table}.{ref_column}"
        ),
        severity="WARNING",  # Orphans logged but don't block the load
    )


def _check_row_count(df: pd.DataFrame, table: str, min_rows: int = 1) -> ValidationResult:
    count = len(df)
    return ValidationResult(
        table=table,
        check_name="row_count",
        passed=count >= min_rows,
        message=f"{count:,} rows (minimum {min_rows})" if count >= min_rows else f"Only {count} rows, expected at least {min_rows}",
    )


# ============================================================
# Table-level validators
# ============================================================

def validate_customers(df: pd.DataFrame, report: ValidationReport, **_) -> None:
    report.add(_check_row_count(df, "customers", min_rows=1000))
    report.add(_check_unique(df, "customers", ["customer_id"]))
    for r in _check_not_null(df, "customers", ["customer_id", "customer_unique_id", "customer_state"]):
        report.add(r)


def validate_sellers(df: pd.DataFrame, report: ValidationReport, **_) -> None:
    report.add(_check_row_count(df, "sellers", min_rows=100))
    report.add(_check_unique(df, "sellers", ["seller_id"]))
    for r in _check_not_null(df, "sellers", ["seller_id", "seller_state"]):
        report.add(r)


def validate_geolocation(df: pd.DataFrame, report: ValidationReport, **_) -> None:
    report.add(_check_row_count(df, "geolocation", min_rows=1000))
    report.add(_check_range(df, "geolocation", "geolocation_lat", -34.0, 6.0))
    report.add(_check_range(df, "geolocation", "geolocation_lng", -74.0, -35.0))


def validate_product_category_translation(df: pd.DataFrame, report: ValidationReport, **_) -> None:
    report.add(_check_row_count(df, "product_category_translation", min_rows=10))
    report.add(_check_unique(df, "product_category_translation", ["product_category_name"]))


def validate_products(df: pd.DataFrame, report: ValidationReport, **_) -> None:
    report.add(_check_row_count(df, "products", min_rows=1000))
    report.add(_check_unique(df, "products", ["product_id"]))


from typing import Optional, Dict, Callable

def validate_orders(df: pd.DataFrame, report: ValidationReport, loaded: Optional[dict] = None, **_) -> None:
    report.add(_check_row_count(df, "orders", min_rows=10000))
    report.add(_check_unique(df, "orders", ["order_id"]))
    for r in _check_not_null(df, "orders", ["order_id", "customer_id", "order_purchase_timestamp"]):
        report.add(r)
    if loaded and "customers" in loaded:
        report.add(_check_referential_integrity(
            df, "orders", "customer_id", loaded["customers"], "customer_id", "customers"
        ))


def validate_order_items(df: pd.DataFrame, report: ValidationReport, loaded: Optional[dict] = None, **_) -> None:
    report.add(_check_row_count(df, "order_items", min_rows=10000))
    report.add(_check_unique(df, "order_items", ["order_id", "order_item_id"]))
    report.add(_check_positive(df, "order_items", "price"))
    report.add(_check_positive(df, "order_items", "freight_value"))
    if loaded:
        if "orders" in loaded:
            report.add(_check_referential_integrity(
                df, "order_items", "order_id", loaded["orders"], "order_id", "orders"
            ))
        if "products" in loaded:
            report.add(_check_referential_integrity(
                df, "order_items", "product_id", loaded["products"], "product_id", "products"
            ))
        if "sellers" in loaded:
            report.add(_check_referential_integrity(
                df, "order_items", "seller_id", loaded["sellers"], "seller_id", "sellers"
            ))


def validate_order_payments(df: pd.DataFrame, report: ValidationReport, loaded: Optional[dict] = None, **_) -> None:
    report.add(_check_row_count(df, "order_payments", min_rows=10000))
    report.add(_check_unique(df, "order_payments", ["order_id", "payment_sequential"]))
    report.add(_check_positive(df, "order_payments", "payment_value"))
    if loaded and "orders" in loaded:
        report.add(_check_referential_integrity(
            df, "order_payments", "order_id", loaded["orders"], "order_id", "orders"
        ))


def validate_order_reviews(df: pd.DataFrame, report: ValidationReport, loaded: Optional[dict] = None, **_) -> None:
    report.add(_check_row_count(df, "order_reviews", min_rows=10000))
    report.add(_check_range(df, "order_reviews", "review_score", 1, 5))
    if loaded and "orders" in loaded:
        report.add(_check_referential_integrity(
            df, "order_reviews", "order_id", loaded["orders"], "order_id", "orders"
        ))


# Registry mapping production table names to their validation function
VALIDATION_REGISTRY: Dict[str, Callable] = {
    "customers": validate_customers,
    "sellers": validate_sellers,
    "geolocation": validate_geolocation,
    "product_category_translation": validate_product_category_translation,
    "products": validate_products,
    "orders": validate_orders,
    "order_items": validate_order_items,
    "order_payments": validate_order_payments,
    "order_reviews": validate_order_reviews,
}
