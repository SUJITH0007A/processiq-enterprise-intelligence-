"""
Centralised application configuration.

Loads settings from environment variables (via .env file) and provides
typed access to database connection parameters, file paths, and
application constants. Every other module imports from here rather
than reading os.environ directly.
"""

import os
from pathlib import Path
from typing import Dict, List
from dataclasses import dataclass, field
from dotenv import load_dotenv


# Resolve project root as two levels up from this file (src/config.py → project root)
PROJECT_ROOT = Path(__file__).resolve().parent.parent

# Load .env from project root if it exists
load_dotenv(PROJECT_ROOT / ".env")


@dataclass(frozen=True)
class DatabaseSettings:
    """PostgreSQL connection parameters."""

    host: str = field(default_factory=lambda: os.getenv("POSTGRES_HOST", "localhost"))
    port: int = field(default_factory=lambda: int(os.getenv("POSTGRES_PORT", "5432")))
    database: str = field(default_factory=lambda: os.getenv("POSTGRES_DB", "processiq"))
    user: str = field(default_factory=lambda: os.getenv("POSTGRES_USER", "postgres"))
    password: str = field(default_factory=lambda: os.getenv("POSTGRES_PASSWORD", ""))
    url_override: Optional[str] = field(default_factory=lambda: os.getenv("DATABASE_URL", None))

    @property
    def connection_url(self) -> str:
        """SQLAlchemy-compatible PostgreSQL connection string."""
        if self.url_override:
            # SQLAlchemy expects postgresql:// or postgresql+psycopg2://
            url = self.url_override
            if url.startswith("postgres://"):
                url = url.replace("postgres://", "postgresql+psycopg2://", 1)
            elif url.startswith("postgresql://"):
                url = url.replace("postgresql://", "postgresql+psycopg2://", 1)
            return url
        return (
            f"postgresql+psycopg2://{self.user}:{self.password}"
            f"@{self.host}:{self.port}/{self.database}"
        )

    @property
    def dsn(self) -> str:
        """psycopg2-compatible DSN for raw connections."""
        if self.url_override:
            return self.url_override
        return (
            f"host={self.host} port={self.port} dbname={self.database} "
            f"user={self.user} password={self.password}"
        )


@dataclass(frozen=True)
class PathSettings:
    """Relative directory paths resolved against the project root."""

    raw_data: Path = field(
        default_factory=lambda: PROJECT_ROOT / os.getenv("RAW_DATA_DIR", "data/raw")
    )
    logs: Path = field(
        default_factory=lambda: PROJECT_ROOT / os.getenv("LOG_DIR", "logs")
    )
    sql: Path = field(
        default_factory=lambda: PROJECT_ROOT / os.getenv("SQL_DIR", "sql")
    )


@dataclass(frozen=True)
class AppSettings:
    """Runtime behaviour flags."""

    env: str = field(default_factory=lambda: os.getenv("APP_ENV", "development"))
    log_level: str = field(default_factory=lambda: os.getenv("LOG_LEVEL", "INFO"))
    batch_size: int = field(
        default_factory=lambda: int(os.getenv("BATCH_SIZE", "10000"))
    )


# CSV file-name to staging table mapping.
# Keys are the exact CSV basenames shipped in the Olist dataset;
# values are the staging table names they land in.
CSV_TABLE_MAP: Dict[str, str] = {
    "olist_customers_dataset.csv": "staging.stg_customers",
    "olist_geolocation_dataset.csv": "staging.stg_geolocation",
    "olist_order_items_dataset.csv": "staging.stg_order_items",
    "olist_order_payments_dataset.csv": "staging.stg_order_payments",
    "olist_order_reviews_dataset.csv": "staging.stg_order_reviews",
    "olist_orders_dataset.csv": "staging.stg_orders",
    "olist_products_dataset.csv": "staging.stg_products",
    "olist_sellers_dataset.csv": "staging.stg_sellers",
    "product_category_name_translation.csv": "staging.stg_product_category_translation",
}

# Ordered list of production tables for FK-safe loading
PRODUCTION_TABLES_LOAD_ORDER: List[str] = [
    "customers",
    "sellers",
    "geolocation",
    "product_category_translation",
    "products",
    "orders",
    "order_items",
    "order_payments",
    "order_reviews",
]


class Settings:
    """Facade combining all settings into a single access point."""

    def __init__(self) -> None:
        self.db = DatabaseSettings()
        self.paths = PathSettings()
        self.app = AppSettings()

    def __repr__(self) -> str:
        return (
            f"Settings(env={self.app.env!r}, db={self.db.database!r}@"
            f"{self.db.host}:{self.db.port}, log_level={self.app.log_level!r})"
        )


# Module-level singleton for convenient import
settings = Settings()
