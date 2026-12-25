# lumiLog

프로그램이 보내는 로그(`System.Log`)를 받아서 보여 주는 뷰어.

## 프로그램 쪽

```pascal
uses System.Log, System.Log.Relay;

TLogRelay.Install;                       // 같은 PC: 이름 있는 파이프
TLog.Instance.LogDir := 'logs';          // 파일로도 남길 때
TLog.Instance.Info('시작', 'app');
```

받는 곳은 다시 빌드하지 않고 환경 변수로 바꾼다: `LUMI_LOG_RELAY=udp://192.168.0.10:51515`, `LUMI_LOG_RELAY=pipe://이름`.

로그를 남기는 스레드는 항목을 큐에 넣기만 한다. JSON 변환과 전송은 중계 스레드가 하고, 뷰어가 느리거나 없으면 그 큐에서 오래된 것부터 버린다(버린 건수는 뷰어에 표시).

## 뷰어

```
lumiLog [파일.log ...] [--pipe=이름] [--udp=포트] [--udp-any] [--no-pipe] [--no-udp]
```

- 파이프 `LumiLogRelay`, UDP 51515(이 PC 만)를 연다. 다른 PC 의 로그는 **받기 > 다른 PC에서도 받기**.
- 로그 파일(`yyyymmdd.log`)은 열거나 끌어다 놓으면 끝을 따라가며 읽는다.
- 프로그램·레벨·태그·검색으로 거르고, 줄을 고르면 아래 창에 상세(JSON 은 들여쓰기, 바이너리는 헥스)가 보인다.
- **검색**은 맞는 줄만 남기고 맞는 글자를 표시한다(Ctrl+F 로 칸에 간다). F3·Shift+F3 은 다음·이전 줄. 아래 식을 쓴다.
- **검색**에서 Enter(Ctrl+R)는 결과 내 재검색: 지금 검색을 굳히고, 다음 검색은 그 결과 안에서만 한다. Esc 는 마지막 것부터 푼다(Ctrl+Shift+R 은 전부).

| 식 | 뜻 |
|---|---|
| `timeout error` | 둘 다 (띄어쓰기는 AND) |
| `timeout OR refused`, `timeout \| refused` | 둘 중 하나 |
| `error NOT retry`, `error -retry`, `error !retry` | 앞의 것은 있고 뒤의 것은 없음 |
| `(db OR http) error` | 괄호로 묶기 |
| `"connection reset"` | 따옴표 안은 한 덩어리 (and·or·not 을 낱말로 찾을 때도) |

NOT, AND, OR 순서로 묶이고 대소문자는 가리지 않는다.

- **검색**은 메시지·태그·상세에서 찾는다.
- **보기 > 범위**: 전체 / 지금부터 / 5분 전부터 / 1시간 전부터 / 오늘. 고른 때의 시각으로 고정된다.
- **파일 > 고른 프로그램 닫기**(Ctrl+W): "프로그램"에서 고른 것을 목록에서 뺀다. 파일이면 따라 읽기를 멈춘다.
- **보이는 로그 저장**은 로그 파일 형식으로, 상세까지 남긴다.
- 책갈피: 줄에서 Ctrl+Shift+숫자로 켜고 끄고, Ctrl+숫자로 간다. F2 는 다음 책갈피.

## 옵션

**도구 > 옵션**: 언어(Windows 설정에 따름 / 한국어 / English, 바로 바뀐다), 파이프 이름, UDP 포트, 다른 PC 에서도 받기, 받을 PC 의 주소, 받은 로그 보관과 기간, 보관할 건수·용량, 목록에 올릴 건수.

- **받을 PC 의 주소**: 다른 PC 에서도 받을 때, 여기 적은 주소의 것만 받는다. 주소 전체(`10.1.2.3`)나 앞부분(`192.168.0.`)을 쉼표나 공백으로 나눠 적는다. 비우면 모두 받는다. 이 PC 의 것은 늘 받는다.
- 명령줄로 준 `--pipe=`·`--udp=` 는 그 실행 동안 옵션보다 앞선다.

## 한 번만 실행

뷰어가 떠 있을 때 다시 실행하면 새로 뜨지 않고, 명령줄의 파일을 떠 있는 뷰어가 연다. 따로 하나 더 띄우려면 `--new` 를 주거나 `--pipe=`·`--udp=` 로 다른 곳을 듣게 한다.

## 시험

`lumi tests ..\lumiLog\tests\unit\LogTests.lumiproj` (lumi 폴더에서): 검색 식, 로그 파일의 줄, 디스크 저장소, 받을 주소.

## 다른 언어에서 보내기

C#·Java·Rust·Delphi 용 클라이언트(파일 하나씩, 의존성 없음)와 규약은 [`clients/PROTOCOL.md`](clients/PROTOCOL.md).

## 보관

받은 로그의 메시지와 상세는 디스크의 임시 파일(`%LOCALAPPDATA%\lumiLog\Cache\spool`)에 쓰고, 메모리에는 줄마다 32바이트(시각·레벨·태그·파일 위치)만 둔다. 목록에는 걸러진 것 중 최근 것만 올리고(긴 메시지는 앞 400자), 줄을 고르면 전체를 파일에서 읽는다. 레벨·프로그램·내용 검색은 보관한 전체에서 찾는다. 임시 파일은 끝낼 때 지운다.

`%APPDATA%\lumiLog\settings.json` 에서 바꿀 수 있다: `MaxStored`(보관 건수, 기본 2000000), `MaxStoredMB`(디스크, 기본 2048), `MaxShown`(목록에 올리는 건수, 기본 200000).

프로그램이 보낸 로그(파이프·UDP)는 따로 프로그램별·날짜별 파일로도 남긴다: `%LOCALAPPDATA%\lumiLog\received\<프로그램>\yyyymmdd.log`. 프로그램의 로그 파일과 같은 형식이고, **파일 > 이전 로그 열기**(Ctrl+Shift+O)로 다시 불러온다. 30일이 지난 것은 지운다(`KeepDays`, 0 이면 지우지 않음. `KeepReceived` 를 false 로 두면 남기지 않음).

## 빌드

```powershell
cd E:\ide\lumi
.\bin\lumi.exe build ..\lumiLog\lumiLog.lumiproj
.\bin\lumi.exe build ..\lumiLog\tests\sender\LogSender.lumiproj   # 시험용 송신기
```
