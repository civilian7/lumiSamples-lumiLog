unit ViewerTests;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Log,
  fpcunit,
  testregistry,
  LogQuery,
  LogSources,
  LogStore,
  LogArchive;
{$ENDREGION}

type
  TQueryTests = class(TTestCase)
  published
    procedure Empty_MatchesAll;
    procedure Words_AreAnd;
    procedure Or_And_Not;
    procedure Parentheses_AndPhrases;
    procedure Terms_LeaveOutWhatIsUnderNot;
    procedure Plain_IsOneWordOnly;
  end;

  TLineTests = class(TTestCase)
  published
    procedure Line_OfALogFile;
    procedure Line_WithoutAHeadTakesTheLast;
    procedure Line_WrittenAndReadBack;
  end;

  TStoreTests = class(TTestCase)
  strict private
    FFolder: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Entries_ComeBackWhole;
    procedure Oldest_GoWhenOverTheLimit;
    procedure Clear_KeepsTheNumbersGoingUp;
  end;

  TReceiverTests = class(TTestCase)
  published
    procedure Allowed_Addresses;
  end;

implementation

function Matches(const AQuery, AText: string): Boolean;
begin
  Result := TLogQuery.Parse(AQuery).Matches(LowerCase(AText));
end;

{ TQueryTests }

procedure TQueryTests.Empty_MatchesAll;
begin
  CheckTrue(TLogQuery.Parse('').IsEmpty);
  CheckTrue(TLogQuery.Parse('   ').IsEmpty);
  CheckTrue(Matches('', 'anything'));
  CheckFalse(TLogQuery.Parse('a').IsEmpty);
end;

procedure TQueryTests.Words_AreAnd;
begin
  CheckTrue(Matches('quick fox', 'The Quick brown Fox'));
  CheckFalse(Matches('quick dog', 'The Quick brown Fox'));
  CheckTrue(Matches('quick AND fox', 'the quick brown fox'));
end;

procedure TQueryTests.Or_And_Not;
begin
  CheckTrue(Matches('dog OR fox', 'the quick brown fox'));
  CheckFalse(Matches('dog OR cat', 'the quick brown fox'));
  CheckTrue(Matches('NOT dog', 'the quick brown fox'));
  CheckFalse(Matches('NOT fox', 'the quick brown fox'));
  CheckFalse(Matches('quick -fox', 'the quick brown fox'));
  CheckTrue(Matches('quick -dog', 'the quick brown fox'));
  { AND binds before OR }
  CheckTrue(Matches('dog cat OR fox', 'the quick brown fox'));
  CheckFalse(Matches('dog (cat OR fox)', 'the quick brown fox'));
end;

procedure TQueryTests.Parentheses_AndPhrases;
begin
  CheckTrue(Matches('(dog OR quick) fox', 'the quick brown fox'));
  CheckTrue(Matches('"quick brown"', 'the quick brown fox'));
  CheckFalse(Matches('"brown quick"', 'the quick brown fox'));
  { the operators as words, in quotes }
  CheckTrue(Matches('"or"', 'this or that'));
  CheckFalse(Matches('"or"', 'this and that'));
end;

procedure TQueryTests.Terms_LeaveOutWhatIsUnderNot;
begin
  var Terms := TLogQuery.Parse('Quick OR fox NOT dog').Terms;
  CheckEquals(2, Length(Terms));
  CheckEquals('quick', Terms[0]);
  CheckEquals('fox', Terms[1]);
end;

procedure TQueryTests.Plain_IsOneWordOnly;
begin
  CheckTrue(TLogQuery.Parse('fox').IsPlain);
  CheckFalse(TLogQuery.Parse('quick fox').IsPlain);
  CheckFalse(TLogQuery.Parse('NOT fox').IsPlain);
end;

{ TLineTests }

procedure TLineTests.Line_OfALogFile;
begin
  var Tail := TLogFileTail.Create('nothing.log');
  try
    var Read := Tail.ParseLine('[2026-12-25 08:12:22.453] ERROR [http] request failed');
    CheckTrue(Read.Entry.Level = llError);
    CheckEquals('http', Read.Entry.Tag);
    CheckEquals('request failed', Read.Entry.Text);
    CheckEquals('2026-12-25 08:12:22.453', FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Read.Entry.Timestamp));
  finally
    Tail.Free;
  end;
end;

procedure TLineTests.Line_WithoutAHeadTakesTheLast;
begin
  var Tail := TLogFileTail.Create('nothing.log');
  try
    var First := Tail.ParseLine('[2026-12-25 08:12:22.453] WARN [db] slow query');
    var Next := Tail.ParseLine('   at Query.Run line 12');
    CheckTrue(Next.Entry.Level = First.Entry.Level);
    CheckEquals(First.Entry.Timestamp, Next.Entry.Timestamp, 0);
    CheckEquals('   at Query.Run line 12', Next.Entry.Text);
  finally
    Tail.Free;
  end;
end;

procedure TLineTests.Line_WrittenAndReadBack;
begin
  var Entry: TLogEntry;
  Entry.Timestamp := EncodeDate(2026, 12, 25) + EncodeTime(9, 5, 28, 948);
  Entry.Level := llInfo;
  Entry.Tag := 'order';
  Entry.Text := 'saved';
  Entry.Detail := '{"id":7}';
  Entry.DetailType := 'json';

  var Tail := TLogFileTail.Create('nothing.log');
  try
    var Read := Tail.ParseLine(LogLine(Entry));
    CheckTrue(Read.Entry.Level = llInfo);
    CheckEquals('order', Read.Entry.Tag);
    CheckEquals('saved', Read.Entry.Text);
    CheckEquals('{"id":7}', Read.Entry.Detail);
    CheckEquals('json', Read.Entry.DetailType);
    CheckEquals(Entry.Timestamp, Read.Entry.Timestamp, 1 / 86400000);
  finally
    Tail.Free;
  end;
end;

{ TStoreTests }

procedure TStoreTests.SetUp;
begin
  { beside the test program: in the build's folder }
  FFolder := TPath.Combine(ExtractFilePath(ParamStr(0)), 'store');
end;

procedure TStoreTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
    TDirectory.Delete(FFolder, True);
end;

function NewEntry(ANumber: Integer; const AText: string): TLogEntry;
begin
  Result.Timestamp := EncodeDate(2026, 12, 25) + ANumber / 86400;
  Result.Level := TLogLevel(ANumber mod 6);
  Result.Tag := 'tag' + IntToStr(ANumber mod 3);
  Result.Text := AText;
  Result.Detail := if ANumber mod 2 = 0 then 'detail ' + IntToStr(ANumber) else '';
  Result.DetailType := if ANumber mod 2 = 0 then 'text' else '';
end;

procedure TStoreTests.Entries_ComeBackWhole;
begin
  var Store := TLogStore.Create(FFolder, 100000, 1024 * 1024 * 1024);
  try
    for var I := 0 to 999 do
      CheckEquals(I, Store.Add('app (1)', NewEntry(I, '메시지 ' + IntToStr(I))));
    { some still wait, some are in the file }
    Store.Flush;
    for var I := 1000 to 1099 do
      Store.Add('other (2)', NewEntry(I, 'message ' + IntToStr(I)));

    CheckEquals(1100, Store.Count);
    CheckEquals(0, Store.First);
    CheckEquals('메시지 0', Store.Text(0));
    CheckEquals('detail 0', Store.Detail(0));
    CheckEquals('', Store.Detail(1));
    CheckEquals('메시지 999', Store.Text(999));
    CheckEquals('message 1050', Store.Text(1050));
    CheckEquals('detail 1050', Store.Detail(1050));

    var Head := Store.Head(1050);
    CheckEquals('other (2)', Store.SourceName(Head.Source));
    CheckEquals('tag0', Store.TagName(Head.Tag));
    CheckEquals('text', Store.DetailTypeName(Head.DetailType));
    CheckTrue(Head.Level = TLogLevel(1050 mod 6));
    CheckTrue(Store.Has(1099));
    CheckFalse(Store.Has(1100));
  finally
    Store.Free;
  end;
  { its files go with it }
  CheckEquals(0, Length(TDirectory.GetFiles(FFolder)));
end;

procedure TStoreTests.Oldest_GoWhenOverTheLimit;
begin
  { 64 MB: two files of the store, and the third begins }
  var Store := TLogStore.Create(FFolder, 1000000, 64 * 1024 * 1024);
  try
    var Long := StringOfChar('x', 1024 * 1024);
    for var I := 0 to 79 do
    begin
      Store.Add('app (1)', NewEntry(I, IntToStr(I) + Long));
      Store.Flush;
    end;
    CheckTrue(Store.First > 0, 'the oldest went');
    CheckTrue(Store.Bytes <= Int64(96) * 1024 * 1024, 'within the limit and a file');
    CheckFalse(Store.Has(0));
    CheckTrue(Store.Has(79));
    CheckEquals(80, Store.First + Store.Count);
    CheckEquals('79', Copy(Store.Text(79), 1, 2));
    CheckEquals(IntToStr(Store.First), Copy(Store.Text(Store.First), 1, Length(IntToStr(Store.First))));
  finally
    Store.Free;
  end;
end;

procedure TStoreTests.Clear_KeepsTheNumbersGoingUp;
begin
  var Store := TLogStore.Create(FFolder, 100000, 1024 * 1024 * 1024);
  try
    for var I := 0 to 9 do
      Store.Add('app (1)', NewEntry(I, 'before'));
    Store.Clear;
    CheckEquals(0, Store.Count);
    var Number := Store.Add('app (1)', NewEntry(10, 'after'));
    CheckTrue(Number >= 10, 'a number is not given twice');
    CheckEquals('after', Store.Text(Number));
    CheckFalse(Store.Has(0));
  finally
    Store.Free;
  end;
end;

{ TReceiverTests }

procedure TReceiverTests.Allowed_Addresses;
begin
  var Receiver := TLogReceiver.Create;
  try
    CheckTrue(Receiver.Allowed('10.1.2.3'), 'no list: every one');
    Receiver.Allow('192.168.0., 10.1.2.3');
    CheckTrue(Receiver.Allowed('192.168.0.17'));
    CheckTrue(Receiver.Allowed('10.1.2.3'));
    CheckFalse(Receiver.Allowed('10.1.2.30'), 'a whole address is not a beginning');
    CheckFalse(Receiver.Allowed('192.168.1.17'));
    CheckTrue(Receiver.Allowed('127.0.0.1'), 'this computer always');
    Receiver.Allow('');
    CheckTrue(Receiver.Allowed('192.168.1.17'));
  finally
    Receiver.Free;
  end;
end;

initialization
  RegisterTest(TQueryTests);
  RegisterTest(TLineTests);
  RegisterTest(TStoreTests);
  RegisterTest(TReceiverTests);

end.
