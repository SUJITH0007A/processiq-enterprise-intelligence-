"""
ProcessIQ — CLI entry point.

Usage:
    python -m src.main                     # full pipeline
    python -m src.main --step schema       # only bootstrap DDL
    python -m src.main --step extract      # only CSV → staging
    python -m src.main --step transform    # only staging → analytics
    python -m src.main --step refresh      # only refresh materialized views
"""

import argparse
import sys

from src.config import settings
from src.database import DatabaseManager
from src.etl import ETLPipeline
from src.logger import get_logger

logger = get_logger(__name__)

VALID_STEPS = {"full", "schema", "extract", "transform", "refresh"}


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        prog="processiq",
        description="ProcessIQ — Enterprise Process Intelligence ETL Pipeline",
    )
    parser.add_argument(
        "--step",
        type=str,
        default="full",
        choices=sorted(VALID_STEPS),
        help="Pipeline step to run (default: full)",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    step = args.step

    logger.info("ProcessIQ starting — step=%s, env=%s", step, settings.app.env)
    logger.info("Database: %s@%s:%s/%s",
                settings.db.user, settings.db.host, settings.db.port, settings.db.database)

    db = DatabaseManager()

    try:
        if step == "full":
            db.bootstrap_schema()
            pipeline = ETLPipeline(db)
            pipeline.run()

        elif step == "schema":
            db.bootstrap_schema()

        elif step == "extract":
            pipeline = ETLPipeline(db)
            pipeline.extract()

        elif step == "transform":
            pipeline = ETLPipeline(db)
            pipeline.transform_and_load()

        elif step == "refresh":
            db.refresh_materialized_views()

    except Exception:
        logger.exception("Pipeline failed")
        sys.exit(1)
    finally:
        db.dispose()

    logger.info("ProcessIQ finished successfully")


if __name__ == "__main__":
    main()
