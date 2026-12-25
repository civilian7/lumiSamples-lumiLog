# lumiLog 에 로그 보내기 (다른 언어에서)

lumi 로 만든 프로그램은 `TLogRelay.Install` 한 줄이면 된다. 다른 언어에서는 아래 규약대로 보내거나, 이 폴더의 작은 클라이언트를 가져다 쓴다(의존성 없음, 파일 하나씩).

| 언어 | 파일 | 쓰는 법 |
|---|---|---|
| C# | `csharp/LumiLog.cs` | `LumiLog.Start("MyApp"); LumiLog.Info("db", "connected");` |
| Java | `java/LumiLog.java` | `LumiLog.start("MyApp"); LumiLog.info("db", "connected");` |
| Rust | `rust/lumilog.rs` | `lumilog::start("MyApp"); lumilog::info("db", "connected");` |
| Delphi | `delphi/LumiLogClient.pas` | `LumiLogStart('MyApp'); LumiLogInfo('db', 'connected');` |

넷 다 같은 방식이다: 로그를 남기는 스레드는 큐에 넣기만 하고, 뒤 스레드가 묶어서 보낸다. 뷰어가 없으면 1초마다 다시 붙어 보고, 큐(5만 건)가 넘치면 오래된 것부터 버리며 버린 건수를 다음 묶음에 적는다. 끝낼 때 `Stop`(`stop`)을 부르면 남은 것을 보내고 끝난다.

보낼 곳은 환경 변수 `LUMI_LOG_RELAY` 로 바꾼다: `pipe://이름`(기본 `pipe://LumiLogRelay`), `udp://호스트:포트`(뷰어의 기본 포트 51515).

## 규약

**전송**
- 이름 있는 파이프 `\\.\pipe\LumiLogRelay` (같은 PC, Windows). 메시지 방식 파이프라 **쓰기 한 번이 메시지 하나**다. 파일처럼 열어(읽기·쓰기 또는 쓰기) JSON 하나를 한 번에 쓴다.
- UDP 포트 51515. **데이터그램 하나가 메시지 하나**다. 64KB 를 넘지 않게 묶음을 나눈다(클라이언트들은 UTF-8 48KB 에서 끊는다).

**메시지** — UTF-8 JSON 객체 하나.

처음 붙을 때(파이프) 또는 시작할 때(UDP):
```json
{"type":"hello","app":"MyApp","pid":1234,"exe":"C:\\apps\\MyApp.exe"}
```

로그 묶음:
```json
{"type":"batch","app":"MyApp","pid":1234,"dropped":0,"items":[
  {"seq":1,"time":"2026-12-25T09:05:28.948+09:00","level":2,"tag":"db","text":"connected"},
  {"seq":2,"time":"2026-12-25T09:05:29.012+09:00","level":4,"tag":"http","text":"request failed",
   "detail":"{\"status\":500}","detailType":"json"}
]}
```

| 이름 | 뜻 |
|---|---|
| `app`, `pid` | 뷰어의 "프로그램" 목록에 `app (pid)` 로 나온다 |
| `dropped` | 앞 묶음 뒤로 보내지 못하고 버린 건수. 0 보다 크면 뷰어가 경고 줄을 넣는다 |
| `time` | ISO 8601. 시간대가 붙어 있으면 뷰어가 제 PC 의 시각으로 바꾼다. 없으면 받은 시각 |
| `level` | 0 TRACE, 1 DEBUG, 2 INFO, 3 WARN, 4 ERROR, 5 FATAL |
| `tag` | 분류. 비워도 된다 |
| `text` | 메시지 |
| `detail` | (선택) 상세. 뷰어의 상세 창에 나온다 |
| `detailType` | (선택) `json` `xml` `html` `sql` `yaml` `text`, 또는 `binary`(이때 `detail` 은 Base64) |

객체를 보내려면 그 언어의 JSON 변환기로 문자열을 만들어 `detail` 에 넣고 `detailType` 을 `json` 으로 한다.
