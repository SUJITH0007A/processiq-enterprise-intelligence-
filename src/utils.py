"""
Shared utility functions used across the ETL pipeline.

Contains timing decorators, file helpers, and formatting utilities
that don't belong to any single domain module.
"""

import functools
import time
from pathlib import Path

from src.logger import get_logger

logger = get_logger(__name__)


def timer(func):
    """
    Decorator that logs elapsed wall-clock time for a function call.

    Usage::

        @timer
        def load_csv(path):
            ...
    """
    @functools.wraps(func)
    def wrapper(*args, **kwargs):
        start = time.perf_counter()
        result = func(*args, **kwargs)
        elapsed = time.perf_counter() - start
        logger.info("%s completed in %.2f seconds", func.__name__, elapsed)
        return result
    return wrapper


def ensure_directory(path: Path) -> Path:
    """Create a directory (and parents) if it doesn't exist, then return it."""
    path.mkdir(parents=True, exist_ok=True)
    return path


def file_exists(path: Path) -> bool:
    """Return True if *path* points to an existing regular file."""
    exists = path.is_file()
    if not exists:
        logger.warning("File not found: %s", path)
    return exists


def count_csv_rows(path: Path) -> int:
    """
    Count data rows in a CSV file (excluding the header).

    Uses a streaming approach to avoid loading the entire file into memory,
    which matters for the larger Olist tables (geolocation has ~1 M rows).
    """
    with open(path, "r", encoding="utf-8") as fh:
        row_count = sum(1 for _ in fh) - 1  # subtract header
    logger.debug("%s contains %s data rows", path.name, f"{row_count:,}")
    return row_count


from typing import Union

def format_number(n: Union[int, float]) -> str:
    """Return a human-readable string with thousand separators."""
    if isinstance(n, float):
        return f"{n:,.2f}"
    return f"{n:,}"


def read_sql_file(path: Path) -> str:
    """
    Read a .sql file and return its contents as a string.

    Raises FileNotFoundError with a descriptive message if the file
    is missing, so callers get an actionable error.
    """
    if not path.is_file():
        raise FileNotFoundError(f"SQL file not found: {path}")
    return path.read_text(encoding="utf-8")


def chunked(iterable, size: int):
    """
    Yield successive chunks of *size* from *iterable*.

    Useful for batch-inserting rows into the database::

        for batch in chunked(dataframe.itertuples(), 10_000):
            insert(batch)
    """
    batch = []
    for item in iterable:
        batch.append(item)
        if len(batch) == size:
            yield batch
            batch = []
    if batch:
        yield batch
