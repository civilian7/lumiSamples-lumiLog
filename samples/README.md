한국어 | [English](README.en.md)

# 샘플 프로그램

언어마다 lumiLog로 로그를 보내는 작은 프로그램이 하나씩 있습니다. 뷰어(`lumiLog.exe`)를 띄워 놓고 실행하면 로그가 들어옵니다.

명령은 저장소의 맨 위 폴더에서 실행합니다.

| 언어 | 폴더 | 빌드와 실행 |
|---|---|---|
| lumi | `lumi/` | `lumi build samples\lumi\Sample.lumiproj` 뒤 `samples\lumi\out\Sample.exe` |
| C# | `csharp/` | `dotnet run --project samples/csharp` |
| Java | `java/` | `javac -d out clients/java/*.java samples/java/Sample.java` 뒤 `java -cp out Sample` |
| Rust | `rust/` | `rustc samples/rust/main.rs -o sample.exe` 뒤 `sample.exe` |
| Delphi | `delphi/` | `dcc64 -NSSystem;Winapi -Uclients\delphi samples\delphi\Sample.dpr` 뒤 `Sample.exe` |
| C++ | `cpp/` | `cl /EHsc /std:c++14 /utf-8 /Iclients\cpp samples\cpp\sample.cpp` 뒤 `sample.exe` |
| Python | `python/` | `python samples/python/sample.py` |
| Node.js | `nodejs/` | `node samples/nodejs/sample.js` |
| Go | `go/` | `cd samples/go` 뒤 `go run .` |

샘플마다 같은 다섯 가지를 보냅니다.

- INFO, WARN, ERROR 레벨의 로그
- JSON 상세 내용이 붙은 로그. 뷰어의 상세 창에 정리되어 나옵니다
- 바이너리 16바이트가 붙은 로그. 헥스 뷰어로 나옵니다

C#, Java, Python, Go, Node.js 샘플은 그 언어의 로깅 라이브러리(`ILogger`, `java.util.logging`, `logging`, `log/slog`, `console`)를 거쳐 보내는 것도 함께 보여 줍니다. C# 샘플은 `Microsoft.Extensions.Logging` 패키지를 내려받습니다.

다른 PC의 뷰어나 다른 이름의 파이프로 보내려면 실행하기 전에 환경 변수를 지정합니다.

```
set LUMI_LOG_RELAY=udp://192.168.0.10:51515
```

아홉 샘플 모두 이 저장소의 뷰어로 받아 보았습니다. 파이프로는 아홉 개 전부를, UDP로는 C#, Java, C++, Python, Node.js, Go를 확인했습니다. 클라이언트의 자세한 사용법은 [clients/README.md](../clients/README.md)에 있습니다.
