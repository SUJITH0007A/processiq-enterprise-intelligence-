"""
Database connection management and SQL execution.

Provides a DatabaseManager class that wraps SQLAlchemy engine creation,
connection pooling, raw SQL execution, and schema bootstrapping.
Every database interaction in the pipeline goes through this module.
"""

from contextlib import contextmanager
from pathlib import Path

from typing import Optional

from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine, Connection

from src.config import settings
from src.logger import get_logger
from src.utils import read_sql_file, timer

logger = get_logger(__name__)


class DatabaseManager:
    """
    Manages the PostgreSQL connection lifecycle.

    Usage::

        db = DatabaseManager()
        db.bootstrap_schema()        # run DDL scripts
        with db.connect() as conn:
            conn.execute(text("SELECT 1"))
    """

    def __init__(self, connection_url: Optional[str] = None) -> None:
        url = connection_url or settings.db.connection_url
        self._engine: Engine = create_engine(
            url,
            pool_size=5,
            max_overflow=10,
            pool_pre_ping=True,
            echo=False,
        )
        logger.info(
            "Database engine created for %s@%s:%s/%s",
            settings.db.user,
            settings.db.host,
            settings.db.port,
            settings.db.database,
        )

    @property
    def engine(self) -> Engine:
        return self._engine

    @contextmanager
    def connect(self):
        """Yield a transactional connection that auto-commits on success."""
        with self._engine.connect() as conn:
            with conn.begin():
                yield conn

    def execute_sql(self, sql: str, params: Optional[dict] = None) -> None:
        """Execute a raw SQL string inside a transaction."""
        with self.connect() as conn:
            conn.execute(text(sql), params or {})

    def execute_sql_file(self, path: Path) -> None:
        """Read and execute an entire .sql file."""
        sql = read_sql_file(path)
        logger.info("Executing SQL file: %s", path.name)
        self.execute_sql(sql)
        logger.info("Completed: %s", path.name)

    @timer
    def bootstrap_schema(self) -> None:
        """
        Run DDL scripts in order to set up schemas, staging tables,
        production tables, indexes, views, and materialized views.

        Safe to call repeatedly — scripts use DROP IF EXISTS / CREATE OR REPLACE.
        """
        ddl_dir = settings.paths.sql / "ddl"
        ddl_files = sorted(ddl_dir.glob("*.sql"))

        if not ddl_files:
            raise FileNotFoundError(f"No DDL files found in {ddl_dir}")

        logger.info("Bootstrapping schema with %d DDL files", len(ddl_files))
        for ddl_file in ddl_files:
            self.execute_sql_file(ddl_file)

        logger.info("Schema bootstrap complete")

    def truncate_staging(self) -> None:
        """Truncate all staging tables before a fresh CSV load."""
        from src.config import CSV_TABLE_MAP

        tables = set(CSV_TABLE_MAP.values())
        with self.connect() as conn:
            for table in tables:
                conn.execute(text(f"TRUNCATE TABLE {table}"))
                logger.debug("Truncated %s", table)
        logger.info("All staging tables truncated")

    def truncate_production(self) -> None:
        """Truncate all production tables in reverse FK order."""
        from src.config import PRODUCTION_TABLES_LOAD_ORDER

        with self.connect() as conn:
            for table in reversed(PRODUCTION_TABLES_LOAD_ORDER):
                conn.execute(text(f"TRUNCATE TABLE analytics.{table} CASCADE"))
                logger.debug("Truncated analytics.%s", table)
        logger.info("All production tables truncated")

    def refresh_materialized_views(self) -> None:
        """Refresh all materialized views after a production load."""
        mv_names = [
            "analytics.mv_monthly_revenue",
            "analytics.mv_customer_rfm",
            "analytics.mv_seller_scorecard",
            "analytics.mv_delivery_sla",
        ]
        with self.connect() as conn:
            for mv in mv_names:
                logger.info("Refreshing %s", mv)
                conn.execute(text(f"REFRESH MATERIALIZED VIEW {mv}"))
        logger.info("All materialized views refreshed")

    def table_row_count(self, schema: str, table: str) -> int:
        """Return the row count for a given schema.table."""
        with self.connect() as conn:
            result = conn.execute(
                text(f"SELECT COUNT(*) FROM {schema}.{table}")
            )
            return result.scalar()

    def dispose(self) -> None:
        """Close all pooled connections."""
        self._engine.dispose()
        logger.info("Database connections disposed")
