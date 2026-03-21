import logging
import sys
import os


def setup_logger(name: str = "pfa2") -> logging.Logger:
    """
    Configure and return a logger instance.

    Uses standard Python logging with a consistent format.
    Log level is DEBUG in development, INFO in production.
    """
    logger = logging.getLogger(name)

    # Prevent duplicate handlers if called multiple times
    if logger.handlers:
        return logger

    # Set log level based on environment
    debug = os.getenv("DEBUG", "true").lower() == "true"
    log_level = logging.DEBUG if debug else logging.INFO
    logger.setLevel(log_level)

    # ── Console Handler ──
    console_handler = logging.StreamHandler(sys.stdout)
    console_handler.setLevel(log_level)

    # ── Format ──
    formatter = logging.Formatter(
        fmt="%(asctime)s | %(levelname)-8s | %(name)s:%(funcName)s:%(lineno)d — %(message)s",
        datefmt="%Y-%m-%d %H:%M:%S",
    )
    console_handler.setFormatter(formatter)

    logger.addHandler(console_handler)

    # Prevent logs from propagating to the root logger
    logger.propagate = False

    return logger


# ── Create a singleton logger ──
logger = setup_logger()
