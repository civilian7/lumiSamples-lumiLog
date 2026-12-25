# lumiLog

한국어 | [English](README.en.md)

![lumiLog](docs/images/lumilog.png)

프로그램이 보내는 로그를 받아서 보여 주는 Windows용 로그 뷰어입니다. [lumiStudio](https://lumistudio.dev)로 만들었습니다.

로그를 화면에 그리고 검색하는 일을 프로그램 밖으로 꺼내려고 만들었습니다. 프로그램은 로그를 큐에 넣기만 합니다. 보여 주고 찾고 보관하는 일은 뷰어가 맡습니다. 뷰어가 느리거나 꺼져 있어도 프로그램은 멈추지 않습니다.

## 할 수 있는 일

- 같은 PC의 프로그램이 보내는 로그를 이름 있는 파이프로, 다른 PC의 로그를 UDP로 받습니다.
- 로그 파일을 열면 끝을 따라가며 읽습니다.
- 여러 프로그램의 로그를 한 목록에서 보고 출처·레벨·태그·검색어로 거릅니다. 줄마다 누가 보냈는지 출처 열에 나옵니다.
- 검색에 AND, OR, NOT, 괄호, 따옴표, 정규식을 쓸 수 있고 결과 안에서 다시 검색할 수 있습니다.
- 오류가 들어오면 작업 표시줄에서 알립니다. 정해 둔 단어에 색을 입히고 자주 쓰는 필터를 이름 붙여 저장합니다.
- 줄을 고르면 상세 창에 전체 내용이 나옵니다. JSON은 들여 쓰고 색을 입히며 바이너리는 헥스로 보여 줍니다.
- 받은 로그를 프로그램별·날짜별 파일로 보관하고 나중에 다시 불러옵니다.
- 수백만 건을 받아도 메모리를 많이 쓰지 않습니다. 내용은 디스크에 두고 필요할 때 읽습니다.
- 한국어와 영어, 밝은 테마와 어두운 테마를 지원합니다.
- lumi가 아닌 언어(C#, Java, Rust, Delphi, Python, Node.js, Go, C++)에서도 로그를 보낼 수 있습니다.

## 설치

[릴리스 페이지](https://github.com/civilian7/lumiSamples-lumiLog/releases/latest)에서 받습니다. Windows 10 이상의 64비트용입니다.

| 파일 | 쓰는 법 |
|---|---|
| `lumiLog-setup-버전.exe` | 설치 파일입니다. 실행하면 설치하고 시작 메뉴에 등록합니다 |
| `lumiLog-버전.zip` | 압축을 풀고 `lumiLog.exe`를 실행합니다. 설치하지 않고 씁니다 |

> **아직 코드 서명이 없습니다.** 처음 실행할 때 Windows가 "Windows의 PC 보호" 경고를 보일 수 있습니다. **추가 정보**를 누른 뒤 **실행**을 누르면 됩니다. 브라우저가 내려받기를 막으면 **유지**를 고릅니다. 서명은 인증서가 준비되는 대로 넣을 예정입니다.

새 버전이 나오면 제목 표시줄의 버전 표시가 깜빡입니다. 누르면 업데이트할 수 있고 **도움말 > 업데이트 확인**으로 직접 확인할 수도 있습니다.

## 로그 보내기

### lumi 프로그램

```pascal
uses System.Log, System.Log.Relay;

TLogRelay.Install;                       // 같은 PC의 뷰어로 보냅니다
TLog.Instance.Info('시작', 'app');
```

보낼 곳은 환경 변수로 바꾸므로 다시 빌드할 필요가 없습니다.

```
LUMI_LOG_RELAY=pipe://이름
LUMI_LOG_RELAY=udp://192.168.0.10:51515
```

로그를 남기는 스레드는 항목을 큐에 넣기만 합니다. JSON으로 바꾸고 보내는 일은 뒤 스레드가 합니다. 뷰어가 없거나 느려서 큐(5만 건)가 차면 오래된 것부터 버리고 버린 건수를 뷰어에 알립니다.

환경 변수 `LUMI_LOG_MASK=1`을 주거나 옵션의 `Mask`를 켜면 비밀번호, 토큰, 이메일 주소 같은 값을 보내기 전에 별표로 바꿉니다. 기본은 꺼져 있습니다. 가리는 규칙은 다른 언어 클라이언트와 같고 [clients/README.md](clients/README.md#민감-정보-가리기)에 있습니다.

```pascal
var Options := TLogRelayOptions.Default;
Options.Mask := True;
TLogRelay.Install('app', Options);

var Line := TLogRelay.MaskText('password=hunter2');   // 'password=****'
```

### 다른 언어

`clients` 폴더에 언어마다 파일이 하나씩 있습니다. 외부 라이브러리가 필요 없어서 프로젝트에 파일만 넣으면 됩니다.

| 언어 | 파일 | 쓰는 법 |
|---|---|---|
| C# | `clients/csharp/LumiLog.cs` | `LumiLog.Start("MyApp"); LumiLog.Info("db", "connected");` |
| Java | `clients/java/LumiLog.java` | `LumiLog.start("MyApp"); LumiLog.info("db", "connected");` |
| Rust | `clients/rust/lumilog.rs` | `lumilog::start("MyApp"); lumilog::info("db", "connected");` |
| Delphi | `clients/delphi/LumiLogClient.pas` | `LumiLogStart('MyApp'); LumiLogInfo('db', 'connected');` |
| Python | `clients/python/lumilog.py` | `lumilog.start("MyApp"); lumilog.info("db", "connected")` |
| Node.js | `clients/nodejs/lumilog.js` | `lumilog.start("MyApp"); lumilog.info("db", "connected");` |
| Go | `clients/go/lumilog` | `lumilog.Start("MyApp"); lumilog.Info("db", "connected")` |
| C++ | `clients/cpp/lumilog.h` | `lumilog::start("MyApp"); lumilog::info("db", "connected");` |

동작은 lumi 쪽과 같습니다. 큐에 넣고 뒤 스레드가 묶어서 보냅니다. 뷰어가 없으면 1초마다 다시 붙습니다. 프로그램을 끝낼 때 `Stop`을 부르면 남은 것을 보내고 끝납니다.

이미 로깅 라이브러리를 쓰는 프로그램은 코드를 고치지 않고 핸들러만 등록하면 됩니다. C#의 `ILogger`, Java의 `java.util.logging`, Python의 `logging`, Go의 `log/slog`, Node.js의 `console`에 연결할 수 있습니다.

환경 변수 `LUMI_LOG_MASK=1`을 주면 비밀번호, 토큰, 이메일 주소 같은 값을 보내기 전에 별표로 바꿉니다. 가리는 규칙은 [clients/README.md](clients/README.md#민감-정보-가리기)에 있습니다.

언어별 사용법과 상세 내용(JSON, 바이너리) 보내기, 문제 해결은 [clients/README.md](clients/README.md)에 있습니다. 바로 돌려 볼 수 있는 프로그램은 [samples](samples/README.md) 폴더에 있습니다.

이 밖의 언어에서는 JSON 한 덩어리를 파이프에 쓰거나 UDP로 보내면 됩니다. 가장 작은 예제가 같은 문서에 있고 형식은 [clients/PROTOCOL.md](clients/PROTOCOL.md)에 있습니다.

## 뷰어 쓰기

```
lumiLog [파일.log ...] [--pipe=이름] [--udp=포트] [--udp-any] [--no-pipe] [--no-udp] [--new]
```

| 옵션 | 뜻 |
|---|---|
| `--pipe=이름` | 받을 파이프의 이름 (기본 `LumiLogRelay`) |
| `--udp=포트` | 받을 UDP 포트 (기본 51515) |
| `--udp-any` | 다른 PC에서 보낸 것도 받기 |
| `--no-pipe`, `--no-udp` | 파이프나 UDP로 받지 않기 |
| `--new` | 이미 떠 있는 뷰어와 따로 하나 더 띄우기 |

뷰어가 떠 있을 때 다시 실행하면 새 창이 뜨지 않고 명령줄에 적은 파일은 떠 있는 뷰어가 엽니다. `--new`를 주거나 `--pipe=`, `--udp=`로 다른 곳을 듣게 하면 따로 뜹니다.

### 받기

- 처음에는 파이프 `LumiLogRelay`와 UDP 51515를 엽니다. UDP는 이 PC에서 보낸 것만 받습니다.
- 다른 PC의 로그를 받으려면 **받기 > 다른 PC에서도 받기**를 켭니다. 옵션의 **받을 PC의 주소**에 주소(`10.1.2.3`)나 앞부분(`192.168.0.`)을 적으면 그 PC의 것만 받습니다.
- 로그 파일은 **파일 > 로그 파일 열기**로 열거나 창에 끌어다 놓습니다.
- 왼쪽 위의 단추로 듣기를 잠시 멈춥니다. 멈춘 동안 들어온 로그도 보관되고 다시 누르면 목록에 나옵니다.
- 그 옆의 핀 단추는 위치 고정입니다. 켜 두면 새 로그가 들어와도 보던 자리가 움직이지 않습니다.
- 이어지는 단추는 자주 쓰는 명령입니다. 로그 파일 열기, 보이는 로그 저장, 모두 지우기, 최신 로그를 위에, 상세 창, 저장한 필터, 필터 지우기, 옵션 순서입니다.
- UDP로 보낸 로그가 오는 길에 빠지면 번호가 건너뛴 만큼 `N건이 유실되었습니다` 줄이 들어갑니다.
- UDP에는 인증이 없습니다. 다른 PC에서도 받기를 켜면 포트에 닿는 누구나 로그를 보낼 수 있으니 **받을 PC의 주소**로 범위를 좁혀 두세요.
- ERROR 이상인 로그가 들어왔는데 뷰어가 뒤에 있으면 작업 표시줄 단추가 깜빡입니다. 옵션에서 WARNING 이상으로 넓히거나 끌 수 있고 소리도 켤 수 있습니다.

### 거르기와 검색

- **레벨, 출처, 태그**: 목록 머리글의 ▼를 눌러 엑셀처럼 고릅니다. Ctrl+W는 고른 줄의 출처를 목록에서 뺍니다.
- **보기 > 범위**: 전체, 지금부터, 5분 전부터, 1시간 전부터, 오늘.
- **검색**: 메시지, 태그, 상세에서 찾습니다. 맞는 줄만 남고 맞는 글자가 표시됩니다. Ctrl+F로 검색 칸에 가고 F3과 Shift+F3으로 다음 줄과 이전 줄로 옮깁니다.

| 검색 식 | 뜻 |
|---|---|
| `timeout error` | 둘 다 있음 (띄어쓰기는 AND) |
| `timeout OR refused`, `timeout \| refused` | 둘 중 하나 |
| `error NOT retry`, `error -retry`, `error !retry` | 앞의 것은 있고 뒤의 것은 없음 |
| `(db OR http) error` | 괄호로 묶기 |
| `"connection reset"` | 따옴표 안은 한 덩어리 |
| `/time(out\|d out)/` | 빗금 사이는 정규식 |

NOT, AND, OR 순서로 묶이고 대소문자는 가리지 않습니다.

검색 칸에서 Enter(Ctrl+R)를 누르면 지금 검색이 고정되고 다음 검색은 그 결과 안에서만 합니다. Esc는 마지막에 고정한 것부터 풀고 Ctrl+Shift+R은 모두 풉니다.

- **저장한 필터**: **보기 > 저장한 필터**(Ctrl+Shift+F)에서 지금의 출처·레벨·태그·검색을 이름 붙여 저장하고 다시 부릅니다.
- **오류와 경고 건수**: 상태 표시줄의 `오류 N`, `경고 N`을 누르면 그 레벨 이상만 남고 다시 누르면 풀립니다.
- **후원**: 상태 표시줄 오른쪽 끝의 `♥ 후원`을 누르면 GitHub Sponsors 페이지가 브라우저로 열립니다.
- **강조**: 옵션의 **강조**에 단어나 `/정규식/`을 적고 색을 고르면 메시지의 그 부분에 색이 입혀집니다. 여섯 개까지 둡니다.

### 상세 창

줄을 고르면 아래 창에 시각, 레벨, 출처, 태그, 메시지와 상세가 나옵니다. 첫 줄 끝의 `+867 ms`는 목록에서 바로 앞 줄과의 시간 차입니다. 여러 줄을 고르면 상태 표시줄에 줄 수와 처음부터 끝까지의 간격이 나옵니다.

- 메시지나 상세가 JSON이면 들여 써서 보여 줍니다. XML, HTML, SQL, YAML에도 색을 입힙니다.
- 바이너리 상세와 제어 문자가 섞인 메시지는 헥스로 보여 줍니다.
- 툴바에서 복사(전체, 메시지, 상세), 파일로 저장, 줄 바꿈, 원본 보기, 헥스 보기를 고릅니다.

### 열과 책갈피

- **보기 > 열**에서 날짜, 시각, 레벨, 출처, 태그 열을 켜고 끕니다. 출처 열에는 로그를 보낸 프로그램이나 파일의 이름이 나옵니다.
- 줄에서 Ctrl+Shift+숫자로 책갈피를 켜고 끄며 Ctrl+숫자로 그 줄에 갑니다. F2는 다음 책갈피입니다.

### 오른쪽 단추 메뉴

- **로그 줄**: 복사, 메시지만 복사, 그 줄의 레벨만 또는 그 레벨 이상 보기, 그 출처나 태그만 보기와 숨기기.
- **열 머리글**: 그 열의 필터, 열 켜고 끄기, 필터 지우기.
- **상세 창**: 전체·메시지·상세 복사, 파일로 저장, 줄 바꿈, 원본, 헥스.
- **상태 표시줄**: 오류만 또는 경고 이상 보기, 일시 정지, 자동 스크롤, 옵션.
- **필터 줄**: 결과 내 재검색, 검색 조건 지우기, 저장한 필터.

### 저장과 보관

- **파일 > 보이는 로그 저장**은 지금 목록에 보이는 것을 로그 파일 형식으로 저장합니다. 상세도 들어갑니다.
- 파이프와 UDP로 받은 로그는 `%LOCALAPPDATA%\lumiLog\received\<프로그램>\yyyymmdd.log`에 따로 남습니다. **파일 > 이전 로그 열기**(Ctrl+Shift+O)에서 프로그램과 날짜를 골라 다시 봅니다. 30일이 지난 파일은 지웁니다.

### 옵션

**도구 > 옵션**에서 바꿉니다. 왼쪽에서 분류를 고르면 오른쪽에 그 항목이 나옵니다.

| 분류 | 항목 | 기본값 |
|---|---|---|
| 일반 | 언어, 테마 | Windows 설정에 따름 |
| | 새 버전 자동 확인 | 켜짐 |
| | 작업 표시줄 알림, 소리도 내기 | ERROR 이상, 꺼짐 |
| 목록 | 새 로그를 따라 스크롤 | 켜짐 |
| | 최신 로그를 위에 | 꺼짐 |
| | 날짜·시각·레벨·출처·태그 열 | 날짜 열만 꺼짐 |
| | 줄 번호, 줄 사이 구분선 | 꺼짐 |
| 표시 | 시각 형식 | `14:03:27.123` |
| | 날짜 형식 | `2026-12-25` |
| | 글자 크기 | 기본 |
| | 메시지 표시 길이 | 400자 (목록에 보이는 길이, 상세 창에는 전부 나옴) |
| | 상세 창 보이기, 줄 바꿈, JSON을 여러 줄로 정리 | 켜짐, 꺼짐, 켜짐 |
| 강조 | 단어나 `/정규식/`과 색, 여섯 줄 | 비어 있음 |
| 받기 | 파이프로 받기, 파이프 이름 | 켜짐, `LumiLogRelay` |
| | UDP로 받기, UDP 포트 | 켜짐, 51515 |
| | 다른 PC에서도 받기, 받을 PC의 주소 | 꺼짐, 비어 있음 |
| 보관 | 받은 로그를 파일로 보관, 보관 기간 | 켜짐, 30일 (0은 지우지 않음) |
| | 보관할 로그, 보관 용량 | 200만 건, 2048MB |

**확인**을 누르면 바로 적용됩니다. **기본값**은 보이는 분류의 칸을 처음 값으로 돌려놓습니다. 옵션 창은 Ctrl+,로도 엽니다. **최신 로그를 위에**를 켜면 목록도 최신 것부터 채웁니다.

언어와 테마는 제목 표시줄의 단추로도 바꿀 수 있습니다. 설정은 `%APPDATA%\lumiLog\settings.json`에 저장됩니다. 명령줄의 `--pipe=`와 `--udp=`는 그 실행 동안 옵션보다 앞섭니다.

## 많은 로그를 다루는 방식

받은 로그의 메시지와 상세는 디스크의 임시 파일(`%LOCALAPPDATA%\lumiLog\Cache\spool`)에 씁니다. 메모리에는 줄마다 32바이트(시각, 레벨, 태그, 파일 위치)만 둡니다. 목록은 화면에 보이는 줄만 파일에서 읽어 그립니다. 그래서 거른 결과를 건수 제한 없이 모두 보여 주고 줄을 고르면 전체 내용을 읽어 옵니다. 레벨, 출처, 태그, 검색은 보관한 전체에서 찾습니다.

보관 한도를 넘으면 오래된 것부터 버립니다. 임시 파일은 뷰어를 끝낼 때 지웁니다.

## 빌드

lumiStudio가 필요합니다. 이 저장소를 lumiStudio 체크아웃(`lumi`) 옆에 받습니다.

```
E:\ide\lumi        lumiStudio
E:\ide\lumiLog     이 저장소
```

```powershell
cd E:\ide\lumi
.\bin\lumi.exe build ..\lumiLog\lumiLog.lumiproj
.\bin\lumi.exe tests ..\lumiLog\tests\unit\LogTests.lumiproj          # 단위 시험
.\bin\lumi.exe build ..\lumiLog\tests\sender\LogSender.lumiproj      # 시험용 송신기
```

실행 파일은 `bin\lumiLog.exe`에 생깁니다.

| 폴더 | 내용 |
|---|---|
| `src` | 뷰어 |
| `clients` | 다른 언어용 송신 클라이언트와 규약 |
| `samples` | 언어별 샘플 프로그램 |
| `launcher` | 업데이트를 받아 바꿔 주는 런처 |
| `tests\unit` | 단위 시험 (검색 식, 로그 파일의 줄, 디스크 저장소, 받을 주소) |
| `tests\sender` | 시험용 송신기 |

## 후원

lumiLog는 무료이고 소스를 공개합니다. 도움이 되었다면 후원으로 응원해 주세요. 후원금은 lumiLog와 다른 오픈소스 프로젝트를 계속 만들고 고치는 데 씁니다.

[♥ GitHub Sponsors에서 후원하기](https://github.com/sponsors/civilian7) · [후원해 주신 분들](https://github.com/civilian7#후원해-주신-분들--sponsors)

## 라이선스

[MIT](LICENSE)
