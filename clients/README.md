한국어 | [English](README.en.md)

# 다른 언어에서 lumiLog로 로그 보내기

lumi로 만든 프로그램은 `TLogRelay.Install` 한 줄이면 됩니다. 다른 언어에서는 이 폴더의 클라이언트 파일을 프로젝트에 넣거나 아래 규약대로 JSON을 직접 보냅니다.

- [준비된 클라이언트](#준비된-클라이언트): C#, Java, Rust, Delphi, Python, Node.js, Go, C++
- [기존 로깅 라이브러리에 연결하기](#기존-로깅-라이브러리에-연결하기)
- [샘플 프로그램](#샘플-프로그램)
- [공통 동작](#공통-동작)
- [보낼 곳 바꾸기](#보낼-곳-바꾸기)
- [상세 내용 보내기](#상세-내용-보내기)
- [직접 보내기](#직접-보내기): 준비된 클라이언트 없이 보내기
- [문제가 생겼을 때](#문제가-생겼을-때)

## 준비된 클라이언트

언어마다 파일 하나뿐이고 외부 라이브러리는 쓰지 않습니다. 파일을 프로젝트에 복사하면 됩니다.

| 언어 | 파일 | 필요한 것 |
|---|---|---|
| C# | `csharp/LumiLog.cs` | .NET Framework 4.6 이상 또는 .NET 6 이상 |
| Java | `java/LumiLog.java` | Java 8 이상 |
| Rust | `rust/lumilog.rs` | 표준 라이브러리만 |
| Delphi | `delphi/LumiLogClient.pas` | Delphi XE2 이상, Windows |
| Python | `python/lumilog.py` | Python 3.7 이상 |
| Node.js | `nodejs/lumilog.js` | Node.js 14 이상 |
| Go | `go/lumilog/lumilog.go` | Go 1.21 이상 |
| C++ | `cpp/lumilog.h` | C++11 이상 |

### C#

`LumiLog.cs`를 프로젝트에 넣습니다.

```csharp
LumiLog.Start("MyApp");                       // 프로그램을 시작할 때 한 번

LumiLog.Info("db", "connected");
LumiLog.Warn("cache", "miss ratio 41%");
LumiLog.Fail("http", "request failed");
LumiLog.Log(LumiLog.Debug, "sql", "SELECT 1");

LumiLog.Stop();                               // 끝낼 때: 남은 것을 보내고 끝납니다
```

| 메서드 | 하는 일 |
|---|---|
| `Start(appName)` | 보내는 스레드를 시작합니다. 뷰어의 출처 열과 출처 목록에 `appName (pid)`로 나옵니다 |
| `Stop()` | 큐에 남은 것을 보내고 스레드를 끝냅니다 |
| `Info` `Warn` `Fail(tag, text)` | INFO, WARN, ERROR 레벨로 남깁니다 |
| `Log(level, tag, text, detail, detailType)` | 레벨과 상세 내용을 정해 남깁니다. `detail`과 `detailType`은 생략할 수 있습니다 |
| `LogBytes(level, tag, text, bytes)` | 바이너리를 상세 내용으로 보냅니다 |

레벨 상수는 `LumiLog.Trace`, `Debug`, `Information`, `Warning`, `Error`, `Fatal`입니다.

### Java

`LumiLog.java`를 소스 폴더에 넣습니다. 패키지 선언이 없으니 필요하면 맨 위에 추가하세요.

```java
LumiLog.start("MyApp");

LumiLog.info("db", "connected");
LumiLog.warn("cache", "miss ratio 41%");
LumiLog.error("http", "request failed");
LumiLog.log(LumiLog.DEBUG, "sql", "SELECT 1", null, null);

LumiLog.stop();
```

| 메서드 | 하는 일 |
|---|---|
| `start(appName)` | 보내는 스레드를 시작합니다 |
| `stop()` | 큐에 남은 것을 보내고 스레드를 끝냅니다 |
| `info` `warn` `error(tag, text)` | INFO, WARN, ERROR 레벨로 남깁니다 |
| `log(level, tag, text, detail, detailType)` | 레벨과 상세 내용을 정해 남깁니다. 상세가 없으면 `null`을 넘깁니다 |
| `logBytes(level, tag, text, bytes)` | 바이너리를 상세 내용으로 보냅니다 |

레벨 상수는 `LumiLog.TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `FATAL`입니다.

### Rust

`lumilog.rs`를 `src`에 넣고 모듈로 선언합니다.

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

| 함수 | 하는 일 |
|---|---|
| `start(app)` | 보내는 스레드를 시작합니다 |
| `stop()` | 큐에 남은 것을 보내고 스레드를 끝냅니다 |
| `info` `warn` `error(tag, text)` | INFO, WARN, ERROR 레벨로 남깁니다 |
| `log(level, tag, text, detail, detail_type)` | 레벨과 상세 내용을 정해 남깁니다. 상세가 없으면 `None`을 넘깁니다 |
| `log_bytes(level, tag, text, bytes)` | 바이너리를 상세 내용으로 보냅니다 |

레벨 상수는 `lumilog::TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `FATAL`입니다. 시각은 UTC로 보내고 뷰어가 자기 PC의 시각으로 바꿔 보여 줍니다.

### Delphi

`LumiLogClient.pas`를 프로젝트에 추가하고 `uses`에 넣습니다.

```pascal
uses LumiLogClient;

LumiLogStart('MyApp');

LumiLogInfo('db', 'connected');
LumiLogWarn('cache', 'miss ratio 41%');
LumiLogError('http', 'request failed');
LumiLog(llDebug, 'sql', 'SELECT 1');

LumiLogStop;
```

| 프로시저 | 하는 일 |
|---|---|
| `LumiLogStart(AApp)` | 보내는 스레드를 시작합니다 |
| `LumiLogStop` | 큐에 남은 것을 보내고 스레드를 끝냅니다 |
| `LumiLogInfo` `LumiLogWarn` `LumiLogError(ATag, AText)` | INFO, WARN, ERROR 레벨로 남깁니다 |
| `LumiLog(ALevel, ATag, AText, ADetail, ADetailType)` | 레벨과 상세 내용을 정해 남깁니다. `ADetail`과 `ADetailType`은 생략할 수 있습니다 |
| `LumiLogBytes(ALevel, ATag, AText, ABytes)` | 바이너리를 상세 내용으로 보냅니다 |

레벨은 `llTrace`, `llDebug`, `llInfo`, `llWarning`, `llError`, `llFatal`입니다.

명령줄로 빌드할 때는 유닛 범위를 지정해야 합니다.

```
dcc64 -NSSystem;Winapi MyApp.dpr
```

64비트 컴파일러(Delphi 13의 `dcc64`)로 빌드해 보내는 것까지 확인했습니다. 32비트(`dcc32`)는 시험하지 않았습니다.

### Python

`python/lumilog.py`를 프로젝트에 넣습니다.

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

| 함수 | 하는 일 |
|---|---|
| `start(app)` | 보내는 스레드를 시작합니다 |
| `stop()` | 큐에 남은 것을 보내고 스레드를 끝냅니다 |
| `info` `warn` `error(tag, text)` | INFO, WARN, ERROR 레벨로 남깁니다 |
| `log(level, tag, text, detail, detail_type)` | 레벨과 상세 내용을 정해 남깁니다. `detail`과 `detail_type`은 생략할 수 있습니다 |
| `log_object(level, tag, text, value)` | `json.dumps`가 받는 값을 JSON 상세로 보냅니다 |
| `log_bytes(level, tag, text, data)` | 바이너리를 상세 내용으로 보냅니다 |
| `Handler(app)` | `logging` 모듈용 핸들러입니다 |

레벨 상수는 `lumilog.TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `FATAL`입니다.

### Node.js

`nodejs/lumilog.js`를 프로젝트에 넣습니다. TypeScript에서는 `lumilog.d.ts`도 함께 넣습니다.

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

| 함수 | 하는 일 |
|---|---|
| `start(app)` | 보내기를 시작합니다 |
| `stop()` | 큐에 남은 것을 보냅니다. 다 보내면 끝나는 `Promise`를 돌려줍니다 |
| `info` `warn` `error(tag, text)` | INFO, WARN, ERROR 레벨로 남깁니다 |
| `log(level, tag, text, detail, detailType)` | 레벨과 상세 내용을 정해 남깁니다. `detail`과 `detailType`은 생략할 수 있습니다 |
| `logObject(level, tag, text, value)` | 값을 JSON 상세로 보냅니다 |
| `logBytes(level, tag, text, bytes)` | 바이너리를 상세 내용으로 보냅니다 |
| `captureConsole(tag)` | `console`에 쓰는 것을 뷰어에도 보냅니다 |

레벨 상수는 `lumilog.TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `FATAL`입니다. 스레드를 따로 두지 않고 이벤트 루프가 한가할 때 묶어서 보냅니다. 시각은 UTC로 보냅니다.

### Go

`go/lumilog` 폴더를 프로젝트에 복사해 패키지로 씁니다.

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

| 함수 | 하는 일 |
|---|---|
| `Start(app)` | 보내는 고루틴을 시작합니다 |
| `Stop()` | 큐에 남은 것을 보내고 고루틴을 끝냅니다 |
| `Info` `Warn` `Fail(tag, text)` | INFO, WARN, ERROR 레벨로 남깁니다 |
| `Log(level, tag, text, detail, detailType)` | 레벨과 상세 내용을 정해 남깁니다. 상세가 없으면 빈 문자열을 넘깁니다 |
| `LogObject(level, tag, text, value)` | `json.Marshal`이 받는 값을 JSON 상세로 보냅니다 |
| `LogBytes(level, tag, text, data)` | 바이너리를 상세 내용으로 보냅니다 |
| `NewHandler(app, level)` | `log/slog`용 핸들러입니다 |

레벨 상수는 `lumilog.Trace`, `Debug`, `Information`, `Warning`, `Error`, `Fatal`입니다.

### C++

`cpp/lumilog.h`를 포함합니다. 헤더 하나로 끝나며 따로 빌드할 소스가 없습니다.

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

| 함수 | 하는 일 |
|---|---|
| `start(app)` | 보내는 스레드를 시작합니다 |
| `stop()` | 큐에 남은 것을 보내고 스레드를 끝냅니다 |
| `info` `warn` `error(tag, text)` | INFO, WARN, ERROR 레벨로 남깁니다 |
| `log(level, tag, text)` | 레벨을 정해 남깁니다 |
| `log(level, tag, text, detail, detailType)` | 상세 내용을 함께 남깁니다 |
| `log_bytes(level, tag, text, data, size)` | 바이너리를 상세 내용으로 보냅니다 |

레벨은 `lumilog::Trace`, `Debug`, `Information`, `Warning`, `Error`, `Fatal`입니다. 문자열은 UTF-8로 넘깁니다. Windows가 아닌 곳에서는 파이프가 없으므로 `LUMI_LOG_RELAY`를 `udp://`로 지정해야 합니다.

```
cl /EHsc /std:c++14 /utf-8 MyApp.cpp
g++ -std=c++11 MyApp.cpp -lws2_32
```

MSVC(Visual Studio 2022)로 빌드해 보내는 것까지 확인했습니다. g++와 Windows가 아닌 환경은 시험하지 않았습니다.

## 기존 로깅 라이브러리에 연결하기

프로그램이 이미 로깅 라이브러리를 쓰고 있으면 호출하는 코드를 고칠 필요가 없습니다. 핸들러를 한 번 등록하면 그 라이브러리로 남기는 로그가 뷰어에도 갑니다.

| 라이브러리 | 파일 | 태그 | 상세 내용 |
|---|---|---|---|
| C# `Microsoft.Extensions.Logging` | `csharp/LumiLogLogger.cs` | 카테고리 이름 | 예외 |
| Java `java.util.logging` | `java/LumiLogHandler.java` | 로거 이름 | 예외의 스택 추적 |
| Python `logging` | `python/lumilog.py`의 `Handler` | 로거 이름 | 트레이스백 |
| Go `log/slog` | `go/lumilog`의 `NewHandler` | 그룹 이름 | 속성(JSON) |
| Node.js `console` | `nodejs/lumilog.js`의 `captureConsole` | `console` | 없음 |

### C# (Microsoft.Extensions.Logging)

`LumiLog.cs`와 `LumiLogLogger.cs`를 함께 넣습니다. `Microsoft.Extensions.Logging` 패키지가 필요하며 ASP.NET Core나 일반 호스트 프로젝트에는 이미 들어 있습니다.

```csharp
// ASP.NET Core 나 일반 호스트
builder.Logging.AddLumiLog("MyApp");

// 직접 만들 때
using var factory = LoggerFactory.Create(logging => logging.AddLumiLog("MyApp"));
var logger = factory.CreateLogger("Orders");
logger.LogError(exception, "order {Id} failed", id);
```

### Java (java.util.logging)

`LumiLog.java`와 `LumiLogHandler.java`를 함께 넣습니다.

```java
Logger.getLogger("").addHandler(new LumiLogHandler("MyApp"));   // 루트 로거: 모든 로거가 대상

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

`NewHandler`의 두 번째 인자는 남길 최소 레벨입니다. `nil`이면 INFO부터 남깁니다.

### Node.js (console)

```javascript
lumilog.start("MyApp");
lumilog.captureConsole();

console.warn("order %s is late", id);
```

`console.debug`, `log`, `info`, `warn`, `error`가 원래 가던 곳에도 그대로 나갑니다.

## 샘플 프로그램

저장소의 `samples` 폴더에 언어마다 바로 돌려 볼 수 있는 프로그램이 있습니다. 뷰어를 띄워 놓고 실행하면 로그가 들어옵니다. 빌드와 실행 방법은 [samples/README.md](../samples/README.md)에 있습니다.

## 공통 동작

여덟 클라이언트는 같은 방식으로 동작합니다.

- 로그를 남기는 스레드는 항목을 큐에 넣기만 합니다. JSON으로 바꿔 보내는 일은 뒤 스레드가 합니다.
- 큐는 5만 건까지 담습니다. 넘치면 오래된 것부터 버리고, 버린 건수를 다음 묶음에 적어 보냅니다. 뷰어는 그 자리에 경고 줄을 넣습니다.
- 한 번에 500건까지 묶어 보냅니다. 묶음이 크면 파이프는 256KB, UDP는 48KB에서 나눕니다.
- 뷰어가 떠 있지 않으면 1초마다 다시 붙어 봅니다. 뷰어가 없어도 프로그램은 멈추지 않습니다.
- `Start`를 부르기 전에 남긴 로그는 버려집니다.
- `Stop`을 부르지 않고 끝내면 큐에 남은 것은 보내지 못합니다.

## 보낼 곳 바꾸기

기본은 같은 PC의 파이프 `LumiLogRelay`입니다. 환경 변수 `LUMI_LOG_RELAY`로 바꿀 수 있고 다시 빌드할 필요는 없습니다.

```
LUMI_LOG_RELAY=pipe://이름
LUMI_LOG_RELAY=udp://192.168.0.10:51515
```

| 방식 | 쓰는 때 | 알아 둘 점 |
|---|---|---|
| 파이프 | 같은 PC, Windows | 뷰어가 받지 못하면 보내는 쪽이 압니다. 그동안 큐에 쌓아 두었다가 다시 붙으면 보냅니다 |
| UDP | 다른 PC, 또는 Windows가 아닌 곳 | 받았는지 알 수 없습니다. 뷰어가 꺼져 있으면 그 사이의 로그는 사라집니다 |

다른 PC에서 받으려면 뷰어의 **도구 > 옵션**에서 **다른 PC에서도 받기**를 켭니다. **받을 PC의 주소**를 적어 두면 그 주소에서 온 것만 받습니다.

## 민감 정보 가리기

비밀번호나 토큰 같은 값이 로그에 섞여 나가지 않게, 보내기 전에 별표로 바꿀 수 있습니다. 가리는 일은 보내는 프로그램 안에서 끝나므로 가려진 값은 파이프나 네트워크로 나가지 않고 뷰어의 보관 파일에도 남지 않습니다.

기본은 꺼져 있습니다. 환경 변수로 켜거나 코드에서 켭니다.

```
LUMI_LOG_MASK=1
```

| 언어 | 켜기 | 글 하나만 가려 보기 |
|---|---|---|
| C# | `LumiLog.Mask();` | `LumiLog.MaskText(text)` |
| Java | `LumiLog.mask(true);` | `LumiLog.maskText(text)` |
| Rust | `lumilog::mask(true);` | `lumilog::mask_text(text)` |
| Delphi | `LumiLogMask;` | `LumiLogMaskText(Text)` |
| Python | `lumilog.mask()` | `lumilog.mask_text(text)` |
| Node.js | `lumilog.mask();` | `lumilog.maskText(text)` |
| Go | `lumilog.Mask(true)` | `lumilog.MaskText(text)` |
| C++ | `lumilog::mask();` | `lumilog::mask_text(text)` |

메시지와 상세에 적용됩니다. 바이너리 상세는 건드리지 않습니다.

| 가리는 것 | 보기 | 보낸 모양 |
|---|---|---|
| JWT | `eyJhbGciOi….eyJzdWIi….abcDEF` | `****` |
| `Bearer`, `Basic` 뒤의 값 | `Basic dXNlcjpwYXNzd29yZA==` | `Basic ****` |
| 이름이 비밀번호·토큰·키인 값 | `password=hunter2`, `"api_key": "AKIA…"` | `password=****`, `"api_key": "****"` |
| 이메일 주소 | `hong.gildong@example.co.kr` | `h***@example.co.kr` |
| 주민등록번호 | `900101-1234567` | `900101-1******` |
| 카드 번호 | `1234-5678-9012-3456` | `****-****-****-3456` |
| 휴대전화 번호 | `010-1234-5678` | `010-****-5678` |

이름으로 가리는 값은 이름에 `password`, `passwd`, `pwd`, `secret`, `token`, `api_key`, `access_key`, `private_key`, `authorization`, `credential`이 들어가고 바로 뒤에 `:`나 `=`가 오는 것입니다. 대소문자는 가리지 않습니다.

모양으로 찾는 방식이라 빠지는 것이 있습니다. 위 표에 없는 모양의 비밀은 그대로 나가고, `tokens=120`처럼 비밀이 아닌 값이 가려지기도 합니다. 꼭 숨겨야 하는 값은 처음부터 로그에 쓰지 않는 것이 맞습니다. 모든 클라이언트가 같은 규칙을 쓰며 시험 사례는 [mask-cases.tsv](mask-cases.tsv)에 있습니다.

## 상세 내용 보내기

메시지에 상세 내용을 따로 붙일 수 있습니다. 뷰어 아래쪽 상세 창에 나오고 종류에 맞춰 색을 입히거나 정리해서 보여 줍니다.

| `detailType` | 뷰어가 보여 주는 방식 |
|---|---|
| `json` | 들여쓰기해서 정리하고 색을 입힙니다 |
| `xml` `html` `sql` `yaml` | 색을 입힙니다 |
| `text` | 그대로 보여 줍니다 |
| `binary` | 헥스 뷰어로 보여 줍니다. `detail`은 Base64여야 합니다 |

객체를 보내려면 그 언어의 JSON 변환기로 문자열을 만들어 넘깁니다.

```csharp
var order = new { Id = "20261225-0032", Total = 48000 };
LumiLog.Log(LumiLog.Information, "order", "created",
    System.Text.Json.JsonSerializer.Serialize(order), "json");
```

Python, Node.js, Go에는 값을 바로 넘기는 `log_object`(`logObject`, `LogObject`)가 있습니다.

바이너리는 `LogBytes`(`logBytes`, `log_bytes`, `LumiLogBytes`)로 보냅니다. Base64 변환은 클라이언트가 합니다.

```java
LumiLog.logBytes(LumiLog.DEBUG, "packet", "received 64 bytes", buffer);
```

## 직접 보내기

위에 없는 언어에서는 JSON 한 덩어리를 파이프에 쓰거나 UDP로 보내면 됩니다. 전체 규약은 [PROTOCOL.md](PROTOCOL.md)에 있고 요점은 두 가지입니다.

- 파이프는 **쓰기 한 번이 메시지 하나**입니다. JSON 하나를 나누지 말고 한 번에 씁니다.
- UDP는 **데이터그램 하나가 메시지 하나**입니다. 64KB를 넘지 않게 합니다.

아래 예제는 규약을 가장 작은 형태로 보여 줍니다. 큐와 재연결이 없습니다. Python과 Node.js에는 준비된 클라이언트가 있으니 실제 프로그램에서는 그것을 쓰세요. 로그가 많거나 로그를 보내느라 프로그램이 느려지면 안 될 때는 준비된 클라이언트처럼 큐와 뒤 스레드를 두세요.

### Python (파이프)

```python
import datetime, json, os

pipe = open(r"\\.\pipe\LumiLogRelay", "wb", buffering=0)   # buffering=0: 쓰기 한 번이 메시지 하나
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

세 예제 모두 뷰어에 들어오는 것을 확인했습니다.

### 그 밖의 언어

같은 순서로 만들면 됩니다.

1. 파이프를 파일처럼 쓰기로 열거나 UDP 소켓을 만듭니다.
2. (선택) `hello` 메시지를 한 번 보냅니다. 보내지 않아도 `batch`의 `app`과 `pid`로 프로그램이 구분됩니다.
3. 로그를 `batch` 메시지의 `items`에 담아 UTF-8 JSON으로 보냅니다.
4. `seq`는 1부터 하나씩 올리고 `time`은 시간대를 붙인 ISO 8601로 적습니다.

## 문제가 생겼을 때

| 증상 | 확인할 것 |
|---|---|
| 뷰어에 아무것도 안 나옵니다 | 뷰어가 받는 중인지(툴바의 받기 단추), 보내는 쪽과 뷰어의 파이프 이름이나 포트가 같은지 봅니다. 상태줄 오른쪽에 뷰어가 듣는 곳이 나옵니다 |
| 다른 PC에서 보낸 것이 안 옵니다 | 옵션의 **다른 PC에서도 받기**, **받을 PC의 주소**, 방화벽의 UDP 포트를 봅니다 |
| 일부만 옵니다 | "버린 건수" 경고 줄이 있으면 큐가 넘친 것입니다. UDP라면 묶음이 64KB를 넘지 않았는지 봅니다 |
| 시각이 어긋납니다 | `time`에 시간대(`+09:00`이나 `Z`)가 붙어 있는지 봅니다. 없으면 뷰어가 받은 시각을 씁니다 |
| 한글이 깨집니다 | UTF-8로 보내는지 봅니다 |
| 프로그램을 끝낼 때 마지막 로그가 없습니다 | 끝내기 전에 `Stop`을 불렀는지 봅니다 |
