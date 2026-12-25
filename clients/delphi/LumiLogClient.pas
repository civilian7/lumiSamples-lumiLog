unit LumiLogClient;

(* Sends log entries to the lumiLog viewer. One unit, no dependencies (Delphi XE2 or later, Windows).

    LumiLogStart('MyApp');
    LumiLogInfo('db', 'connected');
    LumiLog(llError, 'http', 'request failed', '{"status":500}', 'json');
    LumiLogStop;   // at exit: sends what is left

  The thread that logs only puts the entry in a queue; a background thread sends them in batches.
  Where to: the environment variable LUMI_LOG_RELAY = pipe://name (default pipe://LumiLogRelay) or udp://host:port.
  Sensitive values (passwords, tokens, e-mail addresses, ...) are replaced by stars before they leave the program
  when LUMI_LOG_MASK=1 is set or LumiLogMask is called: ..\README.md
  The protocol: ..\PROTOCOL.md *)

interface

uses
  System.SysUtils, System.Classes;

type
  TLumiLogLevel = (llTrace, llDebug, llInfo, llWarning, llError, llFatal);

procedure LumiLogStart(const AApp: string);
{ sends what is left and ends the background thread }
procedure LumiLogStop;
procedure LumiLog(ALevel: TLumiLogLevel; const ATag, AText: string; const ADetail: string = '';
  const ADetailType: string = '');
procedure LumiLogInfo(const ATag, AText: string);
procedure LumiLogWarn(const ATag, AText: string);
procedure LumiLogError(const ATag, AText: string);
{ bytes as the detail: the viewer shows them in its hex view }
procedure LumiLogBytes(ALevel: TLumiLogLevel; const ATag, AText: string; const ABytes: TBytes);
{ sensitive values in the texts and the details are replaced by stars before they are sent }
procedure LumiLogMask(AOn: Boolean = True);
{ AText with its sensitive values replaced by stars (what LumiLogMask does to every entry) }
function LumiLogMaskText(const AText: string): string;

implementation

uses
  Winapi.Windows, Winapi.Winsock2, System.SyncObjs, System.Generics.Collections, System.DateUtils,
  System.NetEncoding, System.RegularExpressions;

const
  QueueLimit = 50000;
  BatchItems = 500;
  RetryMs = 1000;
  PipeBatchBytes = 256 * 1024;
  UdpBatchBytes = 48 * 1024;
  DefaultPipe = 'LumiLogRelay';
  DefaultUdpPort = 51515;

  { what LumiLogMaskText replaces, in this order; the same in every client (..\mask-cases.tsv) }
  MaskKeys = 'password|passwd|pwd|secret|token|api[_-]?key|access[_-]?key|private[_-]?key|authorization|credential';
  MaskName = '((?:' + MaskKeys + ')[A-Za-z_]*["'']?\s*[:=]\s*';
  MaskCount = 9;
  MaskPatterns: array[0..MaskCount - 1] of string = (
    'eyJ[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}',
    '(^|[^A-Za-z0-9])(bearer|basic)(\s+)[A-Za-z0-9._~+/=-]{8,}',
    MaskName + ')"[^"]*"',
    MaskName + ')''[^'']*''',
    MaskName + '["'']?)[^\s"'',;&}]+',
    '([A-Za-z0-9._%+-])[A-Za-z0-9._%+-]*(@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)',
    '(^|[^0-9])([0-9]{6}-[1-8])[0-9]{6}(?![0-9])',
    '(^|[^0-9])[0-9]{4}([- ])[0-9]{4}[- ][0-9]{4}([- ][0-9]{4})(?![0-9])',
    '(^|[^0-9])(01[016789][- ]?)[0-9]{3,4}([- ]?[0-9]{4})(?![0-9])');
  MaskStars: array[0..MaskCount - 1] of string = ('****', '$1$2$3****', '$1"****"', '$1''****''', '$1****', '$1***$2',
    '$1$2******', '$1****$2****$2****$3', '$1$2****$3');
  MaskIgnoreCase: array[0..MaskCount - 1] of Boolean = (False, True, True, True, True, False, False, False, False);

type
  TEntry = record
    Seq: Int64;
    Time: TDateTime;
    Level: TLumiLogLevel;
    Tag, Text, Detail, DetailType: string;
  end;

  TSender = class(TThread)
  private
    FPipe: THandle;
    FSocket: TSocket;
    FAddress: TSockAddrIn;
    function Connect: Boolean;
    procedure Disconnect;
    function Send(const AMessage: string): Boolean;
  protected
    procedure Execute; override;
  end;

var
  Gate, MaskGate: TCriticalSection;
  Wake: TEvent;
  Waiting: TQueue<TEntry>;
  Seq, Dropped: Int64;
  App, Exe, PipeName, UdpHost: string;
  UdpPort: Integer;
  Sender: TSender;
  Stopping, Masking, MasksReady: Boolean;
  Masks: array[0..MaskCount - 1] of TRegEx;

function Quote(const AValue: string): string;
var
  Text: TStringBuilder;
  Letter: Char;
begin
  Text := TStringBuilder.Create(Length(AValue) + 2);
  try
    Text.Append('"');
    for Letter in AValue do
      case Letter of
        '"': Text.Append('\"');
        '\': Text.Append('\\');
        #10: Text.Append('\n');
        #13: Text.Append('\r');
        #9: Text.Append('\t');
      else
        if Letter < ' ' then
          Text.Append('\u').Append(IntToHex(Ord(Letter), 4))
        else
          Text.Append(Letter);
      end;
    Text.Append('"');
    Result := Text.ToString;
  finally
    Text.Free;
  end;
end;

function LumiLogMaskText(const AText: string): string;
var
  I: Integer;
begin
  Result := AText;
  { one at a time: a TRegEx keeps the text it works on. A lock of its own, so that a thread that logs never waits for this }
  MaskGate.Enter;
  try
    if not MasksReady then
    begin
      for I := 0 to MaskCount - 1 do
        if MaskIgnoreCase[I] then
          Masks[I] := TRegEx.Create(MaskPatterns[I], [roIgnoreCase])
        else
          Masks[I] := TRegEx.Create(MaskPatterns[I]);
      MasksReady := True;
    end;
    for I := 0 to MaskCount - 1 do
      Result := Masks[I].Replace(Result, MaskStars[I]);
  finally
    MaskGate.Leave;
  end;
end;

procedure LumiLogMask(AOn: Boolean = True);
begin
  Masking := AOn;
end;

function Item(const AEntry: TEntry): string;
var
  Text, Detail: string;
begin
  Text := AEntry.Text;
  Detail := AEntry.Detail;
  if Masking then
  begin
    Text := LumiLogMaskText(Text);
    if (Detail <> '') and (AEntry.DetailType <> 'binary') then
      Detail := LumiLogMaskText(Detail);
  end;

  { the time in UTC: the viewer shows it in its own zone }
  Result := '{"seq":' + IntToStr(AEntry.Seq) + ',"time":"' +
    FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"."zzz"Z"', TTimeZone.Local.ToUniversalTime(AEntry.Time)) +
    '","level":' + IntToStr(Ord(AEntry.Level)) + ',"tag":' + Quote(AEntry.Tag) + ',"text":' + Quote(Text);
  if Detail <> '' then
  begin
    Result := Result + ',"detail":' + Quote(Detail);
    if AEntry.DetailType <> '' then
      Result := Result + ',"detailType":' + Quote(AEntry.DetailType);
  end;
  Result := Result + '}';
end;

{ TSender }

function TSender.Connect: Boolean;
var
  Data: TWSAData;
  Host: PHostEnt;
begin
  if UdpHost <> '' then
  begin
    if FSocket <> INVALID_SOCKET then
      Exit(True);
    WSAStartup($0202, Data);
    FSocket := socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    if FSocket = INVALID_SOCKET then
      Exit(False);
    FillChar(FAddress, SizeOf(FAddress), 0);
    FAddress.sin_family := AF_INET;
    FAddress.sin_port := htons(UdpPort);
    Host := gethostbyname(PAnsiChar(AnsiString(UdpHost)));
    if Host = nil then
    begin
      Disconnect;
      Exit(False);
    end;
    Move(Host.h_addr_list^^, FAddress.sin_addr, SizeOf(FAddress.sin_addr));
    Exit(True);
  end;

  if FPipe = INVALID_HANDLE_VALUE then
    FPipe := CreateFile(PChar('\\.\pipe\' + PipeName), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, nil,
      OPEN_EXISTING, 0, 0);
  Result := FPipe <> INVALID_HANDLE_VALUE;
end;

procedure TSender.Disconnect;
begin
  if FPipe <> INVALID_HANDLE_VALUE then
    CloseHandle(FPipe);
  FPipe := INVALID_HANDLE_VALUE;
  if FSocket <> INVALID_SOCKET then
    closesocket(FSocket);
  FSocket := INVALID_SOCKET;
end;

{ one write is one message }
function TSender.Send(const AMessage: string): Boolean;
var
  Bytes: TBytes;
  Written: DWORD;
begin
  Bytes := TEncoding.UTF8.GetBytes(AMessage);
  if UdpHost <> '' then
    Result := sendto(FSocket, Bytes[0], Length(Bytes), 0, PSockAddr(@FAddress), SizeOf(FAddress)) <> SOCKET_ERROR
  else
    Result := WriteFile(FPipe, Bytes[0], Length(Bytes), Written, nil) and (Integer(Written) = Length(Bytes));
  if not Result then
    Disconnect;
end;

procedure TSender.Execute;
var
  Hello, Empty: Boolean;
  Limit, Count, Bytes, Size, Taken, I: Integer;
  Lost: Int64;
  Items: TStringBuilder;
  Batch: TArray<TEntry>;
  Entry: TEntry;
  One: string;
begin
  FPipe := INVALID_HANDLE_VALUE;
  FSocket := INVALID_SOCKET;
  Hello := False;
  if UdpHost <> '' then
    Limit := UdpBatchBytes
  else
    Limit := PipeBatchBytes;

  Items := TStringBuilder.Create;
  try
    while True do
    begin
      Gate.Enter;
      Empty := Waiting.Count = 0;
      Gate.Leave;
      if Empty then
      begin
        if Stopping then
          Break;
        Wake.WaitFor(INFINITE);
        Continue;
      end;

      if not Connect then
      begin
        if Stopping then
          Break;
        Sleep(RetryMs);
        Continue;
      end;
      if not Hello then
      begin
        Hello := Send('{"type":"hello","app":' + Quote(App) + ',"pid":' + IntToStr(GetCurrentProcessId) + ',"exe":' +
          Quote(Exe) + '}');
        if not Hello then
          Continue;
      end;

      { a batch: taken from the queue only when it has been sent. The entries are only copied under the lock
        and written (and masked) outside it: a thread that logs never waits for that work }
      Items.Clear;
      Count := 0;
      Bytes := 0;
      Gate.Enter;
      try
        Lost := Dropped;
        Taken := Waiting.Count;
        if Taken > BatchItems then
          Taken := BatchItems;
        SetLength(Batch, Taken);
        Taken := 0;
        for Entry in Waiting do
        begin
          if Taken = Length(Batch) then
            Break;
          Batch[Taken] := Entry;
          Inc(Taken);
        end;
      finally
        Gate.Leave;
      end;
      for Entry in Batch do
      begin
        One := Item(Entry);
        Size := TEncoding.UTF8.GetByteCount(One) + 1;
        if (Count > 0) and ((Count >= BatchItems) or (Bytes + Size > Limit)) then
          Break;
        if Count > 0 then
          Items.Append(',');
        Items.Append(One);
        Inc(Bytes, Size);
        Inc(Count);
      end;

      if Send('{"type":"batch","app":' + Quote(App) + ',"pid":' + IntToStr(GetCurrentProcessId) + ',"dropped":' +
        IntToStr(Lost) + ',"items":[' + Items.ToString + ']}') then
      begin
        Gate.Enter;
        try
          { the queue may have dropped some of these meanwhile }
          for I := 1 to Count do
            if Waiting.Count > 0 then
              Waiting.Dequeue;
          Dec(Dropped, Lost);
        finally
          Gate.Leave;
        end;
      end
      else
      begin
        Hello := False;
        if Stopping then
          Break;
        Sleep(RetryMs);
      end;
    end;
  finally
    Items.Free;
    Disconnect;
  end;
end;

procedure LumiLogStart(const AApp: string);
var
  Target, Address: string;
  Colon: Integer;
begin
  Gate.Enter;
  try
    if Sender <> nil then
      Exit;
    App := AApp;
    Exe := ParamStr(0);
    PipeName := DefaultPipe;
    UdpHost := '';

    Target := GetEnvironmentVariable('LUMI_LOG_RELAY');
    if SameText(Copy(Target, 1, 6), 'udp://') then
    begin
      Address := Copy(Target, 7, MaxInt);
      Colon := LastDelimiter(':', Address);
      UdpPort := DefaultUdpPort;
      if Colon > 0 then
      begin
        UdpPort := StrToIntDef(Copy(Address, Colon + 1, MaxInt), DefaultUdpPort);
        Address := Copy(Address, 1, Colon - 1);
      end;
      UdpHost := Address;
    end
    else if SameText(Copy(Target, 1, 7), 'pipe://') and (Length(Target) > 7) then
      PipeName := Copy(Target, 8, MaxInt);
    Target := LowerCase(GetEnvironmentVariable('LUMI_LOG_MASK'));
    if (Target = '1') or (Target = 'true') or (Target = 'on') or (Target = 'yes') then
      LumiLogMask(True);

    Stopping := False;
    Sender := TSender.Create(False);
  finally
    Gate.Leave;
  end;
end;

procedure LumiLogStop;
var
  Running: TSender;
begin
  Gate.Enter;
  Running := Sender;
  Sender := nil;
  Stopping := True;
  Gate.Leave;
  if Running = nil then
    Exit;
  Wake.SetEvent;
  Running.WaitFor;
  Running.Free;
end;

procedure LumiLog(ALevel: TLumiLogLevel; const ATag, AText: string; const ADetail: string = '';
  const ADetailType: string = '');
var
  Entry: TEntry;
begin
  Gate.Enter;
  try
    if Sender = nil then
      Exit;
    if Waiting.Count >= QueueLimit then
    begin
      Waiting.Dequeue;
      Inc(Dropped);
    end;
    Inc(Seq);
    Entry.Seq := Seq;
    Entry.Time := Now;
    Entry.Level := ALevel;
    Entry.Tag := ATag;
    Entry.Text := AText;
    Entry.Detail := ADetail;
    Entry.DetailType := ADetailType;
    Waiting.Enqueue(Entry);
  finally
    Gate.Leave;
  end;
  Wake.SetEvent;
end;

procedure LumiLogInfo(const ATag, AText: string);
begin
  LumiLog(llInfo, ATag, AText);
end;

procedure LumiLogWarn(const ATag, AText: string);
begin
  LumiLog(llWarning, ATag, AText);
end;

procedure LumiLogError(const ATag, AText: string);
begin
  LumiLog(llError, ATag, AText);
end;

procedure LumiLogBytes(ALevel: TLumiLogLevel; const ATag, AText: string; const ABytes: TBytes);
begin
  LumiLog(ALevel, ATag, AText, TNetEncoding.Base64.EncodeBytesToString(ABytes).Replace(#13#10, ''), 'binary');
end;

initialization
  Gate := TCriticalSection.Create;
  MaskGate := TCriticalSection.Create;
  Wake := TEvent.Create(nil, False, False, '');
  Waiting := TQueue<TEntry>.Create;

finalization
  LumiLogStop;
  Waiting.Free;
  Wake.Free;
  MaskGate.Free;
  Gate.Free;

end.
