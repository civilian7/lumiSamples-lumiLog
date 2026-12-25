unit LogView;

{ Which entries of the store are shown: those the choices let through (the levels, a time, a program, the tags and
  programs unchecked, the searches), by their numbers in the store, the oldest first.

  No window here: the main window sets the choices and shows the lines (a virtual list asks for each by its place).
  An entry is judged by its head, which is in memory; its message and detail are read from the disk only when
  something is searched. That takes time with a large store, so the entries can be judged a part at a time
  (BeginFill, FillSome), the window alive between the parts. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Diagnostics,
  System.Log,
  LogStore,
  LogQuery;
{$ENDREGION}

type
  TLogView = class
  private
    FStore: TLogStore;
    FShown: TList<Int64>;
    { while the entries are judged from the newest back: those found so far, the newest first. They come before
      FShown's, which are then the ones that came in meanwhile }
    FBack: TList<Int64>;
    FBackwards: Boolean;
    FLevels: TLogLevels;
    FFrom: TDateTime;
    FSource: string;
    FSearch: TLogQuery;
    FSteps: TArray<TLogQuery>;
    { a program closed: its entries before this one are shown no more }
    FClosed: TDictionary<string, Int64>;
    FHiddenTagNames: TStringList;
    FHiddenSourceNames: TStringList;
    { the names hidden, by their numbers in the store; a number past the end is one not looked at yet }
    FHiddenTags: TArray<Boolean>;
    FHiddenSources: TArray<Boolean>;
    { the entries are being judged again: from FFillNext on they are still to be looked at }
    FFilling: Boolean;
    FFillNext: Int64;
    function TagHidden(ANumber: Integer): Boolean;
    function SourceHidden(ANumber: Integer): Boolean;
    function GetCount: Integer;
    function GetItem(APlace: Integer): Int64;
  public
    constructor Create(AStore: TLogStore);
    destructor Destroy; override;
    { the tags and programs not shown, by their names }
    procedure Hide(ATags, ASources: TStrings);
    { ASource's entries so far are shown no more; what it sends from now on is }
    procedure CloseSource(const ASource: string);
    function Searching: Boolean;
    { by what is in memory: the level, the time, the program, the tag }
    function HeadShown(AEntry: Int64; const AHead: TStoredHead): Boolean;
    { by the searches: in the tag, the message and the detail }
    function TextShown(const ATag, AText, ADetail: string): Boolean;
    { every entry of the store judged again }
    procedure Fill;
    { the same a part at a time: BeginFill empties the view, and FillSome judges entries for about AMilliseconds,
      the oldest first, or with ANewestFirst the newest first (a list with the newest at the top then has its
      top at once, and grows downwards). True: all are judged. Meanwhile the view has those judged so far }
    procedure BeginFill(ANewestFirst: Boolean = False);
    function FillSome(AMilliseconds: Integer): Boolean;
    property Filling: Boolean read FFilling;
    { the filling going on began at the newest entry }
    property FillingBackwards: Boolean read FBackwards;
    { AEntry was just added to the store, with these texts: taken when it is let through. True: taken. While the
      entries are being judged again it is left for that to come to }
    function Add(AEntry: Int64; const AReceived: TLogEntry): Boolean;
    { the entries the store has dropped leave: how many, all at the start }
    function DropGone: Integer;
    procedure Clear;
    property Count: Integer read GetCount;
    { the entry at a place, 0 the oldest: its number in the store }
    property Items[APlace: Integer]: Int64 read GetItem; default;
    property Levels: TLogLevels read FLevels write FLevels;
    { the entries from this time on; 0: all }
    property From: TDateTime read FFrom write FFrom;
    { this program only; '': every one }
    property Source: string read FSource write FSource;
    { the search typed, and those fixed before it (search within the results): an entry matches every one }
    property Search: TLogQuery read FSearch write FSearch;
    property Steps: TArray<TLogQuery> read FSteps write FSteps;
  end;

implementation

constructor TLogView.Create(AStore: TLogStore);
begin
  inherited Create;
  FStore := AStore;
  FShown := TList<Int64>.Create;
  FBack := TList<Int64>.Create;
  FClosed := TDictionary<string, Int64>.Create;
  FHiddenTagNames := TStringList.Create;
  FHiddenSourceNames := TStringList.Create;
  FLevels := AllLogLevels;
end;

destructor TLogView.Destroy;
begin
  FShown.Free;
  FBack.Free;
  FClosed.Free;
  FHiddenTagNames.Free;
  FHiddenSourceNames.Free;
  inherited;
end;

procedure TLogView.Hide(ATags, ASources: TStrings);
begin
  FHiddenTagNames.Assign(ATags);
  FHiddenSourceNames.Assign(ASources);
  FHiddenTags := nil;
  FHiddenSources := nil;
end;

procedure TLogView.CloseSource(const ASource: string);
begin
  FClosed.AddOrSetValue(ASource, FStore.First + FStore.Count);
end;

function TLogView.Searching: Boolean;
begin
  Result := not FSearch.IsEmpty or (FSteps <> nil);
end;

{ each name is looked up once after the choice changes }
function TLogView.TagHidden(ANumber: Integer): Boolean;
begin
  if FHiddenTagNames.Count = 0 then
    Exit(False);

  for var I := Length(FHiddenTags) to ANumber do
    FHiddenTags := FHiddenTags + [FHiddenTagNames.IndexOf(FStore.TagName(I)) >= 0];
  Result := FHiddenTags[ANumber];
end;

function TLogView.SourceHidden(ANumber: Integer): Boolean;
begin
  if FHiddenSourceNames.Count = 0 then
    Exit(False);

  for var I := Length(FHiddenSources) to ANumber do
    FHiddenSources := FHiddenSources + [FHiddenSourceNames.IndexOf(FStore.SourceName(I)) >= 0];
  Result := FHiddenSources[ANumber];
end;

function TLogView.HeadShown(AEntry: Int64; const AHead: TStoredHead): Boolean;
begin
  Result := (AHead.Level in FLevels) and (AHead.Timestamp >= FFrom);
  if not Result then
    Exit;

  if TagHidden(AHead.Tag) or SourceHidden(AHead.Source) then
    Exit(False);

  if (FSource = '') and (FClosed.Count = 0) then
    Exit;

  var Name := FStore.SourceName(AHead.Source);
  Result := (FSource = '') or (FSource = Name);
  var Cut: Int64;
  if Result and FClosed.TryGetValue(Name, Cut) then
    Result := AEntry >= Cut;
end;

function TLogView.TextShown(const ATag, AText, ADetail: string): Boolean;
begin
  var Lower := LowerCase(ATag + #10 + AText + #10 + ADetail);
  for var I := 0 to High(FSteps) do
    if not FSteps[I].Matches(Lower) then
      Exit(False);
  Result := FSearch.Matches(Lower);
end;

procedure TLogView.Fill;
begin
  BeginFill;
  FillSome(MaxInt);
end;

procedure TLogView.BeginFill(ANewestFirst: Boolean);
begin
  FShown.Clear;
  FBack.Clear;
  FBackwards := ANewestFirst;
  FFillNext := if ANewestFirst then FStore.First + FStore.Count - 1 else FStore.First;
  FFilling := True;
end;

function TLogView.FillSome(AMilliseconds: Integer): Boolean;
const
  { entries between two looks at the clock }
  Batch = 256;
begin
  if not FFilling then
    Exit(True);

  var Search := Searching;
  var Watch := TStopwatch.StartNew;
  var Judged := 0;
  if FBackwards then
  begin
    { down to the oldest the store has now; what comes in meanwhile is newer than all of these (Add) }
    while FFillNext >= FStore.First do
    begin
      var Entry := FFillNext;
      var Head := FStore.Head(Entry);
      if HeadShown(Entry, Head) and
        (not Search or TextShown(FStore.TagName(Head.Tag), FStore.Text(Entry), FStore.Detail(Entry))) then
        FBack.Add(Entry);
      Dec(FFillNext);

      Inc(Judged);
      if (Judged mod Batch = 0) and (Watch.ElapsedMilliseconds >= AMilliseconds) then
        Exit(False);
    end;

    { in one list again, the oldest first }
    FBack.Reverse;
    FBack.AddRange(FShown);
    var Whole := FBack;
    FBack := FShown;
    FShown := Whole;
    FBack.Clear;
    FBackwards := False;
    FFilling := False;
    Exit(True);
  end;

  { the store's end is looked at each time: what comes in meanwhile is judged here too }
  while FFillNext < FStore.First + FStore.Count do
  begin
    var Entry := FFillNext;
    var Head := FStore.Head(Entry);
    if HeadShown(Entry, Head) and
      (not Search or TextShown(FStore.TagName(Head.Tag), FStore.Text(Entry), FStore.Detail(Entry))) then
      FShown.Add(Entry);
    Inc(FFillNext);

    Inc(Judged);
    if (Judged mod Batch = 0) and (Watch.ElapsedMilliseconds >= AMilliseconds) then
      Exit(False);
  end;
  FFilling := False;
  Result := True;
end;

function TLogView.Add(AEntry: Int64; const AReceived: TLogEntry): Boolean;
begin
  if FFilling and not FBackwards then
    Exit(False);

  Result := HeadShown(AEntry, FStore.Head(AEntry)) and
    (not Searching or TextShown(AReceived.Tag, AReceived.Text, AReceived.Detail));
  if Result then
    FShown.Add(AEntry);
end;

function TLogView.DropGone: Integer;
begin
  Result := 0;
  { the oldest: at FBack's end while that is filled }
  while (Result < FBack.Count) and (FBack[FBack.Count - 1 - Result] < FStore.First) do
    Inc(Result);
  if Result > 0 then
    FBack.DeleteRange(FBack.Count - Result, Result);

  var Front := 0;
  while (Front < FShown.Count) and (FShown[Front] < FStore.First) do
    Inc(Front);
  if Front > 0 then
    FShown.DeleteRange(0, Front);
  Inc(Result, Front);
  if FFilling and not FBackwards and (FFillNext < FStore.First) then
    FFillNext := FStore.First;
end;

procedure TLogView.Clear;
begin
  FShown.Clear;
  FBack.Clear;
  FBackwards := False;
  FFilling := False;
end;

function TLogView.GetCount: Integer;
begin
  Result := FBack.Count + FShown.Count;
end;

function TLogView.GetItem(APlace: Integer): Int64;
begin
  Result := if APlace < FBack.Count then FBack[FBack.Count - 1 - APlace] else FShown[APlace - FBack.Count];
end;

end.
