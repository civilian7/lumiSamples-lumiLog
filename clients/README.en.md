[한국어](README.md) | English

# Sending logs to lumiLog from other languages

A program built with lumi needs one line, `TLogRelay.Install`. From another language, add one of the client files in this folder to your project, or send the JSON yourself as described below.

- [Ready-made clients](#ready-made-clients): C#, Java, Rust, Delphi, Python, Node.js, Go, C++
- [Plugging into a logging library](#plugging-into-a-logging-library)
- [Sample programs](#sample-programs)
- [What they have in common](#what-they-have-in-common)
- [Changing where logs go](#changing-where-logs-go)
- [Sending a detail](#sending-a-detail)
- [Sending it yourself](#sending-it-yourself): without a ready-made client
- [Troubleshooting](#troubleshooting)

## Ready-made clients

Each language has one file and uses no external library. Copy the file into your project.

| Language | File | Requires |
|---|---|---|
| C# | `csharp/LumiLog.cs` | .NET Framework 4.6 or later, or .NET 6 or later |
| Java | `java/LumiLog.java` | Java 8 or later |
| Rust | `rust/lumilog.rs` | the standard library only |
| Delphi | `delphi/LumiLogClient.pas` | Delphi XE2 or later, Windows |
| Python | `python/lumilog.py` | Python 3.7 or later |
| Node.js | `nodejs/lumilog.js` | Node.js 14 or later |
| Go | `go/lumilog/lumilog.go` | Go 1.21 or later |
| C++ | `cpp/lumilog.h` | C++11 or later |

### C#

Add `LumiLog.cs` to the project.

```csharp
LumiLog.Start("MyApp");                       // once, when the program starts

LumiLog.Info("db", "connected");
LumiLog.Warn("cache", "miss ratio 41%");
LumiLog.Fail("http", "request failed");
LumiLog.Log(LumiLog.Debug, "sql", "SELECT 1");

LumiLog.Stop();                               // at exit: sends what is left
```

| Method | What it does |
|---|---|
| `Start(appName)` | Starts the sending thread. The viewer lists the program as `appName (pid)` |
| `Stop()` | Sends what is left in the queue and ends the thread |
| `Info` `Warn` `Fail(tag, text)` | Logs at INFO, WARN, ERROR |
| `Log(level, tag, text, detail, detailType)` | Logs with a level and a detail. `detail` and `detailType` are optional |
| `LogBytes(level, tag, text, bytes)` | Sends binary data as the detail |

The level constants are `LumiLog.Trace`, `Debug`, `Information`, `Warning`, `Error`, `Fatal`.

### Java

Put `LumiLog.java` in your source folder. It has no package declaration; add one at the top if you need it.

```java
LumiLog.start("MyApp");

LumiLog.info("db", "connected");
LumiLog.warn("cache", "miss ratio 41%");
LumiLog.error("http", "request failed");
LumiLog.log(LumiLog.DEBUG, "sql", "SELECT 1", null, null);

LumiLog.stop();
```

| Method | What it does |
|---|---|
| `start(appName)` | Starts the sending thread |
| `stop()` | Sends what is left in the queue and ends the thread |
| `info` `warn` `error(tag, text)` | Logs at INFO, WARN, ERROR |
| `log(level, tag, text, detail, detailType)` | Logs with a level and a detail. Pass `null` when there is no detail |
| `logBytes(level, tag, text, bytes)` | Sends binary data as the detail |

The level constants are `LumiLog.TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `FATAL`.

### Rust

Put `lumilog.rs` in `src` and declare it as a module.

```rust
mod lumilog;

fn main() {
    lumilog::start("MyApp");

    lumilog::info("db", "connected");
    lumilog::warn("cache", "miss ratio 41%");
    lumilog::error("http", "request failed");
    lumilog::log(lumilog::DEBUG, "sql", "SELECT 1", None, None);

    lumilog::stop();
}
```

| Function | What it does |
|---|---|
| `start(app)` | Starts the sending thread |
| `stop()` | Sends what is left in the queue and ends the thread |
| `info` `warn` `error(tag, text)` | Logs at INFO, WARN, ERROR |
| `log(level, tag, text, detail, detail_type)` | Logs with a level and a detail. Pass `None` when there is no detail |
| `log_bytes(level, tag, text, bytes)` | Sends binary data as the detail |

The level constants are `lumilog::TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `FATAL`. The time is sent in UTC and the viewer shows it in its own zone.

### Delphi

Add `LumiLogClient.pas` to the project and to `uses`.

```pascal
uses LumiLogClient;

LumiLogStart('MyApp');

LumiLogInfo('db', 'connected');
LumiLogWarn('cache', 'miss ratio 41%');
LumiLogError('http', 'request failed');
LumiLog(llDebug, 'sql', 'SELECT 1');

LumiLogStop;
```

| Procedure | What it does |
|---|---|
| `LumiLogStart(AApp)` | Starts the sending thread |
| `LumiLogStop` | Sends what is left in the queue and ends the thread |
| `LumiLogInfo` `LumiLogWarn` `LumiLogError(ATag, AText)` | Logs at INFO, WARN, ERROR |
| `LumiLog(ALevel, ATag, AText, ADetail, ADetailType)` | Logs with a level and a detail. `ADetail` and `ADetailType` are optional |
| `LumiLogBytes(ALevel, ATag, AText, ABytes)` | Sends binary data as the detail |

The levels are `llTrace`, `llDebug`, `llInfo`, `llWarning`, `llError`, `llFatal`.

On the command line, name the unit scopes.

```
dcc64 -NSSystem;Winapi MyApp.dpr
```

It was built with the 64-bit compiler (`dcc64` of Delphi 13) and its logs reached the viewer. The 32-bit compiler (`dcc32`) was not tried.

### Python

Add `python/lumilog.py` to the project.

```python
import lumilog

lumilog.start("MyApp")

lumilog.info("db", "connected")
lumilog.warn("cache", "miss ratio 41%")
lumilog.error("http", "request failed")
lumilog.log(lumilog.DEBUG, "sql", "SELECT 1")
lumilog.log_object(lumilog.INFO, "order", "created", {"id": "20261225-0032", "total": 48000})

lumilog.stop()
```

| Function | What it does |
|---|---|
| `start(app)` | Starts the sending thread |
| `stop()` | Sends what is left in the queue and ends the thread |
| `info` `warn` `error(tag, text)` | Logs at INFO, WARN, ERROR |
| `log(level, tag, text, detail, detail_type)` | Logs with a level and a detail. `detail` and `detail_type` are optional |
| `log_object(level, tag, text, value)` | Sends anything `json.dumps` takes as a JSON detail |
| `log_bytes(level, tag, text, data)` | Sends binary data as the detail |
| `Handler(app)` | A handler for the `logging` module |

The level constants are `lumilog.TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `FATAL`.

### Node.js

Add `nodejs/lumilog.js` to the project, and `lumilog.d.ts` with it for TypeScript.

```javascript
const lumilog = require("./lumilog");

lumilog.start("MyApp");

lumilog.info("db", "connected");
lumilog.warn("cache", "miss ratio 41%");
lumilog.error("http", "request failed");
lumilog.log(lumilog.DEBUG, "sql", "SELECT 1");
lumilog.logObject(lumilog.INFO, "order", "created", { id: "20261225-0032", total: 48000 });

await lumilog.stop();
```

| Function | What it does |
|---|---|
| `start(app)` | Starts sending |
| `stop()` | Sends what is left in the queue. Returns a `Promise` that resolves when it is done |
| `info` `warn` `error(tag, text)` | Logs at INFO, WARN, ERROR |
| `log(level, tag, text, detail, detailType)` | Logs with a level and a detail. `detail` and `detailType` are optional |
| `logObject(level, tag, text, value)` | Sends a value as a JSON detail |
| `logBytes(level, tag, text, bytes)` | Sends binary data as the detail |
| `captureConsole(tag)` | Sends what is written to `console` to the viewer too |

The level constants are `lumilog.TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `FATAL`. There is no thread of its own: batches go out when the event loop is free. The time is sent in UTC.

### Go

Copy the folder `go/lumilog` into the project and use it as a package.

```go
import "lumilog"

lumilog.Start("MyApp")

lumilog.Info("db", "connected")
lumilog.Warn("cache", "miss ratio 41%")
lumilog.Fail("http", "request failed")
lumilog.Log(lumilog.Debug, "sql", "SELECT 1", "", "")
lumilog.LogObject(lumilog.Information, "order", "created", map[string]any{"id": "20261225-0032", "total": 48000})

lumilog.Stop()
```

| Function | What it does |
|---|---|
| `Start(app)` | Starts the sending goroutine |
| `Stop()` | Sends what is left in the queue and ends the goroutine |
| `Info` `Warn` `Fail(tag, text)` | Logs at INFO, WARN, ERROR |
| `Log(level, tag, text, detail, detailType)` | Logs with a level and a detail. Pass empty strings when there is no detail |
| `LogObject(level, tag, text, value)` | Sends anything `json.Marshal` takes as a JSON detail |
| `LogBytes(level, tag, text, data)` | Sends binary data as the detail |
| `NewHandler(app, level)` | A handler for `log/slog` |

The level constants are `lumilog.Trace`, `Debug`, `Information`, `Warning`, `Error`, `Fatal`.

### C++

Include `cpp/lumilog.h`. It is one header: there is no source to build.

```cpp
#include "lumilog.h"

lumilog::start("MyApp");

lumilog::info("db", "connected");
lumilog::warn("cache", "miss ratio 41%");
lumilog::error("http", "request failed");
lumilog::log(lumilog::Debug, "sql", "SELECT 1");
lumilog::log(lumilog::Information, "order", "created", "{\"id\":\"20261225-0032\"}", "json");

lumilog::stop();
```

| Function | What it does |
|---|---|
| `start(app)` | Starts the sending thread |
| `stop()` | Sends what is left in the queue and ends the thread |
| `info` `warn` `error(tag, text)` | Logs at INFO, WARN, ERROR |
| `log(level, tag, text)` | Logs with a level |
| `log(level, tag, text, detail, detailType)` | Logs with a detail too |
| `log_bytes(level, tag, text, data, size)` | Sends binary data as the detail |

The levels are `lumilog::Trace`, `Debug`, `Information`, `Warning`, `Error`, `Fatal`. Strings are UTF-8. Outside Windows there is no pipe, so `LUMI_LOG_RELAY` must be a `udp://` address.

```
cl /EHsc /std:c++14 /utf-8 MyApp.cpp
g++ -std=c++11 MyApp.cpp -lws2_32
```

It was built with MSVC (Visual Studio 2022) and its logs reached the viewer. g++ and systems other than Windows were not tried.

## Plugging into a logging library

When the program already uses a logging library, the code that logs need not change. Register a handler once, and what is logged through the library goes to the viewer too.

| Library | File | Tag | Detail |
|---|---|---|---|
| C# `Microsoft.Extensions.Logging` | `csharp/LumiLogLogger.cs` | the category | the exception |
| Java `java.util.logging` | `java/LumiLogHandler.java` | the logger's name | the exception's stack trace |
| Python `logging` | `Handler` of `python/lumilog.py` | the logger's name | the traceback |
| Go `log/slog` | `NewHandler` of `go/lumilog` | the group | the attributes (JSON) |
| Node.js `console` | `captureConsole` of `nodejs/lumilog.js` | `console` | none |

### C# (Microsoft.Extensions.Logging)

Add both `LumiLog.cs` and `LumiLogLogger.cs`. The package `Microsoft.Extensions.Logging` is needed; an ASP.NET Core or a generic host project has it already.

```csharp
// ASP.NET Core or a generic host
builder.Logging.AddLumiLog("MyApp");

// by hand
using var factory = LoggerFactory.Create(logging => logging.AddLumiLog("MyApp"));
var logger = factory.CreateLogger("Orders");
logger.LogError(exception, "order {Id} failed", id);
```

### Java (java.util.logging)

Add both `LumiLog.java` and `LumiLogHandler.java`.

```java
Logger.getLogger("").addHandler(new LumiLogHandler("MyApp"));   // the root logger: all loggers

Logger.getLogger("orders").log(Level.SEVERE, "order failed", exception);
```

### Python (logging)

```python
import logging, lumilog

logging.getLogger().addHandler(lumilog.Handler("MyApp"))

logging.getLogger("orders").exception("order %s failed", order_id)
```

### Go (log/slog)

```go
slog.SetDefault(slog.New(lumilog.NewHandler("MyApp", nil)))

slog.Error("order failed", "id", id, "reason", "stock is short")
```

The second argument of `NewHandler` is the lowest level to log. With `nil` it is INFO.

### Node.js (console)

```javascript
lumilog.start("MyApp");
lumilog.captureConsole();

console.warn("order %s is late", id);
```

`console.debug`, `log`, `info`, `warn` and `error` still write where they did.

## Sample programs

The folder `samples` of the repository has a program for each language, ready to run. Open the viewer, run one, and its logs come in. How to build and run them is in [samples/README.en.md](../samples/README.en.md).

## What they have in common

The eight clients work the same way.

- The thread that logs only puts the entry in a queue. A background thread turns entries into JSON and sends them.
- The queue holds 50,000 entries. When it is full the oldest are dropped, and the number dropped goes with the next batch. The viewer puts a warning line there.
- Up to 500 entries go in one batch. A large batch is split at 256 KB for a pipe and 48 KB for UDP.
- When the viewer is not running, the client tries again every second. The program is not held up when there is no viewer.
- Entries logged before `Start` are dropped.
- If the program ends without `Stop`, what is left in the queue is not sent.

## Changing where logs go

The default is the pipe `LumiLogRelay` on the same PC. The environment variable `LUMI_LOG_RELAY` changes it, with no rebuild.

```
LUMI_LOG_RELAY=pipe://name
LUMI_LOG_RELAY=udp://192.168.0.10:51515
```

| Transport | When | Note |
|---|---|---|
| Pipe | the same PC, Windows | The sender knows when the viewer did not take a batch. It keeps entries in the queue and sends them once it is connected again |
| UDP | another PC, or not Windows | The sender cannot tell whether a batch arrived. Logs sent while the viewer is closed are lost |

To receive from another PC, turn on **Receive from other computers too** in the viewer's **Tools > Options**. With addresses in **Addresses to receive from**, only those are accepted.

## Masking sensitive values

Values such as passwords and tokens can be replaced by stars before they are sent, so that they do not leave with the logs. The masking is done inside the sending program: a masked value does not go over the pipe or the network, and it is not in the files the viewer keeps.

It is off by default. An environment variable turns it on, or the code does.

```
LUMI_LOG_MASK=1
```

| Language | Turning it on | Masking one text |
|---|---|---|
| C# | `LumiLog.Mask();` | `LumiLog.MaskText(text)` |
| Java | `LumiLog.mask(true);` | `LumiLog.maskText(text)` |
| Rust | `lumilog::mask(true);` | `lumilog::mask_text(text)` |
| Delphi | `LumiLogMask;` | `LumiLogMaskText(Text)` |
| Python | `lumilog.mask()` | `lumilog.mask_text(text)` |
| Node.js | `lumilog.mask();` | `lumilog.maskText(text)` |
| Go | `lumilog.Mask(true)` | `lumilog.MaskText(text)` |
| C++ | `lumilog::mask();` | `lumilog::mask_text(text)` |

It applies to the message and to the detail. A binary detail is left alone.

| What is masked | Example | As sent |
|---|---|---|
| A JWT | `eyJhbGciOi….eyJzdWIi….abcDEF` | `****` |
| The value after `Bearer` or `Basic` | `Basic dXNlcjpwYXNzd29yZA==` | `Basic ****` |
| A value named as a password, token or key | `password=hunter2`, `"api_key": "AKIA…"` | `password=****`, `"api_key": "****"` |
| An e-mail address | `hong.gildong@example.co.kr` | `h***@example.co.kr` |
| A Korean resident registration number | `900101-1234567` | `900101-1******` |
| A card number | `1234-5678-9012-3456` | `****-****-****-3456` |
| A Korean mobile phone number | `010-1234-5678` | `010-****-5678` |

A value is masked by its name when the name contains `password`, `passwd`, `pwd`, `secret`, `token`, `api_key`, `access_key`, `private_key`, `authorization` or `credential` and a `:` or `=` follows it, in any letter case.

The rules look for shapes, so they miss things: a secret of a shape not in the table goes out as it is, and a value that is no secret, such as `tokens=120`, is masked too. What must stay hidden should not be logged in the first place. Every client uses the same rules; the test cases are in [mask-cases.tsv](mask-cases.tsv).

## Sending a detail

An entry can carry a detail apart from its message. The viewer shows it in the pane below the list, coloured or formatted by its type.

| `detailType` | How the viewer shows it |
|---|---|
| `json` | indented and coloured |
| `xml` `html` `sql` `yaml` | coloured |
| `text` | as it is |
| `binary` | in a hex view. `detail` must be Base64 |

To send an object, make a string with the language's JSON serializer.

```csharp
var order = new { Id = "20261225-0032", Total = 48000 };
LumiLog.Log(LumiLog.Information, "order", "created",
    System.Text.Json.JsonSerializer.Serialize(order), "json");
```

Python, Node.js and Go have `log_object` (`logObject`, `LogObject`), which takes the value itself.

Binary data goes with `LogBytes` (`logBytes`, `log_bytes`, `LumiLogBytes`). The client does the Base64.

```java
LumiLog.logBytes(LumiLog.DEBUG, "packet", "received 64 bytes", buffer);
```

## Sending it yourself

From a language not listed above, write one JSON object to the pipe or send it by UDP. The full protocol is in [PROTOCOL.en.md](PROTOCOL.en.md). Two points matter most.

- On the pipe, **one write is one message**. Write a JSON object whole, in one call.
- With UDP, **one datagram is one message**. Keep it under 64 KB.

The samples below show the protocol in its smallest form, with no queue and no reconnecting. Python and Node.js have ready-made clients; use those in a real program. When there are many logs, or sending must not slow the program, use a queue and a background thread as the ready-made clients do.

### Python (pipe)

```python
import datetime, json, os

pipe = open(r"\\.\pipe\LumiLogRelay", "wb", buffering=0)   # buffering=0: one write is one message
seq = 0

def log(level, tag, text, detail=None, detail_type="text"):
    global seq
    seq += 1
    item = {"seq": seq, "level": level, "tag": tag, "text": text,
            "time": datetime.datetime.now().astimezone().isoformat(timespec="milliseconds")}
    if detail is not None:
        item["detail"], item["detailType"] = detail, detail_type
    batch = {"type": "batch", "app": "MyApp", "pid": os.getpid(), "dropped": 0, "items": [item]}
    pipe.write(json.dumps(batch, ensure_ascii=False).encode("utf-8"))

log(2, "db", "connected")
log(4, "http", "request failed", json.dumps({"status": 500}), "json")
```

### Python (UDP)

```python
import datetime, json, os, socket

sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
viewer = ("127.0.0.1", 51515)

def send(message):
    sock.sendto(json.dumps(message, ensure_ascii=False).encode("utf-8"), viewer)

send({"type": "hello", "app": "MyApp", "pid": os.getpid(), "exe": __file__})
send({"type": "batch", "app": "MyApp", "pid": os.getpid(), "dropped": 0, "items": [
    {"seq": 1, "level": 2, "tag": "db", "text": "connected",
     "time": datetime.datetime.now().astimezone().isoformat(timespec="milliseconds")}]})
```

### Node.js (UDP)

```javascript
const dgram = require("dgram");
const socket = dgram.createSocket("udp4");
let seq = 0;

function log(level, tag, text, detail, detailType) {
  const item = { seq: ++seq, time: new Date().toISOString(), level, tag, text };
  if (detail !== undefined) { item.detail = detail; item.detailType = detailType || "text"; }
  const batch = { type: "batch", app: "MyApp", pid: process.pid, dropped: 0, items: [item] };
  socket.send(JSON.stringify(batch), 51515, "127.0.0.1");
}

log(2, "db", "connected");
log(4, "http", "request failed", JSON.stringify({ status: 500 }), "json");
```

All three samples were run and their logs reached the viewer.

### Other languages

The steps are the same.

1. Open the pipe for writing as a file, or make a UDP socket.
2. (Optional) Send a `hello` message once. Without it the program is still told apart by `app` and `pid` of each `batch`.
3. Put entries in `items` of a `batch` message and send it as UTF-8 JSON.
4. Count `seq` up from 1 and write `time` as ISO 8601 with its zone.

## Troubleshooting

| Symptom | What to check |
|---|---|
| Nothing shows in the viewer | Whether the viewer is receiving (the receive button of the toolbar), and whether the pipe name or the port is the same on both sides. The right end of the status bar shows where the viewer listens |
| Logs from another PC do not arrive | **Receive from other computers too** and **Addresses to receive from** in the options, and the UDP port in the firewall |
| Only some arrive | A warning line with a number of dropped entries means the queue was full. With UDP, check that a batch is under 64 KB |
| The time is off | Whether `time` has a zone (`+09:00` or `Z`). Without one the viewer uses the time it received the entry |
| Korean text is broken | Whether it is sent as UTF-8 |
| The last logs are missing at exit | Whether `Stop` was called before the program ended |
