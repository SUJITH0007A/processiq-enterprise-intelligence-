"""
Structured logging configuration.

Provides a factory function that returns loggers writing to both the
console (coloured by level) and a rotating file in the logs/ directory.
All ETL modules call ``get_logger(__name__)`` at import time.
"""

import logging
import sys
from logging.handlers import RotatingFileHandler
from pathlib import Path

from src.config import settings

# Ensure log directory exists
_LOG_DIR: Path = settings.paths.logs
_LOG_DIR.mkdir(parents=True, exist_ok=True)

# Shared formatter
_LOG_FORMAT = "%(asctime)s | %(levelname)-8s | %(name)-25s | %(message)s"
_DATE_FORMAT = "%Y-%m-%d %H:%M:%S"

# Track whether the root ProcessIQ logger has already been configured
_CONFIGURED = False


def _configure_root_logger() -> None:
    """Attach console and file handlers to the 'processiq' root logger once."""
    global _CONFIGURED
    if _CONFIGURED:
        return

    root = logging.getLogger("processiq")
    root.setLevel(getattr(logging, settings.app.log_level.upper(), logging.INFO))

    formatter = logging.Formatter(_LOG_FORMAT, datefmt=_DATE_FORMAT)

    # Console handler — writes to stdout
    console = logging.StreamHandler(sys.stdout)
    console.setLevel(logging.DEBUG)
    console.setFormatter(formatter)
    root.addHandler(console)

    # Rotating file handler — 5 MB per file, keep 5 backups
    file_handler = RotatingFileHandler(
        filename=_LOG_DIR / "processiq.log",
        maxBytes=5 * 1024 * 1024,
        backupCount=5,
        encoding="utf-8",
    )
    file_handler.setLevel(logging.DEBUG)
    file_handler.setFormatter(formatter)
    root.addHandler(file_handler)

    _CONFIGURED = True


def get_logger(name: str) -> logging.Logger:
    """
    Return a child logger under the 'processiq' namespace.

    Usage::

        from src.logger import get_logger
        logger = get_logger(__name__)
        logger.info("Pipeline started")
    """
    _configure_root_logger()
    return logging.getLogger(f"processiq.{name}")
