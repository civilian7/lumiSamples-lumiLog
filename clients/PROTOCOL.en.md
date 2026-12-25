[한국어](PROTOCOL.md) | English

# The lumiLog protocol

How to use the clients, and samples, are in [README.en.md](README.en.md). This document is the protocol only.

## Transport

- The named pipe `\\.\pipe\LumiLogRelay` (the same PC, Windows). It is a message-mode pipe: **one write is one message**. Open it as a file (read and write, or write) and write one JSON object in one call.
- UDP port 51515. **One datagram is one message**. Split a batch so that it stays under 64 KB (the clients cut at 48 KB of UTF-8).

The name of the pipe and the port can be changed in the viewer's options or on its command line (`--pipe=name`, `--udp=port`).

## Messages

Each message is one JSON object in UTF-8.

On connecting (pipe) or on starting (UDP):

```json
{"type":"hello","app":"MyApp","pid":1234,"exe":"C:\\apps\\MyApp.exe"}
```

A batch of entries:

```json
{"type":"batch","app":"MyApp","pid":1234,"dropped":0,"items":[
  {"seq":1,"time":"2026-12-25T09:05:28.948+09:00","level":2,"tag":"db","text":"connected"},
  {"seq":2,"time":"2026-12-25T09:05:29.012+09:00","level":4,"tag":"http","text":"request failed",
   "detail":"{\"status\":500}","detailType":"json"}
]}
```

| Name | Meaning |
|---|---|
| `app`, `pid` | The viewer lists the program as `app (pid)` |
| `dropped` | The number of entries dropped since the last batch. Above 0, the viewer puts a warning line |
| `time` | ISO 8601. With a zone, the viewer converts it to the time of its own PC. Without `time`, the time it was received |
| `level` | 0 TRACE, 1 DEBUG, 2 INFO, 3 WARN, 4 ERROR, 5 FATAL |
| `tag` | A category. May be empty |
| `text` | The message |
| `detail` | (optional) A detail, shown in the viewer's detail pane |
| `detailType` | (optional) `json` `xml` `html` `sql` `yaml` `text`, or `binary` (then `detail` is Base64) |

To send an object, make a string with the language's JSON serializer, put it in `detail` and set `detailType` to `json`.
