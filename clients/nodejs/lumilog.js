// Sends log entries to the lumiLog viewer. One file, no dependencies (Node.js 14+). Types: lumilog.d.ts.
//
//   const lumilog = require("./lumilog");
//   lumilog.start("MyApp");
//   lumilog.info("db", "connected");
//   lumilog.log(lumilog.ERROR, "http", "request failed", '{"status":500}', "json");
//   await lumilog.stop();   // at exit: sends what is left
//
//   lumilog.captureConsole();   // console.log, .warn, .error go to the viewer too
//
// Logging only puts the entry in a queue; it is sent in batches when the event loop is free.
// Where to: the environment variable LUMI_LOG_RELAY = pipe://name (default pipe://LumiLogRelay) or udp://host:port.
// Sensitive values (passwords, tokens, e-mail addresses, ...) are replaced by stars before they leave the program
// when LUMI_LOG_MASK=1 is set or mask(true) is called: ../README.md
// The protocol: ../PROTOCOL.md
"use strict";

const dgram = require("dgram");
const fs = require("fs");
const util = require("util");

const TRACE = 0, DEBUG = 1, INFO = 2, WARN = 3, ERROR = 4, FATAL = 5;
const QUEUE_LIMIT = 50000, BATCH_ITEMS = 500, RETRY_MS = 1000;
const PIPE_BATCH_BYTES = 256 * 1024, UDP_BATCH_BYTES = 48 * 1024;

let waiting = [];
let seq = 0, dropped = 0;
let app = "", started = false, stopping = false, busy = false, hello = false;
let pipeName = "LumiLogRelay", udpHost = null, udpPort = 51515;
let pipe = null, udp = null, timer = null, whenDone = null;
let masking = false;

// what maskText replaces, in this order; the same in every client (../mask-cases.tsv)
const KEYS = "password|passwd|pwd|secret|token|api[_-]?key|access[_-]?key|private[_-]?key|authorization|credential";
const MASKS = [
  [/eyJ[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}/g, "****"],
  [/(^|[^A-Za-z0-9])(bearer|basic)(\s+)[A-Za-z0-9._~+/=-]{8,}/gi, "$1$2$3****"],
  [new RegExp("((?:" + KEYS + ")[A-Za-z_]*[\"']?\\s*[:=]\\s*)\"[^\"]*\"", "gi"), '$1"****"'],
  [new RegExp("((?:" + KEYS + ")[A-Za-z_]*[\"']?\\s*[:=]\\s*)'[^']*'", "gi"), "$1'****'"],
  [new RegExp("((?:" + KEYS + ")[A-Za-z_]*[\"']?\\s*[:=]\\s*[\"']?)[^\\s\"',;&}]+", "gi"), "$1****"],
  [/([A-Za-z0-9._%+-])[A-Za-z0-9._%+-]*(@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)/g, "$1***$2"],
  [/(^|[^0-9])([0-9]{6}-[1-8])[0-9]{6}(?![0-9])/g, "$1$2******"],
  [/(^|[^0-9])[0-9]{4}([- ])[0-9]{4}[- ][0-9]{4}([- ][0-9]{4})(?![0-9])/g, "$1****$2****$2****$3"],
  [/(^|[^0-9])(01[016789][- ]?)[0-9]{3,4}([- ]?[0-9]{4})(?![0-9])/g, "$1$2****$3"],
];

/** Starts sending. The viewer lists the program as "app (pid)". */
function start(appName) {
  if (started) return;
  app = appName || "";
  const target = process.env.LUMI_LOG_RELAY || "";
  if (/^udp:\/\//i.test(target)) {
    const address = target.slice(6), colon = address.lastIndexOf(":");
    udpHost = colon > 0 ? address.slice(0, colon) : address;
    udpPort = colon > 0 ? Number(address.slice(colon + 1)) || 51515 : 51515;
  } else if (/^pipe:\/\/./i.test(target)) pipeName = target.slice(7);
  if (/^(1|true|on|yes)$/i.test(process.env.LUMI_LOG_MASK || "")) mask(true);
  started = true;
  stopping = false;
}

/** Sensitive values in the texts and the details are replaced by stars before they are sent. */
function mask(on = true) { masking = Boolean(on); }

/** text with its sensitive values replaced by stars (what mask(true) does to every entry). */
function maskText(text) {
  text = String(text);
  for (const [pattern, stars] of MASKS) text = text.replace(pattern, stars);
  return text;
}

/** Sends what is left (for at most a few seconds). Resolves when it is done. */
function stop() {
  if (!started) return Promise.resolve();
  stopping = true;
  return new Promise(resolve => {
    const end = () => { clearTimeout(limit); started = false; whenDone = null; disconnect(); resolve(); };
    const limit = setTimeout(end, 3000);
    whenDone = end;
    pump();
  });
}

function info(tag, text) { log(INFO, tag, text); }
function warn(tag, text) { log(WARN, tag, text); }
function error(tag, text) { log(ERROR, tag, text); }

/** detailType: json, xml, html, sql, yaml, text. */
function log(level, tag, text, detail, detailType) {
  if (!started || stopping) return;
  if (waiting.length >= QUEUE_LIMIT) { waiting.shift(); dropped++; }
  const item = { seq: ++seq, time: new Date().toISOString(), level, tag: tag || "", text: String(text === undefined ? "" : text) };
  if (detail !== undefined && detail !== null) { item.detail = String(detail); item.detailType = detailType || "text"; }
  waiting.push(item);
  if (waiting.length === 1) setImmediate(pump);
}

/** Bytes as the detail: the viewer shows them in its hex view. */
function logBytes(level, tag, text, bytes) {
  log(level, tag, text, Buffer.from(bytes || []).toString("base64"), "binary");
}

/** A value as the detail: the viewer shows it as indented JSON. */
function logObject(level, tag, text, value) {
  log(level, tag, text, JSON.stringify(value), "json");
}

/** console.debug, .log, .info, .warn, .error go to the viewer as well as to where they went. */
function captureConsole(tag) {
  const levels = { debug: DEBUG, log: INFO, info: INFO, warn: WARN, error: ERROR };
  for (const name of Object.keys(levels)) {
    const original = console[name].bind(console);
    console[name] = (...values) => { log(levels[name], tag || "console", util.format(...values)); original(...values); };
  }
}

function itemOf(entry) {
  if (masking) {
    entry = Object.assign({}, entry, { text: maskText(entry.text) });
    if (entry.detail !== undefined && entry.detailType !== "binary") entry.detail = maskText(entry.detail);
  }
  return JSON.stringify(entry);
}

function disconnect() {
  if (pipe !== null) { try { fs.closeSync(pipe); } catch (_) { /* gone already */ } pipe = null; }
  if (udp !== null) { try { udp.close(); } catch (_) { /* gone already */ } udp = null; }
}

function connect() {
  try {
    if (udpHost !== null) { if (udp === null) { udp = dgram.createSocket("udp4"); udp.on("error", () => {}); udp.unref(); } return true; }
    if (pipe === null) pipe = fs.openSync("\\\\.\\pipe\\" + pipeName, "w");
    return true;
  } catch (_) { return false; }
}

// one write (or one datagram) is one message
function send(message, done) {
  const data = Buffer.from(message, "utf8");
  if (udpHost !== null) udp.send(data, udpPort, udpHost, failed => done(!failed));
  else fs.write(pipe, data, 0, data.length, null, failed => done(!failed));
}

function later() {
  busy = false;
  hello = false;
  disconnect();
  if (stopping) { if (whenDone) whenDone(); return; }
  if (timer === null) { timer = setTimeout(() => { timer = null; pump(); }, RETRY_MS); timer.unref(); }
}

function pump() {
  if (busy || !started) return;
  if (waiting.length === 0) { if (stopping && whenDone) whenDone(); return; }
  busy = true;
  if (!connect()) return later();
  if (!hello) {
    return send(JSON.stringify({ type: "hello", app, pid: process.pid, exe: process.execPath }), sent => {
      if (!sent) return later();
      hello = true;
      busy = false;
      pump();
    });
  }

  // a batch: taken from the queue only when it has been sent
  const limit = udpHost !== null ? UDP_BATCH_BYTES : PIPE_BATCH_BYTES;
  const items = [];
  let bytes = 0;
  for (const entry of waiting) {
    const item = itemOf(entry), size = Buffer.byteLength(item, "utf8") + 1;
    if (items.length > 0 && (items.length >= BATCH_ITEMS || bytes + size > limit)) break;
    items.push(item);
    bytes += size;
  }
  const lost = dropped, first = waiting[0];
  const head = JSON.stringify({ type: "batch", app, pid: process.pid, dropped: lost });
  send(head.slice(0, -1) + ',"items":[' + items.join(",") + "]}", sent => {
    if (!sent) return later();
    // the queue may have dropped some of these meanwhile
    const at = waiting.indexOf(first);
    waiting.splice(0, at < 0 ? 0 : Math.min(items.length, waiting.length));
    dropped -= lost;
    busy = false;
    pump();
  });
}

module.exports = { TRACE, DEBUG, INFO, WARN, ERROR, FATAL, start, stop, mask, maskText, info, warn, error, log, logBytes, logObject, captureConsole };
