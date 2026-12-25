# python sample.py
import logging
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "clients", "python"))
import lumilog

lumilog.start("PythonSample")

# 1. straight to the viewer
lumilog.info("db", "connected")
lumilog.warn("cache", "miss ratio 41%")
lumilog.error("http", "request failed")
lumilog.log_object(lumilog.INFO, "order", "created", {"id": "20261225-0032", "total": 48000})
lumilog.log_bytes(lumilog.DEBUG, "packet", "received 16 bytes", bytes(range(16)))

# 2. through the logging module
logger = logging.getLogger("sample.orders")
logger.setLevel(logging.DEBUG)
logger.addHandler(lumilog.Handler("PythonSample"))
logger.info("order %s paid", "20261225-0032")
try:
    raise RuntimeError("stock is short")
except RuntimeError:
    logger.exception("order %s failed", "20261225-0033")

lumilog.stop()
print("sent")
