# lumiLog

[한국어](README.md) | English

![lumiLog](docs/images/lumilog.png)

A log viewer for Windows that receives the logs programs send and shows them. Made with [lumiStudio](https://lumistudio.dev).

It was made to move the drawing and searching of logs out of the program. The program only puts its log entries in a queue; showing, searching and keeping them is the viewer's work. A slow viewer, or none at all, does not stop the program.

## What it does

- Receives the logs of programs on the same computer by a named pipe, and those of other computers by UDP.
- Follows a log file to its end as it grows.
- Shows the logs of several programs in one list, filtered by source, level, tag and search text. The source column says who sent each line.
- Searches with AND, OR, NOT, parentheses, quotation marks and regular expressions, and searches again within the results.
- Flashes the taskbar when an error comes in, colours the words you name, and keeps the filters you use often under names.
- Shows the whole entry in a detail pane: JSON laid out and coloured, binary data as hex.
- Keeps what it received in a file a day for each program, to be opened again later.
- Takes millions of entries without much memory: the texts stay on the disk and are read when needed.
- Korean and English, light and dark themes.
- Programs in other languages (C#, Java, Rust, Delphi, Python, Node.js, Go, C++) can send their logs too.

## Installing

Download it from the [releases page](https://github.com/civilian7/lumiSamples-lumiLog/releases/latest). It is for 64-bit Windows 10 or later.

| File | Use |
|---|---|
| `lumiLog-setup-version.exe` | The installer. It installs the viewer and adds it to the Start menu |
| `lumiLog-version.zip` | Unpack it and run `lumiLog.exe`. Nothing is installed |

> **The programs are not code-signed yet.** On the first run Windows may show the "Windows protected your PC" warning: choose **More info**, then **Run anyway**. If the browser holds the download back, choose **Keep**. They will be signed once the certificate is ready.

When a new version is out, the version shown in the title bar blinks. Click it to update, or check with **Help > Check for Updates**.

## Sending logs

### A lumi program

```pascal
uses System.Log, System.Log.Relay;

TLogRelay.Install;                       // to the viewer on the same computer
TLog.Instance.Info('started', 'app');
```

Where the logs go is changed by an environment variable, without building again.

```
LUMI_LOG_RELAY=pipe://name
LUMI_LOG_RELAY=udp://192.168.0.10:51515
```

The thread that logs only puts the entry in a queue. A background thread makes the JSON and sends it. When the queue (50,000 entries) is full because the viewer is slow or absent, the oldest entries are dropped and the viewer is told how many.

The environment variable `LUMI_LOG_MASK=1`, or `Mask` in the options, replaces values such as passwords, tokens and e-mail addresses by stars before they are sent. It is off by default. The rules are those of the clients for other languages: see [clients/README.en.md](clients/README.en.md#masking-sensitive-values).

```pascal
var Options := TLogRelayOptions.Default;
Options.Mask := True;
TLogRelay.Install('app', Options);

var Line := TLogRelay.MaskText('password=hunter2');   // 'password=****'
```

### Other languages

The `clients` folder has one file for each language. They need no library: add the file to your project.

| Language | File | Use |
|---|---|---|
| C# | `clients/csharp/LumiLog.cs` | `LumiLog.Start("MyApp"); LumiLog.Info("db", "connected");` |
| Java | `clients/java/LumiLog.java` | `LumiLog.start("MyApp"); LumiLog.info("db", "connected");` |
| Rust | `clients/rust/lumilog.rs` | `lumilog::start("MyApp"); lumilog::info("db", "connected");` |
| Delphi | `clients/delphi/LumiLogClient.pas` | `LumiLogStart('MyApp'); LumiLogInfo('db', 'connected');` |
| Python | `clients/python/lumilog.py` | `lumilog.start("MyApp"); lumilog.info("db", "connected")` |
| Node.js | `clients/nodejs/lumilog.js` | `lumilog.start("MyApp"); lumilog.info("db", "connected");` |
| Go | `clients/go/lumilog` | `lumilog.Start("MyApp"); lumilog.Info("db", "connected")` |
| C++ | `clients/cpp/lumilog.h` | `lumilog::start("MyApp"); lumilog::info("db", "connected");` |

They work as the lumi side does: a queue, a background thread that sends in batches, and a new attempt every second while there is no viewer. Call `Stop` when the program ends: it sends what is left.

A program that already uses a logging library needs no change in its code, only a handler: there is one for `ILogger` of C#, `java.util.logging`, `logging` of Python, `log/slog` of Go and `console` of Node.js.

With the environment variable `LUMI_LOG_MASK=1` they replace values such as passwords, tokens and e-mail addresses by stars before sending. The rules are in [clients/README.en.md](clients/README.en.md#masking-sensitive-values).

How to use each one, how to send a detail (JSON, binary) and what to check when nothing arrives are in [clients/README.en.md](clients/README.en.md). Programs ready to run are in the folder [samples](samples/README.en.md).

From any other language, write one JSON object to the pipe or send it by UDP. The same document has the smallest samples, and the format is in [clients/PROTOCOL.en.md](clients/PROTOCOL.en.md).

## Using the viewer

```
lumiLog [file.log ...] [--pipe=name] [--udp=port] [--udp-any] [--no-pipe] [--no-udp] [--new]
```

| Option | Meaning |
|---|---|
| `--pipe=name` | the pipe to receive by (default `LumiLogRelay`) |
| `--udp=port` | the UDP port to receive by (default 51515) |
| `--udp-any` | receive from other computers too |
| `--no-pipe`, `--no-udp` | do not receive by pipe, or by UDP |
| `--new` | a viewer of its own beside the one that runs |

Starting the viewer while one runs opens no new window: the files on the command line are opened by the viewer that runs. With `--new`, or with `--pipe=` or `--udp=` to listen elsewhere, a second viewer starts.

### Receiving

- At first the pipe `LumiLogRelay` and UDP port 51515 are open. UDP takes only what this computer sends.
- For the logs of other computers, turn on **Receive > From Other Computers Too**. With addresses (`10.1.2.3`) or their beginnings (`192.168.0.`) in the option **Addresses to receive from**, only those computers are heard.
- Open a log file with **File > Open Log File**, or drop it on the window.
- The button at the top left pauses listening. What comes in meanwhile is kept, and appears in the list when the button is pressed again.
- The pin button beside it keeps the position: new entries do not move the place you are reading.
- The buttons after it are the commands used most: open a log file, save the shown logs, clear all, newest first, the detail pane, kept filters, clear the filters, and the options.
- When entries sent by UDP are lost on the way, a line `N entries were lost` is put where their numbers skip.
- UDP has no authentication. With other computers allowed, anyone who reaches the port can send entries: narrow it with **Addresses to receive from**.
- When an entry of ERROR or worse comes in while the viewer is behind other windows, its taskbar button flashes. The options widen this to WARNING, turn it off, or add a sound.

### Filtering and searching

- **Level, Source, Tag**: chosen with the ▼ in the list's headers, as in a spreadsheet. Ctrl+W takes the source of the chosen line out of the list.
- **View > Range**: all, from now, the last 5 minutes, the last hour, today.
- **Search**: looks in the message, the tag and the detail. Only the matching lines stay, with the matching text marked. Ctrl+F goes to the search box; F3 and Shift+F3 go to the next and the previous line.

| Search | Meaning |
|---|---|
| `timeout error` | both (a space is AND) |
| `timeout OR refused`, `timeout \| refused` | either |
| `error NOT retry`, `error -retry`, `error !retry` | the first without the second |
| `(db OR http) error` | grouping |
| `"connection reset"` | a phrase |
| `/time(out\|d out)/` | a regular expression, between slashes |

NOT binds first, then AND, then OR. Upper and lower case are the same.

Enter (Ctrl+R) in the search box fixes the search, and the next one looks only within its results. Esc undoes the last fixed search, Ctrl+Shift+R all of them.

- **Kept filters**: **View > Kept Filters** (Ctrl+Shift+F) keeps the source, levels, tags and searches as they are under a name, and brings them back.
- **Errors and warnings**: `Errors N` and `Warnings N` in the status bar show only that level and worse when pressed, and everything again at the next press.
- **Sponsor**: `♥ Sponsor` at the right end of the status bar opens the GitHub Sponsors page in the browser.
- **Marks**: a word or a `/regular expression/` with a colour on the **Marks** page of the options colours that part of the messages. Up to six.

### The detail pane

A chosen line is shown below with its time, level, source, tag, message and detail. The `+867 ms` at the end of the first line is the time since the line before it in the list. With several lines chosen, the status bar has their number and the time from the first to the last.

- A message or detail that is JSON is laid out. XML, HTML, SQL and YAML are coloured too.
- Binary detail, and a message with control characters, is shown as hex.
- The toolbar copies (all, the message, the detail), saves to a file, wraps lines, and shows the raw text or the hex view.

### Columns and bookmarks

- **View > Columns** shows or hides the date, time, level, source and tag columns. The source column has the name of the program or the file an entry came from.
- Ctrl+Shift+digit on a line sets or clears a bookmark, Ctrl+digit goes to it, F2 to the next one.

### Right-click menus

- **A log line**: copy, copy the message alone, show only its level or that level and above, show only or hide its source or its tag.
- **A column header**: that column's filter, columns shown or hidden, clear the filters.
- **The detail pane**: copy all, the message or the detail, save to a file, wrap lines, as received, hex.
- **The status bar**: errors only or warnings and above, pause, auto scroll, options.
- **The filter bar**: search within the results, clear the searches, kept filters.

### Saving and keeping

- **File > Save Shown Entries** writes what the list shows now as a log file, details included.
- What came by pipe and UDP is also kept in `%LOCALAPPDATA%\lumiLog\received\<program>\yyyymmdd.log`. **File > Open Kept Logs** (Ctrl+Shift+O) lets you choose a program and its days. Files older than 30 days are deleted.

### Options

**Tools > Options**. Choose a kind at the left and its options are at the right.

| Page | Option | Default |
|---|---|---|
| General | Language, theme | as in Windows |
| | Check for new versions automatically | on |
| | Flash the taskbar, with a sound | ERROR and worse, off |
| List | Scroll with new entries | on |
| | Newest entries first | off |
| | Date, time, level, source and tag columns | all but the date |
| | Line numbers, lines between rows | off |
| Display | Time format | `14:03:27.123` |
| | Date format | `2026-12-25` |
| | Text size | default |
| | Letters of a message shown | 400 (in the list; the detail pane shows all of it) |
| | Show the detail pane, wrap its lines, lay JSON out over several lines | on, off, on |
| Marks | a word or a `/regular expression/` and a colour, six lines | empty |
| Receiving | Receive by pipe, pipe name | on, `LumiLogRelay` |
| | Receive by UDP, UDP port | on, 51515 |
| | Receive from other computers too, addresses to receive from | off, empty |
| Keeping | Keep received logs in files, days kept | on, 30 days (0 keeps them for ever) |
| | Entries kept, megabytes kept | 2 million, 2048 MB |

**OK** applies them at once. **Defaults** puts the boxes of the kind shown back to what they were at first, and Ctrl+, opens the options. With **Newest entries first** the list is also filled from the newest entry.

The language and the theme are also changed with the buttons in the title bar. The settings are kept in `%APPDATA%\lumiLog\settings.json`. `--pipe=` and `--udp=` on the command line come before the options for that run.

## How many entries are handled

The messages and details received are written to temporary files on the disk (`%LOCALAPPDATA%\lumiLog\Cache\spool`). Memory holds 32 bytes for each entry (time, level, tag, place in the file). The list reads only the lines in sight from the files, so it shows all that the filters let through, with no limit on their number, and reads the whole entry when a line is chosen. Levels, sources, tags and searches look through everything kept.

Over the limits, the oldest entries are dropped. The temporary files are deleted when the viewer ends.

## Building

lumiStudio is needed. Clone this repository beside the lumiStudio checkout (`lumi`).

```
E:\ide\lumi        lumiStudio
E:\ide\lumiLog     this repository
```

```powershell
cd E:\ide\lumi
.\bin\lumi.exe build ..\lumiLog\lumiLog.lumiproj
.\bin\lumi.exe tests ..\lumiLog\tests\unit\LogTests.lumiproj          # unit tests
.\bin\lumi.exe build ..\lumiLog\tests\sender\LogSender.lumiproj      # a sender for trying it out
```

The program is `bin\lumiLog.exe`.

| Folder | Contents |
|---|---|
| `src` | the viewer |
| `clients` | clients for other languages, and the protocol |
| `samples` | a sample program for each language |
| `launcher` | the launcher that fetches and installs updates |
| `tests\unit` | unit tests (search expressions, a log file's lines, the store on the disk, addresses to receive from) |
| `tests\sender` | a sender for trying it out |

## Sponsoring

lumiLog is free and open source. If it helps you, consider sponsoring it. Sponsorship goes into building and maintaining lumiLog and my other open-source projects.

[♥ Sponsor on GitHub Sponsors](https://github.com/sponsors/civilian7) · [Sponsors](https://github.com/civilian7#후원해-주신-분들--sponsors)

## License

[MIT](LICENSE)
