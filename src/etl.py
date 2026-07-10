"""
ETL orchestrator — the core data pipeline.

Coordinates the full Extract → Transform → Load workflow:

  1. **Extract**: Read CSV files from data/raw/ into staging tables.
  2. **Transform**: Pull staging data into pandas, clean and validate.
  3. **Load**: Insert cleaned DataFrames into analytics production tables.

Each stage is independently callable so the pipeline can be restarted
from any point after a failure.
"""

from pathlib import Path

import pandas as pd
from sqlalchemy import text

from typing import Dict

from src.config import settings, CSV_TABLE_MAP, PRODUCTION_TABLES_LOAD_ORDER
from src.database import DatabaseManager
from src.cleaning import CLEANING_REGISTRY
from src.validation import VALIDATION_REGISTRY, ValidationReport
from src.logger import get_logger
from src.utils import timer, file_exists, count_csv_rows

logger = get_logger(__name__)


# Mapping from production table name to the staging table it sources from
_PROD_TO_STAGING: Dict[str, str] = {
    "customers": "staging.stg_customers",
    "sellers": "staging.stg_sellers",
    "geolocation": "staging.stg_geolocation",
    "product_category_translation": "staging.stg_product_category_translation",
    "products": "staging.stg_products",
    "orders": "staging.stg_orders",
    "order_items": "staging.stg_order_items",
    "order_payments": "staging.stg_order_payments",
    "order_reviews": "staging.stg_order_reviews",
}


class ETLPipeline:
    """
    Full ETL pipeline for the Olist dataset.

    Usage::

        db = DatabaseManager()
        pipeline = ETLPipeline(db)
        pipeline.run()       # full pipeline
        pipeline.extract()   # only CSV → staging
        pipeline.transform_and_load()  # staging → analytics
    """

    def __init__(self, db: DatabaseManager) -> None:
        self.db = db
        self.report = ValidationReport()
        self._loaded: Dict[str, pd.DataFrame] = {}

    # ============================================================
    # Extract: CSV → staging tables
    # ============================================================
    @timer
    def extract(self) -> None:
        """Load all CSV files from data/raw/ into staging tables."""
        raw_dir = settings.paths.raw_data
        logger.info("Starting extraction from %s", raw_dir)

        self.db.truncate_staging()

        loaded_count = 0
        for csv_name, staging_table in CSV_TABLE_MAP.items():
            csv_path = raw_dir / csv_name
            if not file_exists(csv_path):
                logger.warning("Skipping missing CSV: %s", csv_name)
                continue

            row_count = count_csv_rows(csv_path)
            logger.info("Loading %s (%s rows) → %s", csv_name, f"{row_count:,}", staging_table)

            self._load_csv_to_staging(csv_path, staging_table)
            loaded_count += 1

        logger.info("Extraction complete: %d/%d CSV files loaded", loaded_count, len(CSV_TABLE_MAP))

    def _load_csv_to_staging(self, csv_path: Path, staging_table: str) -> None:
        """Read a CSV into pandas and bulk-insert into the staging table."""
        schema, table = staging_table.split(".")
        df = pd.read_csv(csv_path, dtype=str, keep_default_na=False)
        df = df.replace({"": None})

        with self.db.engine.connect() as conn:
            with conn.begin():
                df.to_sql(
                    name=table,
                    schema=schema,
                    con=conn,
                    if_exists="append",
                    index=False,
                    method="multi",
                    chunksize=settings.app.batch_size,
                )

        actual = self.db.table_row_count(schema, table)
        logger.info("Staged %s rows into %s", f"{actual:,}", staging_table)

    # ============================================================
    # Transform & Load: staging → clean → validate → analytics
    # ============================================================
    @timer
    def transform_and_load(self) -> None:
        """Clean, validate, and load all tables into the analytics schema."""
        logger.info("Starting transform and load phase")

        self.db.truncate_production()
        self._loaded.clear()
        self.report = ValidationReport()

        for table_name in PRODUCTION_TABLES_LOAD_ORDER:
            self._process_table(table_name)

        logger.info(self.report.summary())
        if self.report.has_errors:
            logger.error(
                "Pipeline completed with %d validation errors — review logs",
                self.report.error_count,
            )
        else:
            logger.info("All tables loaded successfully into analytics schema")

    def _process_table(self, table_name: str) -> None:
        """Extract from staging → clean → validate → insert into analytics."""
        staging_table = _PROD_TO_STAGING[table_name]
        logger.info("Processing: %s (source: %s)", table_name, staging_table)

        # Read from staging
        df = self._read_staging(staging_table)
        if df.empty:
            logger.warning("No data in %s — skipping", staging_table)
            return

        # Clean
        clean_fn = CLEANING_REGISTRY[table_name]
        df = clean_fn(df)

        # Validate
        validate_fn = VALIDATION_REGISTRY[table_name]
        validate_fn(df, report=self.report, loaded=self._loaded)

        # Load into analytics (even if warnings, stop only on errors)
        if not self.report.has_errors:
            self._insert_to_production(table_name, df)
            self._loaded[table_name] = df
        else:
            logger.error("Halting load for %s due to validation errors", table_name)

    def _read_staging(self, staging_table: str) -> pd.DataFrame:
        """Pull all rows from a staging table into a DataFrame."""
        query = f"SELECT * FROM {staging_table}"
        with self.db.engine.connect() as conn:
            df = pd.read_sql(query, conn)
        logger.info("Read %s rows from %s", f"{len(df):,}", staging_table)
        return df

    def _insert_to_production(self, table_name: str, df: pd.DataFrame) -> None:
        """Bulk-insert a cleaned DataFrame into the analytics schema."""
        # For geolocation, drop the surrogate key — the SERIAL column auto-generates
        if table_name == "geolocation" and "geolocation_id" in df.columns:
            df = df.drop(columns=["geolocation_id"])

        with self.db.engine.connect() as conn:
            with conn.begin():
                df.to_sql(
                    name=table_name,
                    schema="analytics",
                    con=conn,
                    if_exists="append",
                    index=False,
                    method="multi",
                    chunksize=settings.app.batch_size,
                )

        row_count = self.db.table_row_count("analytics", table_name)
        logger.info("Loaded %s rows into analytics.%s", f"{row_count:,}", table_name)

    # ============================================================
    # Full pipeline
    # ============================================================
    @timer
    def run(self) -> None:
        """Execute the complete ETL pipeline: extract → transform → load → refresh."""
        logger.info("=" * 60)
        logger.info("ProcessIQ ETL Pipeline — Starting full run")
        logger.info("=" * 60)

        self.extract()
        self.transform_and_load()

        logger.info("Refreshing materialized views")
        self.db.refresh_materialized_views()

        logger.info("=" * 60)
        logger.info("ProcessIQ ETL Pipeline — Complete")
        logger.info("=" * 60)
