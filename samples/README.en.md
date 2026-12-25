[한국어](README.md) | English

# Sample programs

One small program for each language that sends logs to lumiLog. Open the viewer (`lumiLog.exe`), run one, and its logs come in.

Run the commands from the top folder of the repository.

| Language | Folder | Build and run |
|---|---|---|
| lumi | `lumi/` | `lumi build samples\lumi\Sample.lumiproj`, then `samples\lumi\out\Sample.exe` |
| C# | `csharp/` | `dotnet run --project samples/csharp` |
| Java | `java/` | `javac -d out clients/java/*.java samples/java/Sample.java`, then `java -cp out Sample` |
| Rust | `rust/` | `rustc samples/rust/main.rs -o sample.exe`, then `sample.exe` |
| Delphi | `delphi/` | `dcc64 -NSSystem;Winapi -Uclients\delphi samples\delphi\Sample.dpr`, then `Sample.exe` |
| C++ | `cpp/` | `cl /EHsc /std:c++14 /utf-8 /Iclients\cpp samples\cpp\sample.cpp`, then `sample.exe` |
| Python | `python/` | `python samples/python/sample.py` |
| Node.js | `nodejs/` | `node samples/nodejs/sample.js` |
| Go | `go/` | `cd samples/go`, then `go run .` |

Each sample sends the same things.

- entries at INFO, WARN and ERROR
- an entry with a JSON detail, which the viewer's detail pane shows indented
- an entry with 16 bytes of binary data, shown in the hex view

The C#, Java, Python, Go and Node.js samples also send through the language's logging library (`ILogger`, `java.util.logging`, `logging`, `log/slog`, `console`). The C# sample downloads the package `Microsoft.Extensions.Logging`.

To send to a viewer on another PC, or to a pipe of another name, set the environment variable first.

```
set LUMI_LOG_RELAY=udp://192.168.0.10:51515
```

All nine samples were received by the viewer of this repository: all nine by pipe, and C#, Java, C++, Python, Node.js and Go by UDP. How to use the clients is in [clients/README.en.md](../clients/README.en.md).
