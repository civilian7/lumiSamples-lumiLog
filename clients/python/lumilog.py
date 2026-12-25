"""Sends log entries to the lumiLog viewer. One file, no dependencies (Python 3.7+).

    import lumilog
    lumilog.start("MyApp")
    lumilog.info("db", "connected")
    lumilog.log(lumilog.ERROR, "http", "request failed", '{"status":500}', "json")
    lumilog.stop()   # at exit: sends what is left

With the standard logging module, nothing else changes in the program:

    import logging, lumilog
    logging.getLogger().addHandler(lumilog.Handler("MyApp"))

The thread that logs only puts the entry in a queue; a background thread sends them in batches.
Where to: the environment variable LUMI_LOG_RELAY = pipe://name (default pipe://LumiLogRelay) or udp://host:port.
Sensitive values (passwords, tokens, e-mail addresses, ...) are replaced by stars before they leave the program
when LUMI_LOG_MASK=1 is set or mask(True) is called: ../README.md
The protocol: ../PROTOCOL.md
"""
import base64
import collections
import datetime
import itertools
import json
import logging
import os
import re
import socket
import sys
import threading
import time

TRACE, DEBUG, INFO, WARN, ERROR, FATAL = range(6)

_QUEUE_LIMIT, _BATCH_ITEMS, _RETRY_SECONDS = 50000, 500, 1.0
_PIPE_BATCH_BYTES, _UDP_BATCH_BYTES = 256 * 1024, 48 * 1024

_gate = threading.Condition()
_waiting = collections.deque()
_seq = 0
_dropped = 0
_app = ""
_sender = None
_stopping = False
_pipe_name = "LumiLogRelay"
_udp_address = None
_pipe = None
_udp = None
_masking = False

# what mask_text replaces, in this order; the same in every client (../mask-cases.tsv)
_KEYS = "password|passwd|pwd|secret|token|api[_-]?key|access[_-]?key|private[_-]?key|authorization|credential"
_MASKS = [
    (re.compile(r"eyJ[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}"), "****"),
    (re.compile(r"(^|[^A-Za-z0-9])(bearer|basic)(\s+)[A-Za-z0-9._~+/=-]{8,}", re.I), r"\1\2\3****"),
    (re.compile(r"((?:" + _KEYS + r")[A-Za-z_]*[\"']?\s*[:=]\s*)\"[^\"]*\"", re.I), r'\1"****"'),
    (re.compile(r"((?:" + _KEYS + r")[A-Za-z_]*[\"']?\s*[:=]\s*)'[^']*'", re.I), r"\1'****'"),
    (re.compile(r"((?:" + _KEYS + r")[A-Za-z_]*[\"']?\s*[:=]\s*[\"']?)[^\s\"',;&}]+", re.I), r"\1****"),
    (re.compile(r"([A-Za-z0-9._%+-])[A-Za-z0-9._%+-]*(@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)"), r"\1***\2"),
    (re.compile(r"(^|[^0-9])([0-9]{6}-[1-8])[0-9]{6}(?![0-9])"), r"\1\2******"),
    (re.compile(r"(^|[^0-9])[0-9]{4}([- ])[0-9]{4}[- ][0-9]{4}([- ][0-9]{4})(?![0-9])"), r"\1****\2****\2****\3"),
    (re.compile(r"(^|[^0-9])(01[016789][- ]?)[0-9]{3,4}([- ]?[0-9]{4})(?![0-9])"), r"\1\2****\3"),
]


def start(app):
    """Starts the background thread. The viewer lists the program as "app (pid)"."""
    global _app, _sender, _stopping, _pipe_name, _udp_address
    with _gate:
        if _sender is not None:
            return
        _app = app or ""
        target = os.environ.get("LUMI_LOG_RELAY", "")
        if target.lower().startswith("udp://"):
            host, _, port = target[6:].rpartition(":")
            if not host:
                host, port = port, ""
            _udp_address = (host, int(port) if port.isdigit() else 51515)
        elif target.lower().startswith("pipe://") and len(target) > 7:
            _pipe_name = target[7:]
        if os.environ.get("LUMI_LOG_MASK", "").lower() in ("1", "true", "on", "yes"):
            mask(True)
        _stopping = False
        _sender = threading.Thread(target=_run, name="LumiLog", daemon=True)
        _sender.start()


def mask(on=True):
    """Sensitive values in the texts and the details are replaced by stars before they are sent."""
    global _masking
    _masking = bool(on)


def mask_text(text):
    """text with its sensitive values replaced by stars (what mask(True) does to every entry)."""
    for pattern, stars in _MASKS:
        text = pattern.sub(stars, text)
    return text


def stop():
    """Sends what is left (for at most a few seconds) and ends the background thread."""
    global _sender, _stopping
    with _gate:
        running, _sender, _stopping = _sender, None, True
        _gate.notify_all()
    if running is not None:
        running.join(3.0)


def info(tag, text):
    log(INFO, tag, text)


def warn(tag, text):
    log(WARN, tag, text)


def error(tag, text):
    log(ERROR, tag, text)


def log(level, tag, text, detail=None, detail_type=None):
    """detail_type: json, xml, html, sql, yaml, text."""
    global _seq, _dropped
    with _gate:
        if _sender is None:
            return
        if len(_waiting) >= _QUEUE_LIMIT:
            _waiting.popleft()
            _dropped += 1
        _seq += 1
        _waiting.append((_seq, datetime.datetime.now().astimezone(), level, tag or "", text or "", detail, detail_type))
        if len(_waiting) == 1:
            _gate.notify()


def log_bytes(level, tag, text, data):
    """Bytes as the detail: the viewer shows them in its hex view."""
    log(level, tag, text, base64.b64encode(bytes(data or b"")).decode("ascii"), "binary")


def log_object(level, tag, text, value):
    """Anything json.dumps takes, as the detail: the viewer shows it indented."""
    log(level, tag, text, json.dumps(value, ensure_ascii=False, default=str), "json")


class Handler(logging.Handler):
    """For the logging module: the logger's name is the tag, a traceback is the detail."""

    def __init__(self, app=None, level=logging.NOTSET):
        super().__init__(level)
        start(app or os.path.splitext(os.path.basename(sys.argv[0] or "python"))[0])

    def emit(self, record):
        try:
            if record.levelno >= logging.CRITICAL:
                level = FATAL
            elif record.levelno >= logging.ERROR:
                level = ERROR
            elif record.levelno >= logging.WARNING:
                level = WARN
            elif record.levelno >= logging.INFO:
                level = INFO
            elif record.levelno >= logging.DEBUG:
                level = DEBUG
            else:
                level = TRACE
            detail = None
            if record.exc_info:
                detail = (self.formatter or logging.Formatter()).formatException(record.exc_info)
            log(level, record.name, record.getMessage(), detail, "text" if detail else None)
        except Exception:
            self.handleError(record)

    def close(self):
        stop()
        super().close()


def _item(entry):
    seq, when, level, tag, text, detail, detail_type = entry
    if _masking:
        text = mask_text(text)
        if detail is not None and detail_type != "binary":
            detail = mask_text(detail)
    item = {"seq": seq, "time": when.isoformat(timespec="milliseconds"), "level": level, "tag": tag, "text": text}
    if detail is not None:
        item["detail"] = detail
        item["detailType"] = detail_type or "text"
    return json.dumps(item, ensure_ascii=False)


def _connect():
    global _pipe, _udp
    try:
        if _udp_address is not None:
            if _udp is None:
                _udp = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            return True
        if _pipe is None:
            # unbuffered: one write is one message
            _pipe = open("\\\\.\\pipe\\" + _pipe_name, "wb", buffering=0)
        return True
    except OSError:
        return False


def _disconnect():
    global _pipe, _udp
    for opened in (_pipe, _udp):
        try:
            if opened is not None:
                opened.close()
        except OSError:
            pass
    _pipe = _udp = None


def _send(message):
    data = message.encode("utf-8")
    try:
        if _udp_address is not None:
            _udp.sendto(data, _udp_address)
        else:
            _pipe.write(data)
        return True
    except OSError:
        _disconnect()
        return False


def _run():
    global _dropped
    hello = False
    pid = os.getpid()
    while True:
        with _gate:
            while not _waiting and not _stopping:
                _gate.wait()
            if not _waiting:
                break

        if not _connect():
            if _stopping:
                break
            time.sleep(_RETRY_SECONDS)
            continue
        if not hello:
            hello = _send(json.dumps({"type": "hello", "app": _app, "pid": pid, "exe": sys.executable}, ensure_ascii=False))
            if not hello:
                if _stopping:
                    break
                time.sleep(_RETRY_SECONDS)
                continue

        # a batch: taken from the queue only when it has been sent. The entries are only copied under the lock
        # and written (and masked) outside it: a thread that logs never waits for that work
        limit = _UDP_BATCH_BYTES if _udp_address is not None else _PIPE_BATCH_BYTES
        items, size = [], 0
        with _gate:
            lost = _dropped
            batch = list(itertools.islice(_waiting, _BATCH_ITEMS))
        for entry in batch:
            item = _item(entry)
            length = len(item.encode("utf-8")) + 1
            if items and (len(items) >= _BATCH_ITEMS or size + length > limit):
                break
            items.append(item)
            size += length

        head = json.dumps({"type": "batch", "app": _app, "pid": pid, "dropped": lost}, ensure_ascii=False)
        if _send(head[:-1] + ',"items":[' + ",".join(items) + "]}"):
            with _gate:
                # the queue may have dropped some of these meanwhile
                for _ in range(min(len(items), len(_waiting))):
                    _waiting.popleft()
                _dropped -= lost
        else:
            hello = False
            if _stopping:
                break
            time.sleep(_RETRY_SECONDS)
    _disconnect()
