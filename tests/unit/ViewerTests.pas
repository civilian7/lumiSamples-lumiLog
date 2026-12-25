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
  LogPresets,
  LogSources,
  LogStore,
  LogView,
  LogDetail,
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
    procedure Slashes_AreARegularExpression;
    procedure Presets_WrittenAndReadBack;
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
    procedure Read_InAnyOrder;
    procedure Levels_AreCounted;
  end;

  TViewTests = class(TTestCase)
  strict private
    FFolder: string;
    FStore: TLogStore;
    FView: TLogView;
    function Put(const ASource, ATag, AText: string; ALevel: TLogLevel; const ADetail: string = ''): Int64;
    function Texts: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Everything_ByDefault;
    procedure Levels_Source_AndHiddenNames;
    procedure Searches_LookInTheDetailToo;
    procedure Closed_HidesWhatCameBefore;
    procedure Gone_LeaveTheStart;
    procedure Fill_APartAtATime;
    procedure Fill_FromTheNewest;
  end;

  TDetailTests = class(TTestCase)
  published
    procedure Json_AtTheEndOfAMessage;
    procedure Detail_ByItsKind;
    procedure Bytes_AndHex;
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

procedure TQueryTests.Slashes_AreARegularExpression;
begin
  var Query := TLogQuery.Parse('/time(out|d out)/ db');
  CheckTrue(Query.Matches('db: the call timed out'));
  CheckTrue(Query.Matches('db timeout'));
  CheckFalse(Query.Matches('db: time is up'));
  CheckFalse(Query.Matches('http timeout'));
  CheckEquals(1, Length(Query.Patterns));
  CheckEquals('time(out|d out)', Query.Patterns[0]);
  CheckEquals(1, Length(Query.Terms));

  { a path is words, and so is what is not a right expression }
  CheckTrue(TLogQuery.Parse('/var/log').Matches('open /var/log/app.log'));
  CheckEquals(0, Length(TLogQuery.Parse('/var/log').Patterns));
  CheckTrue(TLogQuery.Parse('/a(b/').Matches('x /a(b/ y'));
  CheckFalse(TLogQuery.Parse('NOT /e\d+/').Matches('code e42'));

  CheckEquals('(?i)a\.b\(c\)', MarkPattern('a.b(c)'));
  CheckEquals('(?i)e\d+', MarkPattern('/e\d+/'));
end;

procedure TQueryTests.Presets_WrittenAndReadBack;
begin
  var Presets: TArray<TFilterPreset>;
  SetLength(Presets, 2);
  Presets[0].Name := 'errors of the db';
  Presets[0].Levels := [llError, llFatal];
  Presets[0].Source := 'WebApi (1)';
  Presets[0].Search := 'timeout OR "connection reset"';
  Presets[0].Steps := ['db', '/e\d+/'];
  Presets[0].HiddenTags := ['cache', ''];
  Presets[0].HiddenSources := nil;
  Presets[1].Name := 'all';
  Presets[1].Levels := AllLogLevels;

  var Back := ReadPresets(WritePresets(Presets));
  CheckEquals(2, Length(Back));
  CheckEquals('errors of the db', Back[0].Name);
  CheckTrue(Back[0].Levels = [llError, llFatal]);
  CheckEquals('WebApi (1)', Back[0].Source);
  CheckEquals('timeout OR "connection reset"', Back[0].Search);
  CheckEquals(2, Length(Back[0].Steps));
  CheckEquals('/e\d+/', Back[0].Steps[1]);
  CheckEquals(2, Length(Back[0].HiddenTags));
  CheckEquals('', Back[0].HiddenTags[1]);
  CheckEquals(0, Length(Back[0].HiddenSources));
  CheckTrue(Back[1].Levels = AllLogLevels);
  CheckEquals(0, Length(ReadPresets('')));

  CheckEquals('12 ms', SpanText(12 / 86400000));
  CheckEquals('1.234 s', SpanText(1234 / 86400000));
  CheckEquals('2:03.400', SpanText(123400 / 86400000));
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

{ the store keeps a part of a file in memory: the entries are the same whichever way they are read, those lying
  over the end of a part too }
procedure TStoreTests.Read_InAnyOrder;
begin
  var Store := TLogStore.Create(FFolder, 100000, 1024 * 1024 * 1024);
  try
    var Long := StringOfChar('x', 700);
    for var I := 0 to 4999 do
      Store.Add('app (1)', NewEntry(I, IntToStr(I) + ' ' + Long + ' ' + IntToStr(I)));

    for var I := 4999 downto 0 do
      CheckEquals(IntToStr(I) + ' ' + Long + ' ' + IntToStr(I), Store.Text(I));
    for var I := 0 to 4999 do
      CheckEquals(if I mod 2 = 0 then 'detail ' + IntToStr(I) else '', Store.Detail(I));
    var Step := 0;
    for var I := 0 to 4999 do
    begin
      Step := (Step + 1777) mod 5000;
      CheckEquals(IntToStr(Step), Copy(Store.Text(Step), 1, Length(IntToStr(Step))));
    end;
  finally
    Store.Free;
  end;
end;

procedure TStoreTests.Levels_AreCounted;
begin
  var Store := TLogStore.Create(FFolder, 100000, 1024 * 1024 * 1024);
  try
    for var I := 0 to 99 do
    begin
      var Entry := NewEntry(I, 'entry');
      Entry.Level := if I mod 10 = 0 then llError else if I mod 10 = 1 then llWarning else llInfo;
      Store.Add('app (1)', Entry);
    end;
    CheckEquals(10, Store.LevelCount(llError));
    CheckEquals(10, Store.LevelCount(llWarning));
    CheckEquals(80, Store.LevelCount(llInfo));
    Store.Clear;
    CheckEquals(0, Store.LevelCount(llError));
  finally
    Store.Free;
  end;
end;

{ TViewTests }

procedure TViewTests.SetUp;
begin
  { beside the test program: in the build's folder }
  FFolder := TPath.Combine(ExtractFilePath(ParamStr(0)), 'view');
  FStore := TLogStore.Create(FFolder, 100000, 1024 * 1024 * 1024);
  FView := TLogView.Create(FStore);
end;

procedure TViewTests.TearDown;
begin
  FView.Free;
  FStore.Free;
  if TDirectory.Exists(FFolder) then
    TDirectory.Delete(FFolder, True);
end;

function TViewTests.Put(const ASource, ATag, AText: string; ALevel: TLogLevel; const ADetail: string): Int64;
begin
  var Entry := Default(TLogEntry);
  Entry.Timestamp := Now;
  Entry.Level := ALevel;
  Entry.Tag := ATag;
  Entry.Text := AText;
  Entry.Detail := ADetail;
  Result := FStore.Add(ASource, Entry);
  FView.Add(Result, Entry);
end;

{ the messages shown, with commas between }
function TViewTests.Texts: string;
begin
  Result := '';
  for var I := 0 to FView.Count - 1 do
    Result := if I = 0 then FStore.Text(FView[I]) else Result + ',' + FStore.Text(FView[I]);
end;

procedure TViewTests.Everything_ByDefault;
begin
  Put('a (1)', 'http', 'one', llTrace);
  Put('b (2)', 'db', 'two', llFatal);
  CheckEquals('one,two', Texts);
  FView.Fill;
  CheckEquals('one,two', Texts, 'filled again');
  FView.Clear;
  CheckEquals(0, FView.Count);
end;

procedure TViewTests.Levels_Source_AndHiddenNames;
begin
  Put('a (1)', 'http', 'one', llInfo);
  Put('b (2)', 'db', 'two', llError);
  Put('a (1)', 'db', 'three', llError);
  Put('b (2)', 'cache', 'four', llInfo);

  FView.Levels := [llError];
  FView.Fill;
  CheckEquals('two,three', Texts);
  CheckFalse(FView.Add(Put('a (1)', 'http', 'five', llInfo), Default(TLogEntry)), 'a level not shown');

  FView.Levels := AllLogLevels;
  FView.Source := 'a (1)';
  FView.Fill;
  CheckEquals('one,three,five', Texts);

  FView.Source := '';
  var Tags := TStringList.Create;
  var Sources := TStringList.Create;
  try
    Tags.Add('db');
    FView.Hide(Tags, Sources);
    FView.Fill;
    CheckEquals('one,four,five', Texts);

    Sources.Add('b (2)');
    FView.Hide(Tags, Sources);
    FView.Fill;
    CheckEquals('one,five', Texts);
    { a tag not seen before the choice was made }
    Put('a (1)', 'queue', 'six', llInfo);
    Put('a (1)', 'db', 'seven', llInfo);
    CheckEquals('one,five,six', Texts);

    Tags.Clear;
    Sources.Clear;
    FView.Hide(Tags, Sources);
    FView.Fill;
    CheckEquals(7, FView.Count);
  finally
    Tags.Free;
    Sources.Free;
  end;
end;

procedure TViewTests.Searches_LookInTheDetailToo;
begin
  Put('a (1)', 'http', 'GET /orders', llInfo);
  Put('a (1)', 'http', 'response', llInfo, '{"Orders":3}');
  Put('a (1)', 'db', 'select', llInfo, 'from orders where paid');
  Put('a (1)', 'db', 'commit', llInfo);

  CheckFalse(FView.Searching);
  FView.Search := TLogQuery.Parse('orders');
  CheckTrue(FView.Searching);
  FView.Fill;
  CheckEquals('GET /orders,response,select', Texts);

  { within the results: both must match; the tag is looked in as well }
  FView.Steps := [TLogQuery.Parse('orders')];
  FView.Search := TLogQuery.Parse('db');
  FView.Fill;
  CheckEquals('select', Texts);
  Put('a (1)', 'db', 'orders again', llInfo);
  Put('a (1)', 'http', 'orders elsewhere', llInfo);
  CheckEquals('select,orders again', Texts);

  FView.Steps := nil;
  FView.Search := TLogQuery.Parse('');
  FView.Fill;
  CheckEquals(6, FView.Count);
end;

procedure TViewTests.Closed_HidesWhatCameBefore;
begin
  Put('a (1)', 'http', 'one', llInfo);
  Put('b (2)', 'http', 'two', llInfo);
  FView.CloseSource('a (1)');
  FView.Fill;
  CheckEquals('two', Texts);
  Put('a (1)', 'http', 'three', llInfo);
  CheckEquals('two,three', Texts, 'back with what it sends now');
end;

procedure TViewTests.Gone_LeaveTheStart;
begin
  { a store of two files of 32 MB at most: the first goes when the third begins }
  FView.Free;
  FStore.Free;
  FStore := TLogStore.Create(FFolder, 1000000, 64 * 1024 * 1024);
  FView := TLogView.Create(FStore);

  var Long := StringOfChar('x', 1024 * 1024);
  for var I := 0 to 79 do
  begin
    Put('a (1)', 'http', IntToStr(I) + Long, llInfo);
    FStore.Flush;
  end;
  CheckEquals(80, FView.Count);
  var Gone := FView.DropGone;
  CheckTrue(Gone > 0);
  CheckEquals(FStore.Count, FView.Count);
  CheckEquals(FStore.First, FView[0]);
  CheckEquals(0, FView.DropGone, 'once');
end;

procedure TViewTests.Fill_APartAtATime;
begin
  for var I := 0 to 1999 do
    Put('a (1)', 'http', if I mod 4 = 0 then 'order ' + IntToStr(I) else 'other ' + IntToStr(I), llInfo);

  FView.Search := TLogQuery.Parse('order');
  FView.BeginFill;
  CheckTrue(FView.Filling);
  CheckEquals(0, FView.Count);

  { no time allowed: a few entries at each call }
  CheckFalse(FView.FillSome(0));
  var Parts := 1;
  CheckTrue(FView.Count > 0);
  CheckTrue(FView.Count < 500);
  { what comes in meanwhile is left for the filling to come to, in its place }
  Put('a (1)', 'http', 'order late', llInfo);
  while not FView.FillSome(0) do
    Inc(Parts);
  CheckTrue(Parts > 2, 'in several parts');
  CheckFalse(FView.Filling);
  CheckEquals(501, FView.Count);
  CheckEquals('order 0', FStore.Text(FView[0]));
  CheckEquals('order 1996', FStore.Text(FView[499]));
  CheckEquals('order late', FStore.Text(FView[500]));

  { and after it, taken as it comes }
  Put('a (1)', 'http', 'order after', llInfo);
  CheckEquals(502, FView.Count);
  CheckTrue(FView.FillSome(0), 'nothing to do');
end;

procedure TViewTests.Fill_FromTheNewest;
begin
  for var I := 0 to 1999 do
    Put('a (1)', 'http', if I mod 4 = 0 then 'order ' + IntToStr(I) else 'other ' + IntToStr(I), llInfo);

  FView.Search := TLogQuery.Parse('order');
  FView.BeginFill(True);
  CheckTrue(FView.FillingBackwards);
  CheckFalse(FView.FillSome(0));
  { the newest are there first, at the end as always }
  var Found := FView.Count;
  CheckTrue((Found > 0) and (Found < 500));
  CheckEquals('order 1996', FStore.Text(FView[Found - 1]));
  CheckEquals('order ' + IntToStr(1996 - 4 * (Found - 1)), FStore.Text(FView[0]));

  { what comes in meanwhile is taken at once, after them }
  Put('a (1)', 'http', 'order late', llInfo);
  Put('a (1)', 'http', 'other late', llInfo);
  CheckEquals(Found + 1, FView.Count);
  CheckEquals('order late', FStore.Text(FView[Found]));

  var Parts := 1;
  while not FView.FillSome(0) do
  begin
    Inc(Parts);
    CheckEquals('order late', FStore.Text(FView[FView.Count - 1]), 'the end stays while the start grows');
  end;
  CheckTrue(Parts > 2, 'in several parts');
  CheckFalse(FView.Filling);
  CheckFalse(FView.FillingBackwards);
  CheckEquals(501, FView.Count);
  CheckEquals('order 0', FStore.Text(FView[0]));
  CheckEquals('order 4', FStore.Text(FView[1]));
  CheckEquals('order 1996', FStore.Text(FView[499]));
  CheckEquals('order late', FStore.Text(FView[500]));

  { the same as filling from the oldest }
  FView.Fill;
  CheckEquals(501, FView.Count);
  CheckEquals('order 0', FStore.Text(FView[0]));
  CheckEquals('order late', FStore.Text(FView[500]));
end;

{ TDetailTests }

function Entry(const AText, ADetail, ADetailType: string): TLogEntry;
begin
  Result := Default(TLogEntry);
  Result.Text := AText;
  Result.Detail := ADetail;
  Result.DetailType := ADetailType;
end;

procedure TDetailTests.Json_AtTheEndOfAMessage;
begin
  var Before, Pretty: string;
  CheckTrue(SplitJson('response 12: {"status":200}', Before, Pretty));
  CheckEquals('response 12:', Before);
  CheckTrue(Pos('"status"', Pretty) > 0);
  CheckTrue(Pos(#10, Pretty) > 0, 'over several lines');
  CheckFalse(SplitJson('list[3] is empty', Before, Pretty));
  CheckFalse(SplitJson('no brace here', Before, Pretty));
  CheckFalse(SplitJson('{broken]', Before, Pretty));

  var Parts := DetailPartsOf(Entry('response 12: {"status":200}', '', ''), False, False);
  CheckEquals('response 12:', Parts.Message);
  CheckEquals(SyntaxJson, Parts.Syntax);
  CheckTrue(Parts.Body <> '');

  { as it came }
  Parts := DetailPartsOf(Entry('response 12: {"status":200}', '', ''), True, False);
  CheckEquals('response 12: {"status":200}', Parts.Message);
  CheckEquals('', Parts.Body);
end;

procedure TDetailTests.Detail_ByItsKind;
begin
  var Parts := DetailPartsOf(Entry('query', 'select 1', 'sql'), False, False);
  CheckEquals('query', Parts.Message);
  CheckEquals('select 1', Parts.Body);
  CheckEquals('SYNTAX_SQL', Parts.Syntax);

  Parts := DetailPartsOf(Entry('saved', '{"id":1}', ''), False, False);
  CheckEquals(SyntaxJson, Parts.Syntax);
  CheckTrue(Pos(#10, Parts.Body) > 0);

  Parts := DetailPartsOf(Entry('plain', 'just words', ''), False, False);
  CheckEquals(SyntaxText, Parts.Syntax);
  CheckEquals('just words', Parts.Body);
  CheckTrue(Parts.Bytes = nil);
end;

procedure TDetailTests.Bytes_AndHex;
begin
  { bytes sent with the message }
  var Parts := DetailPartsOf(Entry('packet', 'AAEC/w==', 'binary'), False, False);
  CheckEquals(4, Length(Parts.Bytes));
  CheckEquals(255, Parts.Bytes[3]);
  CheckFalse(Parts.MessageIsBytes);
  CheckEquals('00 01 02 FF', HexText(Parts.Bytes));

  { the message itself is bytes }
  Parts := DetailPartsOf(Entry('a' + #1 + 'b', '', ''), False, False);
  CheckTrue(Parts.MessageIsBytes);
  CheckEquals(3, Length(Parts.Bytes));
  CheckFalse(IsBinaryText('tab' + #9 + 'and' + #13#10 + 'lines'));

  { as bytes: the detail's, or the message's }
  Parts := DetailPartsOf(Entry('AB', 'xyz', ''), False, True);
  CheckEquals('78 79 7A', HexText(Parts.Bytes));
  CheckEquals('', Parts.Body);
  Parts := DetailPartsOf(Entry('AB', '', ''), False, True);
  CheckEquals('41 42', HexText(Parts.Bytes));

  var Many: TBytes;
  SetLength(Many, 17);
  CheckEquals(2, Length(HexText(Many).Split([#13#10])));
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
  RegisterTest(TViewTests);
  RegisterTest(TDetailTests);
  RegisterTest(TReceiverTests);

end.
