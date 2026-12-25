unit LogSources;

{ Where the entries come from: the relay's messages (System.Log.Relay) on a named pipe and on UDP, and a log file
  followed as it grows (System.Log's TLogFileHandler lines).

  The pipe's and the socket's threads parse what they receive: the main thread only takes finished entries
  (TLogReceiver.Take), so a burst of logs does not freeze the window. When the window falls behind, the pipe's
  threads wait: the sending program's relay then keeps its own queue (and drops the oldest there), and its logging
  threads are never held. UDP has no way to hold the sender: what does not fit is dropped here and counted. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.SyncObjs,
  System.Log,
  System.Ipc.Pipe,
  Net.SocketAPI,
  Net.UdpSocket;
{$ENDREGION}

const
  { parsed entries waiting for the window: above this the pipe waits and UDP drops }
  MaxWaitingEntries = 100000;
  { and the bytes of the messages they came in: a few entries with large details count as many }
  MaxWaitingBytes = 256 * 1024 * 1024;
  { a line of a file followed is no longer than this: what goes on without a line's end is cut there }
  MaxLineBytes = 1024 * 1024;
  { the UDP socket's own buffer }
  UdpBufferBytes = 8 * 1024 * 1024;

type
  TReceivedKind = (
    { a log entry }
    rkEntry,
    { a program said hello: only Source is set }
    rkHello,
    { Count entries were lost before these (the sender's queue or ours overflowed) }
    rkLost
  );

  TReceivedEntry = record
    Kind: TReceivedKind;
    { the program or the file the entry came from: "app (pid)", "app (pid) @address", a file's name }
    Source: string;
    Count: Int64;
    Entry: TLogEntry;
  end;

  TLogReceiver = class
  private
    FLock: TCriticalSection;
    FWaiting: TList<TReceivedEntry>;
    { the bytes of the messages FWaiting's entries were parsed from }
    FWaitingBytes: Int64;
    FPipe: TIpcPipeServer;
    FPipeName: string;
    FUdp: IUdpServer;
    FUdpPort: Word;
    FUdpDropped: Int64;
    { the number (seq) of the last entry each program sent by UDP: a gap before the next is what was lost on
      the way, which nothing else tells }
    FLastSeq: TDictionary<string, Int64>;
    FUdpRefused: Int64;
    { set before StartUdp: read by the receiving thread }
    FAllowed: TArray<string>;
    FStopping: Boolean;
    procedure PipeMessage(const AConnId: UInt64; const AData: TBytes);
    procedure UdpMessage(const APeerAddr: string; const APeerPort: Word; const AData: TBytes);
    function Parse(const AData: TBytes; const APeer: string; AOrdered: Boolean): TArray<TReceivedEntry>;
    function WaitingFull: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    function StartPipe(const APipeName: string): Boolean;
    procedure StopPipe;
    { AAnyAddress: other computers too (0.0.0.0); otherwise this computer only (127.0.0.1) }
    function StartUdp(APort: Word; AAnyAddress: Boolean): Boolean;
    { of other computers only these are heard: addresses or their beginnings ('192.168.0.'), with commas or spaces
      between; '': every one. This computer's own are always heard. Before StartUdp }
    procedure Allow(const AAddresses: string);
    { True: a datagram from AAddress is taken }
    function Allowed(const AAddress: string): Boolean;
    procedure StopUdp;
    { the main thread's: everything that waits, in the order received }
    function Take: TArray<TReceivedEntry>;
    function PipeActive: Boolean;
    function UdpActive: Boolean;
    function PipeClients: Integer;
    property PipeName: string read FPipeName;
    property UdpPort: Word read FUdpPort;
    { the datagrams of computers not allowed }
    property UdpRefused: Int64 read FUdpRefused;
  end;

  { a log file followed: the lines there, then the lines added }
  TLogFileTail = class
  private
    FFileName: string;
    FSource: string;
    FPosition: Int64;
    { the bytes of a line not ended yet }
    FRest: TBytes;
    FStarted: Boolean;
    { the last entry's time and level: a line that is not an entry's first (a text of several lines, another
      program's log) takes them }
    FLastTime: TDateTime;
    FLastLevel: TLogLevel;
  public
    constructor Create(const AFileName: string);
    { a line of a log file as an entry; one that does not begin an entry takes the last entry's time and level }
    function ParseLine(const ALine: string): TReceivedEntry;
    { the lines added since the last call, at most AMaxBytes of the file read; AMore: call again }
    function Read(AMaxBytes: Integer; out AMore: Boolean): TArray<TReceivedEntry>;
    property FileName: string read FFileName;
    property Source: string read FSource;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  System.DateUtils,
  System.Json;
{$ENDREGION}

{ ---- TLogReceiver ---- }

constructor TLogReceiver.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FWaiting := TList<TReceivedEntry>.Create;
  FLastSeq := TDictionary<string, Int64>.Create;
end;

destructor TLogReceiver.Destroy;
begin
  FStopping := True;
  StopUdp;
  StopPipe;
  FWaiting.Free;
  FLastSeq.Free;
  FLock.Free;
  inherited Destroy;
end;

function TLogReceiver.StartPipe(const APipeName: string): Boolean;
begin
  StopPipe;
  FPipeName := APipeName;
  var Server := TIpcPipeServer.Create(APipeName);
  try
    Server.OnMessage := PipeMessage;
    Server.Start;
  except
    { the name is taken (another viewer runs) }
    Server.Free;
    Exit(False);
  end;
  FPipe := Server;
  Result := True;
end;

procedure TLogReceiver.StopPipe;
begin
  if FPipe = nil then
    Exit;
  var WasStopping := FStopping;
  { its threads may be waiting for room in PipeMessage }
  FStopping := True;
  try
    FPipe.Stop;
    FreeAndNil(FPipe);
  finally
    FStopping := WasStopping;
  end;
end;

function TLogReceiver.StartUdp(APort: Word; AAnyAddress: Boolean): Boolean;
begin
  StopUdp;
  FUdpPort := APort;
  { one thread: the datagrams stay in the order received }
  var Server: IUdpServer := TUdpServer.Create(1);
  Server.OnReceived := UdpMessage;
  Result := Server.Start(if AAnyAddress then '0.0.0.0' else '127.0.0.1', APort);
  if Result then
  begin
    { the system keeps this much for the window's slow moments: with its own few kilobytes a burst is lost there,
      where nobody can count it }
    TSocketAPI.SetRcvBuf(Server.Socket, UdpBufferBytes);
    FUdp := Server;
  end
  else
    Server.Close;
end;

procedure TLogReceiver.Allow(const AAddresses: string);
begin
  FAllowed := nil;
  for var Address in AAddresses.Split([',', ';', ' '], TStringSplitOptions.ExcludeEmpty) do
    FAllowed := FAllowed + [Trim(Address)];
end;

function TLogReceiver.Allowed(const AAddress: string): Boolean;
begin
  if (AAddress = '') or (AAddress = '127.0.0.1') or (AAddress = '::1') or (FAllowed = nil) then
    Exit(True);
  for var Address in FAllowed do
    { a whole address, or a beginning that ends where a part of the address ends }
    if (AAddress = Address) or (Address.EndsWith('.') and AAddress.StartsWith(Address)) then
      Exit(True);
  Result := False;
end;

procedure TLogReceiver.StopUdp;
begin
  if FUdp = nil then
    Exit;
  FUdp.Close;
  FUdp.OnReceived := nil;
  FUdp := nil;
end;

function TLogReceiver.PipeActive: Boolean;
begin
  Result := FPipe <> nil;
end;

function TLogReceiver.UdpActive: Boolean;
begin
  Result := FUdp <> nil;
end;

function TLogReceiver.PipeClients: Integer;
begin
  Result := if FPipe = nil then 0 else FPipe.ConnectionCount;
end;

function TLogReceiver.WaitingFull: Boolean;
begin
  FLock.Enter;
  try
    Result := (FWaiting.Count >= MaxWaitingEntries) or (FWaitingBytes >= MaxWaitingBytes);
  finally
    FLock.Leave;
  end;
end;

procedure TLogReceiver.PipeMessage(const AConnId: UInt64; const AData: TBytes);
begin
  var Entries := Parse(AData, '', False);
  if Entries = nil then
    Exit;

  { the window is behind: this pipe's thread waits, and with it the sender's relay thread (not its logging) }
  while WaitingFull and not FStopping do
    Sleep(10);

  FLock.Enter;
  try
    FWaiting.AddRange(Entries);
    Inc(FWaitingBytes, Length(AData));
  finally
    FLock.Leave;
  end;
end;

procedure TLogReceiver.UdpMessage(const APeerAddr: string; const APeerPort: Word; const AData: TBytes);
begin
  if not Allowed(APeerAddr) then
  begin
    AtomicIncrement(FUdpRefused);
    Exit;
  end;

  var Peer := APeerAddr;
  if (Peer = '127.0.0.1') or (Peer = '::1') then
    Peer := '';
  var Entries := Parse(AData, Peer, True);
  if Entries = nil then
    Exit;

  FLock.Enter;
  try
    if (FWaiting.Count >= MaxWaitingEntries) or (FWaitingBytes >= MaxWaitingBytes) then
    begin
      for var I := 0 to High(Entries) do
        if Entries[I].Kind = rkEntry then
          Inc(FUdpDropped);
      Exit;
    end;

    if FUdpDropped > 0 then
    begin
      var Lost := Default(TReceivedEntry);
      Lost.Kind := rkLost;
      Lost.Source := Entries[0].Source;
      Lost.Count := FUdpDropped;
      Lost.Entry.Timestamp := Now;
      FWaiting.Add(Lost);
      FUdpDropped := 0;
    end;
    FWaiting.AddRange(Entries);
    Inc(FWaitingBytes, Length(AData));
  finally
    FLock.Leave;
  end;
end;

{ AOrdered: the entries' numbers are looked at for a gap (UDP: a datagram lost leaves no other trace) }
function TLogReceiver.Parse(const AData: TBytes; const APeer: string; AOrdered: Boolean): TArray<TReceivedEntry>;
begin
  Result := nil;
  var Doc: TJsonObject := nil;
  try
    var Parsed := TJsonObject.Parse(AData, TEncoding.UTF8);
    if not (Parsed is TJsonObject) then
    begin
      Parsed.Free;
      Exit;
    end;
    Doc := TJsonObject(Parsed);
  except
    { not the relay's message }
    Exit;
  end;

  try
    { a program that gave no name is known by its number alone }
    var Source := if Doc.S['app'] = '' then Format('pid %d', [Doc.I['pid']]) else Format('%s (%d)', [Doc.S['app'], Doc.I['pid']]);
    if APeer <> '' then
      Source := Source + ' @' + APeer;

    var MessageKind := Doc.S['type'];
    if MessageKind = 'hello' then
    begin
      SetLength(Result, 1);
      Result[0] := Default(TReceivedEntry);
      Result[0].Kind := rkHello;
      Result[0].Source := Source;
      Result[0].Entry.Timestamp := Now;
      Exit;
    end;
    if MessageKind <> 'batch' then
      Exit;

    var Items := Doc.A['items'];
    var Dropped := Doc.L['dropped'];
    var Count := 0;

    if AOrdered and (Items.Count > 0) then
    begin
      { what the sender dropped itself took numbers too: that part of a gap it has told already }
      var FirstSeq := Items.O[0].L['seq'];
      var LastSeq := Items.O[Items.Count - 1].L['seq'];
      FLock.Enter;
      try
        var Known: Int64;
        if not FLastSeq.TryGetValue(Source, Known) then
          FLastSeq.Add(Source, LastSeq)
        else if LastSeq > Known then
        begin
          { numbers that go back (a datagram that came late, a sender that numbers anew) say nothing }
          if (FirstSeq > Known + 1) and (FirstSeq - Known - 1 > Dropped) then
            Dropped := FirstSeq - Known - 1;
          FLastSeq[Source] := LastSeq;
        end;
      finally
        FLock.Leave;
      end;
    end;
    SetLength(Result, Items.Count + 1);

    if Dropped > 0 then
    begin
      Result[0] := Default(TReceivedEntry);
      Result[0].Kind := rkLost;
      Result[0].Source := Source;
      Result[0].Count := Dropped;
      Result[0].Entry.Timestamp := Now;
      Count := 1;
    end;

    for var I := 0 to Items.Count - 1 do
    begin
      var Item := Items.O[I];
      var Received := Default(TReceivedEntry);
      Received.Kind := rkEntry;
      Received.Source := Source;
      Received.Entry.Timestamp := Now;
      var TimeText := Item.S['time'];
      if TimeText <> '' then
        try
          Received.Entry.Timestamp := ISO8601ToDate(TimeText, False);
        except
          Received.Entry.Timestamp := Now;
        end;
      Received.Entry.Level := TLogLevel(EnsureRange(Item.I['level'], Ord(Low(TLogLevel)), Ord(High(TLogLevel))));
      Received.Entry.Tag := Item.S['tag'];
      Received.Entry.Text := Item.S['text'];
      Received.Entry.Detail := Item.S['detail'];
      Received.Entry.DetailType := Item.S['detailType'];
      Result[Count] := Received;
      Inc(Count);
    end;
    SetLength(Result, Count);
  finally
    Doc.Free;
  end;
end;

function TLogReceiver.Take: TArray<TReceivedEntry>;
begin
  FLock.Enter;
  try
    Result := FWaiting.ToArray;
    FWaiting.Clear;
    FWaitingBytes := 0;
  finally
    FLock.Leave;
  end;
end;

{ ---- TLogFileTail ---- }

constructor TLogFileTail.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  FSource := ExtractFileName(AFileName);
  FLastLevel := llInfo;
end;

function TLogFileTail.Read(AMaxBytes: Integer; out AMore: Boolean): TArray<TReceivedEntry>;
begin
  Result := nil;
  AMore := False;

  var Bytes: TBytes;
  try
    { the program that writes it keeps it open: everything shared }
    var Stream := TFileStream.Create(FFileName, fmOpenRead or fmShareDenyNone);
    try
      var Size := Stream.Size;
      { made again from the start (emptied, replaced) }
      if Size < FPosition then
      begin
        FPosition := 0;
        FRest := nil;
        FStarted := False;
      end;
      if Size = FPosition then
        Exit;

      var Count := Integer(Min(Int64(AMaxBytes), Size - FPosition));
      SetLength(Bytes, Count);
      Stream.Position := FPosition;
      Count := Stream.Read(Bytes[0], Count);
      SetLength(Bytes, Count);
      Inc(FPosition, Count);
      AMore := FPosition < Size;
    finally
      Stream.Free;
    end;
  except
    { gone or locked for now: tried again at the next call }
    Exit;
  end;
  if Bytes = nil then
    Exit;

  var Data := FRest + Bytes;
  var Start := 0;
  if not FStarted then
  begin
    FStarted := True;
    if (Length(Data) >= 3) and (Data[0] = $EF) and (Data[1] = $BB) and (Data[2] = $BF) then
      Start := 3;
  end;

  var Entries := TList<TReceivedEntry>.Create;
  try
    var LineStart := Start;
    for var I := Start to High(Data) do
      if Data[I] = 10 then
      begin
        var LineEnd := I;
        if (LineEnd > LineStart) and (Data[LineEnd - 1] = 13) then
          Dec(LineEnd);
        if LineEnd > LineStart then
          Entries.Add(ParseLine(TEncoding.UTF8.GetString(Data, LineStart, LineEnd - LineStart)));
        LineStart := I + 1;
      end;
    { a file with no line ends (not a log) would be kept whole, and joined again at every reading }
    if Length(Data) - LineStart > MaxLineBytes then
    begin
      Entries.Add(ParseLine(TEncoding.UTF8.GetString(Data, LineStart, Length(Data) - LineStart)));
      LineStart := Length(Data);
    end;
    FRest := Copy(Data, LineStart, Length(Data) - LineStart);
    Result := Entries.ToArray;
  finally
    Entries.Free;
  end;
end;

function TLogFileTail.ParseLine(const ALine: string): TReceivedEntry;

  function Number(AFrom, ACount: Integer; out AValue: Integer): Boolean;
  begin
    Result := TryStrToInt(Copy(ALine, AFrom, ACount), AValue);
  end;

const
  DetailMark = ' | ';
begin
  Result := Default(TReceivedEntry);
  Result.Kind := rkEntry;
  Result.Source := FSource;
  Result.Entry.Timestamp := FLastTime;
  Result.Entry.Level := FLastLevel;
  Result.Entry.Text := ALine;

  { [yyyy-mm-dd hh:nn:ss.zzz] LEVEL [tag] text | [type] detail }
  var Year, Month, Day, Hour, Minute, Second, Milli: Integer;
  var DatePart, TimePart: TDateTime;
  if (Length(ALine) < 26) or (ALine[1] <> '[') or (ALine[25] <> ']') or
    not (Number(2, 4, Year) and Number(7, 2, Month) and Number(10, 2, Day) and Number(13, 2, Hour) and
      Number(16, 2, Minute) and Number(19, 2, Second) and Number(22, 3, Milli)) or
    not TryEncodeDate(Year, Month, Day, DatePart) or not TryEncodeTime(Hour, Minute, Second, Milli, TimePart) then
    Exit;

  Result.Entry.Timestamp := DatePart + TimePart;
  var Rest := Copy(ALine, 27, MaxInt);

  var Space := Pos(' ', Rest);
  var LevelText := if Space > 0 then Copy(Rest, 1, Space - 1) else Rest;
  for var Level := Low(TLogLevel) to High(TLogLevel) do
    if SameText(LevelText, Level.ToString) then
    begin
      Result.Entry.Level := Level;
      Rest := TrimLeft(Copy(Rest, Length(LevelText) + 1, MaxInt));
      Break;
    end;

  if (Rest <> '') and (Rest[1] = '[') then
  begin
    var TagEnd := Pos(']', Rest);
    if TagEnd > 0 then
    begin
      Result.Entry.Tag := Copy(Rest, 2, TagEnd - 2);
      Rest := Copy(Rest, TagEnd + 1, MaxInt);
      if (Rest <> '') and (Rest[1] = ' ') then
        Delete(Rest, 1, 1);
    end;
  end;

  { the detail: after " | ", with its type in brackets or a JSON value. The text may hold " | " too: only what
    looks like a detail is taken as one }
  var Mark := Pos(DetailMark, Rest);
  while Mark > 0 do
  begin
    var After := Copy(Rest, Mark + Length(DetailMark), MaxInt);
    if (After <> '') and (After[1] = '[') then
    begin
      var TypeEnd := Pos('] ', After);
      var TypeName := if TypeEnd > 0 then Copy(After, 2, TypeEnd - 2) else '';
      if (TypeName = 'json') or (TypeName = 'xml') or (TypeName = 'html') or (TypeName = 'sql') or
        (TypeName = 'yaml') or (TypeName = 'text') or (TypeName = 'binary') then
      begin
        Result.Entry.DetailType := TypeName;
        Result.Entry.Detail := Copy(After, TypeEnd + 2, MaxInt);
        Rest := Copy(Rest, 1, Mark - 1);
        Break;
      end;
    end;
    if (After <> '') and ((After[1] = '{') or (After[1] = '[')) then
    begin
      Result.Entry.Detail := After;
      Rest := Copy(Rest, 1, Mark - 1);
      Break;
    end;
    Mark := Pos(DetailMark, Rest, Mark + 1);
  end;

  Result.Entry.Text := Rest;
  FLastTime := Result.Entry.Timestamp;
  FLastLevel := Result.Entry.Level;
end;

end.
