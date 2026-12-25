unit MainForm;

{ The viewer's window: the entries of every program that sends its log here (System.Log.Relay: a named pipe, UDP)
  and of the log files opened, in one list; what is shown is chosen by program, level, tag and text.

  Everything received is kept in FStore, on the disk (LogStore): in memory a head for each entry only. The list
  (Viewer) holds the newest of those the filters let through, a long message cut to its start, and is filled
  again from FStore when a filter changes or the pause ends. The detail window reads the whole entry from FStore. }

interface

{ The list's date column and the widths of its columns (TLogViewer: Visibility.ShowDate, ColumnWidth,
  OnColumnResized). Until the library has them the define stays off: the date is then shown in the time's column. }
{$DEFINE LOGVIEWER_COLUMNS}


{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Log,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Base.Forms,
  Vcl.Menus,
  LogTitle,
  Launcher.Prompt,
  Vcl.Forms,
  Vcl.ActionList,
  Vcl.StdActns,
  Vcl.Bar,
  Vcl.Timers,
  Vcl.StatusBar,
  Vcl.Panel,
  Vcl.Labels,
  Vcl.Edit,
  Vcl.ComboBox,
  Vcl.ButtonEdit,
  Vcl.Buttons,
  Vcl.CheckGroup,
  Vcl.Splitter,
  Vcl.TextViewer,
  Vcl.HexViewer,
  Vcl.TextEditor.CodeEditor,
  Vcl.LogViewer,
  LogSources,
  LogStore,
  LogArchive,
  LogQuery,
  LogLang,
  LogSettings;
{$ENDREGION}

type
  TMainWindow = class(TForm)
  published
    TitleBar: TTitleBar;
    LanguageButton: TButton;
    ThemeButton: TButton;
    MenuBar: TMenuBar;
    FilterBar: TPanel;
    ListenButton: TSpeedButton;
    PinButton: TSpeedButton;
    SourceLabel: TLabel;
    SourceCombo: TComboBox;
    LevelLabel: TLabel;
    LevelEdit: TDropdownEdit;
    TagLabel: TLabel;
    TagEdit: TEdit;
    TextLabel: TLabel;
    TextEdit: TEdit;
    StatusBar: TStatusBar;
    DetailPanel: TPanel;
    DetailBar: TToolBar;
    DetailText: TTextViewer;
    DetailCode: TCodeEditor;
    DetailHex: THexViewer;
    DetailSplitter: TSplitter;
    Viewer: TLogViewer;
    Actions: TActionList;
    ReceiveTimer: TTimer;
    FilterTimer: TTimer;
    ActSearchWithin: TAction;
    ActSearchReset: TAction;
    ActClearFilters: TAction;
    ActColumnDate: TAction;
    ActColumnTime: TAction;
    ActColumnLevel: TAction;
    ActColumnTag: TAction;
    ActColumnSource: TAction;
    ActOpen: TAction;
    ActOpenKept: TAction;
    ActSave: TAction;
    ActCloseSource: TAction;
    ActBookmarkNext: TAction;
    ActBookmarkPrevious: TAction;
    ActBookmarkClear: TAction;
    ActFromAll: TAction;
    ActFromNow: TAction;
    ActFromFive: TAction;
    ActFromHour: TAction;
    ActFromToday: TAction;
    ActExit: TAction;
    ActCopy: TEditAction;
    ActSelectAll: TEditAction;
    ActFind: TAction;
    ActFindNext: TAction;
    ActFindPrevious: TAction;
    ActClear: TAction;
    ActPause: TAction;
    ActAutoScroll: TAction;
    ActNewestFirst: TAction;
    ActDetail: TAction;
    ActPipe: TAction;
    ActUdp: TAction;
    ActUdpAny: TAction;
    ActAbout: TAction;
    ActOptions: TAction;
    ActUsage: TAction;
    ActHelp: TAction;
    ActUpdate: TAction;
    procedure FormCreate(Sender: TObject);
    procedure PlaceTitleTools(Sender: TObject);
    procedure LanguageClick(Sender: TObject);
    procedure ThemeClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormDropFiles(Sender: TObject; const AFiles: TArray<string>; X, Y: Single);
    procedure ReceiveTimerTimer(Sender: TObject);
    procedure SourceComboChange(Sender: TObject);
    procedure TagEditChange(Sender: TObject);
    procedure TextEditChange(Sender: TObject);
    procedure TextEditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FilterTimerTimer(Sender: TObject);
    procedure SearchWithinExecute(Sender: TObject);
    procedure SearchResetExecute(Sender: TObject);
    procedure ClearFiltersExecute(Sender: TObject);
    procedure ColumnExecute(Sender: TObject);
    procedure OpenKeptExecute(Sender: TObject);
    procedure CloseSourceExecute(Sender: TObject);
    procedure BookmarkExecute(Sender: TObject);
    procedure FromExecute(Sender: TObject);
    procedure DetailCopyAllClick(Sender: TObject);
    procedure DetailCopyMessageClick(Sender: TObject);
    procedure DetailCopyBodyClick(Sender: TObject);
    procedure DetailSaveClick(Sender: TObject);
    procedure DetailWrapClick(Sender: TObject);
    procedure DetailRawClick(Sender: TObject);
    procedure DetailHexClick(Sender: TObject);
    procedure FindExecute(Sender: TObject);
    procedure FindNextExecute(Sender: TObject);
    procedure FindPreviousExecute(Sender: TObject);
    procedure ViewerSelectionChanged(Sender: TObject);
    procedure OpenExecute(Sender: TObject);
    procedure SaveExecute(Sender: TObject);
    procedure ExitExecute(Sender: TObject);
    procedure ClearExecute(Sender: TObject);
    procedure PauseExecute(Sender: TObject);
    procedure AutoScrollExecute(Sender: TObject);
    procedure NewestFirstExecute(Sender: TObject);
    procedure DetailExecute(Sender: TObject);
    procedure PipeExecute(Sender: TObject);
    procedure UdpExecute(Sender: TObject);
    procedure UdpAnyExecute(Sender: TObject);
    procedure AboutExecute(Sender: TObject);
    procedure OptionsExecute(Sender: TObject);
    procedure UsageExecute(Sender: TObject);
    procedure HelpExecute(Sender: TObject);
    procedure UpdateExecute(Sender: TObject);
  private
    FReceiver: TLogReceiver;
    FTails: TObjectList<TLogFileTail>;
    FStore: TLogStore;
    { what programs sent, kept a file a day; nil when not kept }
    FArchive: TLogArchive;
    { the levels let through }
    FLevels: TLogLevels;
    { the entries from this time on are shown; 0: all }
    FFrom: TDateTime;
    { a program closed: its entries before this one are shown no more }
    FClosed: TDictionary<string, Int64>;
    { the entries the filters let through, by their numbers in the store, the oldest first: the list is virtual and
      asks for each line it draws (ViewerGetEntry) }
    FShown: TList<Int64>;
    { the tags and programs unchecked in the list's headers, by their numbers in the store; a number past the end
      is one not looked at yet (TagHidden, SourceHidden) }
    FHiddenTags: TArray<Boolean>;
    FHiddenSources: TArray<Boolean>;
    { the programs and files seen, in the order of SourceCombo after its first item (all of them) }
    FSources: TStringList;
    FPipeName: string;
    FUdpPort: Word;
    FUdpAny: Boolean;
    { the command line named them: the options do not change them in this run }
    FPipeFixed: Boolean;
    FUdpFixed: Boolean;
    { the form's texts, for a change of the language }
    FTexts: TFormTexts;
    { the title bar's buttons, on a ground of their own before the window's own buttons }
    FTitleTools: TTitleTools;
    FTitleMenu: TPopupMenu;
    { shown while there is a new version }
    FProgram: TProgramChip;
    FPaused: Boolean;
    FLost: Int64;
    FStatusShown: string;
    FTicks: Integer;
    { the search typed in TextEdit, and those fixed before it (search within the results): an entry is shown
      when it matches every one of them }
    FSearch: TLogQuery;
    FSearchSteps: TArray<TLogQuery>;
    FSearchStepTexts: TArray<string>;
    { where the last find stopped, a place in the list as shown; -1: nowhere yet }
    FFindPlace: Integer;
    { LevelEdit's dropdown: a check for each level }
    FLevelChecks: TCheckGroup;
    { the syntax DetailCode has now: a resource's name, '' none yet }
    FDetailSyntax: string;
    { the entry the detail window shows, whole (from the store), and whether there is one }
    FDetailEntry: TLogEntry;
    FDetailShown: Boolean;
    { the detail window's toolbar: lines wrapped, as it came (JSON not laid out), as bytes }
    FDetailWrap: Boolean;
    FDetailRaw: Boolean;
    FDetailHex: Boolean;
    procedure DetailParts(out AMessage, ABody, ASyntax: string; out ABytes: TBytes);
    function DetailHead: string;
    function DetailBodyText: string;
    procedure ShowDetailEntry;
    procedure ShowDetailBody(const ABody, ASyntax: string; const ABytes: TBytes; AHeadLines: Integer);
    function HeadShown(AEntry: Int64; const AHead: TStoredHead): Boolean;
    function TextShown(const ATag, AText, ADetail: string): Boolean;
    function StoredShown(AEntry: Int64; const AHead: TStoredHead): Boolean;
    function StoredEntry(AEntry: Int64): TLogEntry;
    function StoredAt(ARow: Integer): Int64;
    function TagHidden(ANumber: Integer): Boolean;
    function SourceHidden(ANumber: Integer): Boolean;
    procedure ViewerGetEntry(ASender: TObject; AIndex: Integer; var AEntry: TLogEntry);
    procedure ViewerColumnValues(ASender: TObject; AColumn: TLogColumn; var AValues: TArray<string>);
    function Searching: Boolean;
    procedure ShowSearchSteps;
    procedure ShowSearchTerms;
    procedure LevelCheck(ASender: TObject; AIndex: Integer);
    procedure ApplyLevels;
    procedure Find(AForward: Boolean);
    procedure ApplySettings;
    procedure ApplyColumns;
    {$IFDEF LOGVIEWER_COLUMNS}
    procedure ViewerColumnResized(ASender: TObject; AColumn: TLogColumn);
    {$ENDIF}
    procedure ShowButtons;
    procedure ArrangeFilterBar;
    procedure ViewerFilterChanged(Sender: TObject);
    procedure KeepSettings;
    procedure FollowNextDay;
    procedure ReadCommandLine;
    procedure AddSource(const ASource: string);
    procedure AddEntries(const AEntries: TArray<TReceivedEntry>; AKeep: Boolean);
    function SourceShown(const ASource: string): Boolean;
    function ShownEntry(AEntry: Int64; const AHead: TStoredHead; const AText: string): TLogEntry;
    procedure FillViewer;
    procedure OpenFile(const AFileName: string);
    procedure StartPipe;
    procedure StartUdp;
    procedure ShowDetail;
    procedure ShowStatus;
    procedure OpenArchive;
    function LanguageChoice(const ACode: string): TMenuClickEvent;
    function ThemeChoice(AScheme: Integer): TMenuClickEvent;
    procedure WMNCHitTest(var Message: TWMNCHitTest); message WM_NCHITTEST;
    procedure ShowLanguage;
    procedure ShowUpdate(Sender: TObject);
    procedure ProgramClick(Sender: TObject);
    procedure SecondInstance(Sender: TObject; const AArgs: TStringArray; const ADirectory: string);
  end;

var
  MainWindow: TMainWindow;

implementation

{$REGION 'uses'}
uses
  System.NetEncoding,
  System.IOUtils,
  System.AppInfo,
  System.Math,
  System.Json,
  System.Log.Relay,
  System.UITypes,
  Winapi.Windows,
  Winapi.ShellAPI,
  Vcl.LogHighlighter,
  Vcl.Clipbrd,
  Vcl.Dialogs,
  Vcl.Styles,
  OptionsForm,
  KeptForm;
{$ENDREGION}

{$R *.form}

const
  AppVersion = '1.1.0';
  { a message's letters in the list: a longer one is cut there, and whole in the detail window }
  ShownLetters = 400;
  SpoolFolder = 'spool';
  DateFormat = 'yyyy-mm-dd';
  TimeFormat = 'hh:nn:ss.zzz';
  ArchiveFolder = 'received';
  { a file's bytes read at one tick of the timer: a large file comes in over several ticks, the window alive }
  FileBytesPerTick = 4 * 1024 * 1024;
  { the timer's ticks between two looks for the next day's file }
  NextDayTicks = 20;
  LogFilter = '로그 파일 (*.log)|*.log|모든 파일 (*.*)|*.*';

  LevelDropdownHeight = 148;

  SAllSources = '(모두)';
  SLost = '%d건이 유실되었습니다';
  SPipeOn = '파이프 %s (%d)';
  SPipeTaken = '파이프 %s 사용 중';
  SUdpOn = 'UDP %d';
  SUdpAnyOn = 'UDP %d (모든 PC)';
  SUdpFailed = 'UDP %d 열지 못함';
  SPaused = '일시 정지';
  SCount = '%d / %d';
  SOpenFailed = '파일을 열지 못했습니다.';
  SSaveFailed = '파일을 저장하지 못했습니다.';
  SLostTag = 'lumiLog';
  SUsage = 'lumiLog [파일.log ...] [--pipe=이름] [--udp=포트] [--udp-any] [--no-pipe] [--no-udp]' + #13#10#13#10 +
    '--pipe=이름    받을 파이프의 이름' + #13#10 +
    '--udp=포트     받을 UDP 포트' + #13#10 +
    '--udp-any      다른 PC 에서 보낸 것도 받기' + #13#10 +
    '--no-pipe      파이프로 받지 않기' + #13#10 +
    '--no-udp       UDP 로 받지 않기' + #13#10 +
    '--new          이미 떠 있는 뷰어와 따로 띄우기';
  SListenStart = '듣기 시작';
  SListenPause = '듣기 일시 중지';
  SPin = '위치 고정';
  SBinaryMessage = '(바이너리 %d바이트)';
  SDetailInfo = '%s  %d B';
  DetailFilter = '모든 파일 (*.*)|*.*';

  { the detail's head: the lines it may take when a body follows, and a line's height }
  MaxHeadLines = 6;
  HeadLineHeight = 18;
  HeadPadding = 8;
  SNotFound = '찾을 수 없습니다: %s';
  SSearchSteps = '결과 내 검색: ';
  SStepMark = '  ›  ';

  { what is found: black on yellow, in a light theme and a dark one }

{ ---- the window ---- }

procedure TMainWindow.FormCreate(Sender: TObject);
begin
  FReceiver := TLogReceiver.Create;
  FTails := TObjectList<TLogFileTail>.Create(True);
  FStore := TLogStore.Create(TPath.Combine(TAppInfo.Paths.Cache, SpoolFolder), Settings.MaxStored,
    Int64(Settings.MaxStoredMB) * 1024 * 1024);
  FShown := TList<Int64>.Create;
  Viewer.OnGetEntry := ViewerGetEntry;
  Viewer.OnGetColumnValues := ViewerColumnValues;
  Viewer.VirtualMode := True;
  { the widths until the user drags them: the list does not look at every entry for them }
  Viewer.SourceColumnChars := 22;
  Viewer.TagColumnChars := 14;
  OpenArchive;
  FTitleTools := TTitleTools.Create(Self);
  FTitleTools.Parent := TitleBar;
  LanguageButton.Parent := FTitleTools;
  ThemeButton.Parent := FTitleTools;
  FProgram := TProgramChip.Create(Self);
  FProgram.Parent := TitleBar;
  FProgram.OnClick := ProgramClick;
  FProgram.ShowText('lumiLog v' + AppVersion);
  OnUpdateChange := ShowUpdate;
  ShowUpdate(nil);
  { the files followed are opened again after an update }
  UpdateParameters :=
    function: string
    begin
      Result := '';
      for var Tail in FTails do
        Result := Result + ' "' + Tail.FileName + '"';
      Result := Trim(Result);
    end;
  PlaceTitleTools(nil);
  { once the window is there }
  TThread.ForceQueue(nil,
    procedure
    begin
      WatchForUpdate(Settings.CheckUpdates);
    end);
  FTexts := TFormTexts.Create(Self);
  FTexts.Translate;
  Application.OnSecondInstance := SecondInstance;
  FLevels := AllLogLevels;
  FClosed := TDictionary<string, Int64>.Create;
  ActFromAll.Checked := True;
  FSources := TStringList.Create;
  FPipeName := if Settings.PipeName = '' then LogRelayPipeName else Settings.PipeName;
  FFindPlace := -1;
  FUdpPort := if (Settings.UdpPort > 0) and (Settings.UdpPort <= High(Word)) then Settings.UdpPort
    else LOG_RELAY_UDP_PORT;

  { the control listens to this program's own log by default: only what is received is shown here }
  Viewer.UnsubscribeFromLog;
  { the only rule is the text searched for (ShowSearchTerms): no other rule may take its place in a line }
  Viewer.HighlightRules.Clear;
  SourceCombo.Items.Add(Tr(SAllSources));
  SourceCombo.ItemIndex := 0;

  FLevelChecks := TCheckGroup.Create(Self);
  for var Level := Low(TLogLevel) to High(TLogLevel) do
    FLevelChecks.Items.Add(Level.ToString);
  FLevelChecks.CheckAll;
  FLevelChecks.OnItemCheck := LevelCheck;
  LevelEdit.DropdownControl := FLevelChecks;
  LevelEdit.DropdownHeight := LevelDropdownHeight;
  ApplyLevels;
  ArrangeFilterBar;

  ApplySettings;
  ReadCommandLine;

  if ActPipe.Checked then
    StartPipe;
  if ActUdp.Checked then
    StartUdp;
  ShowStatus;
end;

procedure TMainWindow.FormDestroy(Sender: TObject);
begin
  ReceiveTimer.Enabled := False;
  KeepSettings;
  FReceiver.Free;
  FTails.Free;
  FArchive.Free;
  FStore.Free;
  FShown.Free;
  FClosed.Free;
  FSources.Free;
  FTexts.Free;
end;

procedure TMainWindow.ApplySettings;
begin
  var Kept := Settings;
  ApplyColumns;
  Viewer.AutoScroll := Kept.AutoScroll;
  ActAutoScroll.Checked := Kept.AutoScroll;
  ShowButtons;
  Viewer.NewestFirst := Kept.NewestFirst;
  ActNewestFirst.Checked := Kept.NewestFirst;
  if (Kept.DetailHeight >= 40) and (Kept.DetailHeight <= 2000) then
    DetailPanel.Height := Kept.DetailHeight;
  DetailPanel.Visible := Kept.ShowDetail;
  DetailSplitter.Visible := Kept.ShowDetail;
  ActDetail.Checked := Kept.ShowDetail;
  ActPipe.Checked := Kept.UsePipe;
  ActUdp.Checked := Kept.UseUdp;
  FUdpAny := Kept.UdpAny;
end;

{ what the menus chose; the command line's choices (--no-pipe, --udp-any) are for that run only, and the menus
  write them down only when used }
procedure TMainWindow.KeepSettings;
begin
  var Kept := Settings;
  Kept.AutoScroll := Viewer.AutoScroll;
  Kept.NewestFirst := Viewer.NewestFirst;
  Kept.ShowDetail := DetailPanel.Visible;
  if DetailPanel.Visible then
    Kept.DetailHeight := DetailPanel.Height;
  SaveSettings;
end;

{ lumiLog [file.log ...] [--pipe=name] [--udp=port] [--udp-any] [--no-pipe] [--no-udp] }
procedure TMainWindow.ReadCommandLine;
begin
  for var I := 1 to ParamCount do
  begin
    var Param := ParamStr(I);
    if (Param = '--help') or (Param = '-h') or (Param = '/?') then
    begin
      MessageDlg(Tr(SUsage), mtInformation, [mbOK], 0);
      Halt(0);
    end
    else if Param.StartsWith('--pipe=') then
    begin
      FPipeName := Param.Substring(7);
      FPipeFixed := True;
    end
    else if Param.StartsWith('--udp=') then
    begin
      FUdpPort := StrToIntDef(Param.Substring(6), LOG_RELAY_UDP_PORT);
      FUdpFixed := True;
    end
    else if Param = '--udp-any' then
      FUdpAny := True
    else if Param = '--no-pipe' then
      ActPipe.Checked := False
    else if Param = '--no-udp' then
      ActUdp.Checked := False
    else if not Param.StartsWith('--') then
      OpenFile(Param);
  end;
  ActUdpAny.Checked := FUdpAny;
end;

procedure TMainWindow.FormDropFiles(Sender: TObject; const AFiles: TArray<string>; X, Y: Single);
begin
  for var FileName in AFiles do
    OpenFile(FileName);
end;

{ ---- receiving ---- }

procedure TMainWindow.StartPipe;
begin
  ActPipe.Checked := FReceiver.StartPipe(FPipeName);
end;

procedure TMainWindow.StartUdp;
begin
  FReceiver.Allow(Settings.UdpAllow);
  ActUdp.Checked := FReceiver.StartUdp(FUdpPort, FUdpAny);
end;

procedure TMainWindow.ReceiveTimerTimer(Sender: TObject);
begin
  { what programs send is kept for later; what is read from a file is in that file already }
  AddEntries(FReceiver.Take, True);

  for var Tail in FTails do
  begin
    var More: Boolean;
    AddEntries(Tail.Read(FileBytesPerTick, More), False);
  end;

  Inc(FTicks);
  if FTicks mod NextDayTicks = 0 then
    FollowNextDay;

  ShowStatus;
end;

{ a day's file (yyyymmdd.log, System.Log's) followed: when the day after's appears beside it, that one is
  followed too. The program writing them moves on at midnight, and the viewer with it }
procedure TMainWindow.FollowNextDay;
begin
  var Found: TArray<string> := nil;
  for var Tail in FTails do
  begin
    var Base := ChangeFileExt(ExtractFileName(Tail.FileName), '');
    var Year, Month, Day: Integer;
    var FileDate: TDateTime;
    if (Length(Base) <> 8) or not TryStrToInt(Copy(Base, 1, 4), Year) or not TryStrToInt(Copy(Base, 5, 2), Month) or
      not TryStrToInt(Copy(Base, 7, 2), Day) or not TryEncodeDate(Year, Month, Day, FileDate) then
      Continue;
    { the day that is going on only: an old day opened to be read does not bring the days after it }
    if FileDate < Date - 1 then
      Continue;

    var NextName := ExtractFilePath(Tail.FileName) + FormatDateTime('yyyymmdd', FileDate + 1) + ExtractFileExt(Tail.FileName);
    if FileExists(NextName) then
      Found := Found + [NextName];
  end;

  { opened after the loop: OpenFile adds to FTails; one already followed is left }
  for var FileName in Found do
    OpenFile(FileName);
end;

procedure TMainWindow.AddSource(const ASource: string);
begin
  if FSources.IndexOf(ASource) >= 0 then
    Exit;

  FSources.Add(ASource);
  SourceCombo.Items.Add(ASource);
end;

function TMainWindow.SourceShown(const ASource: string): Boolean;
begin
  var Selected := SourceCombo.ItemIndex;
  Result := (Selected <= 0) or (FSources[Selected - 1] = ASource);
end;

function TMainWindow.Searching: Boolean;
begin
  Result := not FSearch.IsEmpty or (FSearchSteps <> nil);
end;

{ by what is in memory: the level, the time, the program }
function TMainWindow.HeadShown(AEntry: Int64; const AHead: TStoredHead): Boolean;
begin
  Result := (AHead.Level in FLevels) and (AHead.Timestamp >= FFrom);
  if not Result then
    Exit;

  if TagHidden(AHead.Tag) or SourceHidden(AHead.Source) then
    Exit(False);

  var Source := FStore.SourceName(AHead.Source);
  Result := SourceShown(Source);
  var Cut: Int64;
  if Result and (FClosed.Count > 0) and FClosed.TryGetValue(Source, Cut) then
    Result := AEntry >= Cut;
end;

{ by the searches: in the message, the tag and the detail }
function TMainWindow.TextShown(const ATag, AText, ADetail: string): Boolean;
begin
  var Lower := LowerCase(ATag + #10 + AText + #10 + ADetail);
  for var I := 0 to High(FSearchSteps) do
    if not FSearchSteps[I].Matches(Lower) then
      Exit(False);
  Result := FSearch.Matches(Lower);
end;

{ an entry of the store: by its head, and when something is searched by what is read from the disk }
function TMainWindow.StoredShown(AEntry: Int64; const AHead: TStoredHead): Boolean;
begin
  Result := HeadShown(AEntry, AHead);
  if Result and Searching then
    Result := TextShown(FStore.TagName(AHead.Tag), FStore.Text(AEntry), FStore.Detail(AEntry));
end;

{ a tag unchecked in the list's header; each tag is looked up once after the header's choice changes }
function TMainWindow.TagHidden(ANumber: Integer): Boolean;
begin
  if Viewer.Filter.ExcludedTags.Count = 0 then
    Exit(False);

  for var I := Length(FHiddenTags) to ANumber do
    FHiddenTags := FHiddenTags + [Viewer.Filter.ExcludedTags.IndexOf(FStore.TagName(I)) >= 0];
  Result := FHiddenTags[ANumber];
end;

function TMainWindow.SourceHidden(ANumber: Integer): Boolean;
begin
  if Viewer.Filter.ExcludedSources.Count = 0 then
    Exit(False);

  for var I := Length(FHiddenSources) to ANumber do
    FHiddenSources := FHiddenSources + [Viewer.Filter.ExcludedSources.IndexOf(FStore.SourceName(I)) >= 0];
  Result := FHiddenSources[ANumber];
end;

{ an entry of the store, whole: the message and the detail read from the disk }
function TMainWindow.StoredEntry(AEntry: Int64): TLogEntry;
begin
  var Head := FStore.Head(AEntry);
  Result.Timestamp := Head.Timestamp;
  Result.Level := Head.Level;
  Result.Tag := FStore.TagName(Head.Tag);
  Result.Source := FStore.SourceName(Head.Source);
  Result.Text := FStore.Text(AEntry);
  Result.Detail := FStore.Detail(AEntry);
  Result.DetailType := FStore.DetailTypeName(Head.DetailType);
end;

{ the entry of a row of the list as it is shown; -1: none }
function TMainWindow.StoredAt(ARow: Integer): Int64;
begin
  var Place := if Viewer.NewestFirst then FShown.Count - 1 - ARow else ARow;
  Result := if (Place >= 0) and (Place < FShown.Count) then FShown[Place] else -1;
end;

{ a line the list draws, copies or searches: a long message's start, and no detail (the detail window reads the
  whole entry, StoredEntry) }
function TMainWindow.ShownEntry(AEntry: Int64; const AHead: TStoredHead; const AText: string): TLogEntry;
begin
  Result.Timestamp := AHead.Timestamp;
  Result.Level := AHead.Level;
  Result.DetailType := FStore.DetailTypeName(AHead.DetailType);
  Result.Tag := FStore.TagName(AHead.Tag);
  Result.Source := FStore.SourceName(AHead.Source);
  Result.Text := if Length(AText) > ShownLetters then Copy(AText, 1, ShownLetters) + '…' else AText;
  Result.Detail := '';
end;

procedure TMainWindow.ViewerGetEntry(ASender: TObject; AIndex: Integer; var AEntry: TLogEntry);
begin
  if (AIndex < 0) or (AIndex >= FShown.Count) or not FStore.Has(FShown[AIndex]) then
    Exit;

  var Entry := FShown[AIndex];
  AEntry := ShownEntry(Entry, FStore.Head(Entry), FStore.Text(Entry));
end;

{ what the headers' lists offer: every tag and program there has been, those of entries filtered out too }
procedure TMainWindow.ViewerColumnValues(ASender: TObject; AColumn: TLogColumn; var AValues: TArray<string>);
begin
  if AColumn = lcTag then
    AValues := FStore.TagNames
  else if AColumn = lcSource then
  begin
    { not the empty name: every entry has a program }
    AValues := FStore.SourceNames;
    Delete(AValues, 0, 1);
  end;
end;

procedure TMainWindow.AddEntries(const AEntries: TArray<TReceivedEntry>; AKeep: Boolean);
begin
  if AEntries = nil then
    Exit;

  var Search := Searching;
  Viewer.BeginUpdate;
  try
    for var I := 0 to High(AEntries) do
    begin
      var Received := AEntries[I];
      AddSource(Received.Source);
      if Received.Kind = rkHello then
        Continue;

      if Received.Kind = rkLost then
      begin
        Inc(FLost, Received.Count);
        Received.Entry.Level := llWarning;
        Received.Entry.Tag := SLostTag;
        Received.Entry.Text := Format(Tr(SLost), [Received.Count]);
      end;

      if AKeep and (FArchive <> nil) then
        FArchive.Add(Received.Source, Received.Entry);

      var Added := FStore.Add(Received.Source, Received.Entry);
      if FPaused then
        Continue;

      if HeadShown(Added, FStore.Head(Added)) and
        (not Search or TextShown(Received.Entry.Tag, Received.Entry.Text, Received.Entry.Detail)) then
        FShown.Add(Added);
    end;
  finally
    Viewer.EndUpdate;
  end;

  { to the disk, and the oldest out when there are too many: those leave the list too }
  FStore.Flush;
  var Gone := 0;
  while (Gone < FShown.Count) and (FShown[Gone] < FStore.First) do
    Inc(Gone);
  if Gone > 0 then
  begin
    FShown.DeleteRange(0, Gone);
    if Gone <= Viewer.VirtualCount then
      Viewer.VirtualRemoved(Gone)
    else
      Viewer.VirtualReset(FShown.Count);
  end;
  if not FPaused then
    Viewer.VirtualCount := FShown.Count;
  if AKeep and (FArchive <> nil) then
    try
      FArchive.Flush;
    except
      { a disk that is full or gone: shown all the same, kept no more }
      FreeAndNil(FArchive);
    end;
end;

procedure TMainWindow.FillViewer;
begin
  { which entries: by their heads, and by their messages (read from the disk) only when something is searched }
  FHiddenTags := nil;
  FHiddenSources := nil;
  FShown.Clear;
  for var Entry := FStore.First to FStore.First + FStore.Count - 1 do
    if StoredShown(Entry, FStore.Head(Entry)) then
      FShown.Add(Entry);

  Viewer.VirtualReset(FShown.Count);
  FFindPlace := -1;
  ShowDetail;
end;

procedure TMainWindow.OpenFile(const AFileName: string);
begin
  var FullName := ExpandFileName(AFileName);
  for var Tail in FTails do
    if SameText(Tail.FileName, FullName) then
      Exit;

  if not FileExists(FullName) then
  begin
    MessageDlg(Tr(SOpenFailed) + #13#10 + FullName, mtError, [mbOK], 0);
    Exit;
  end;

  var Added := TLogFileTail.Create(FullName);
  FTails.Add(Added);
  AddSource(Added.Source);
end;

{ ---- what is shown ---- }

procedure TMainWindow.SourceComboChange(Sender: TObject);
begin
  if not FPaused then
    FillViewer;
end;

procedure TMainWindow.LevelCheck(ASender: TObject; AIndex: Integer);
begin
  ApplyLevels;
  ShowStatus;
end;

procedure TMainWindow.ApplyLevels;
begin
  var Levels: TLogLevels := [];
  var Names := '';
  for var Level := Low(TLogLevel) to High(TLogLevel) do
    if FLevelChecks.Checked[Ord(Level)] then
    begin
      Include(Levels, Level);
      Names := if Names = '' then Level.ToString else Names + ', ' + Level.ToString;
    end;

  LevelEdit.Text := if Levels = AllLogLevels then Tr(SAllSources) else Names;

  if Levels <> FLevels then
  begin
    FLevels := Levels;
    if not FPaused and (FStore.Count > 0) then
      FillViewer;
  end;
end;

procedure TMainWindow.TagEditChange(Sender: TObject);
begin
  Viewer.Filter.Tag := TagEdit.Text;
  FFindPlace := -1;
  ShowStatus;
end;

{ the two buttons before the filters: listening (its picture is what a press does: pause while listening, play
  while paused) and the pin, down while new entries do not move the list }
procedure TMainWindow.ShowButtons;
begin
  ListenButton.IconName := if FPaused then 'play' else 'pause';
  ListenButton.Hint := if FPaused then Tr(SListenStart) else Tr(SListenPause);
  ListenButton.Down := FPaused;
  PinButton.Down := not Viewer.AutoScroll;
  PinButton.Hint := Tr(SPin);
end;

{ ---- the columns ---- }

{ the date and the time are one column of the list, with one of them, both or neither in it }
procedure TMainWindow.ApplyColumns;
begin
  var Kept := Settings;
  ActColumnDate.Checked := Kept.ShowDate;
  ActColumnTime.Checked := Kept.ShowTime;
  ActColumnLevel.Checked := Kept.ShowLevel;
  ActColumnTag.Checked := Kept.ShowTag;
  ActColumnSource.Checked := Kept.ShowSource;

  {$IFDEF LOGVIEWER_COLUMNS}
  Viewer.Visibility.ShowDate := Kept.ShowDate;
  Viewer.Visibility.ShowTimestamp := Kept.ShowTime;
  Viewer.ColumnWidth[lcDate] := Kept.DateWidth;
  Viewer.ColumnWidth[lcTimestamp] := Kept.TimeWidth;
  Viewer.ColumnWidth[lcLevel] := Kept.LevelWidth;
  Viewer.ColumnWidth[lcTag] := Kept.TagWidth;
  Viewer.ColumnWidth[lcSource] := Kept.SourceWidth;
  Viewer.OnColumnResized := ViewerColumnResized;
  {$ELSE}
  if Kept.ShowDate and Kept.ShowTime then
    Viewer.TimestampFormat := DateFormat + ' ' + TimeFormat
  else if Kept.ShowDate then
    Viewer.TimestampFormat := DateFormat
  else
    Viewer.TimestampFormat := TimeFormat;
  Viewer.Visibility.ShowTimestamp := Kept.ShowDate or Kept.ShowTime;
  {$ENDIF}
  Viewer.Visibility.ShowLevel := Kept.ShowLevel;
  Viewer.Visibility.ShowTag := Kept.ShowTag;
  Viewer.Visibility.ShowSource := Kept.ShowSource;
end;

{$IFDEF LOGVIEWER_COLUMNS}
{ a column's edge dragged in the header, or pressed twice (back to its content's width): kept for the next time }
procedure TMainWindow.ViewerColumnResized(ASender: TObject; AColumn: TLogColumn);
begin
  var Kept := Settings;
  case AColumn of
    lcDate: Kept.DateWidth := Viewer.ColumnWidth[lcDate];
    lcTimestamp: Kept.TimeWidth := Viewer.ColumnWidth[lcTimestamp];
    lcLevel: Kept.LevelWidth := Viewer.ColumnWidth[lcLevel];
    lcTag: Kept.TagWidth := Viewer.ColumnWidth[lcTag];
    lcSource: Kept.SourceWidth := Viewer.ColumnWidth[lcSource];
  end;
  SaveSettings;
end;
{$ENDIF}

procedure TMainWindow.ColumnExecute(Sender: TObject);
begin
  var Kept := Settings;
  if Sender = ActColumnDate then
    Kept.ShowDate := not Kept.ShowDate
  else if Sender = ActColumnTime then
    Kept.ShowTime := not Kept.ShowTime
  else if Sender = ActColumnLevel then
    Kept.ShowLevel := not Kept.ShowLevel
  else if Sender = ActColumnTag then
    Kept.ShowTag := not Kept.ShowTag
  else if Sender = ActColumnSource then
    Kept.ShowSource := not Kept.ShowSource;
  ApplyColumns;
  SaveSettings;
end;

{ ---- the filters ---- }

procedure TMainWindow.ArrangeFilterBar;
const
  Gap = 16;
  LabelGap = 6;
begin
  { the level and the tag are chosen in the list's headers: their boxes leave the bar, the rest moves up }
  Viewer.Visibility.ShowHeaderFilters := True;
  Viewer.OnFilterChanged := ViewerFilterChanged;
  LevelLabel.Visible := False;
  LevelEdit.Visible := False;
  TagLabel.Visible := False;
  TagEdit.Visible := False;

  var Left := SourceCombo.Left + SourceCombo.Width + Gap;
  TextLabel.Left := Left;
  TextEdit.Left := TextLabel.Left + TextLabel.Width + LabelGap;
  TextEdit.Width := 480;
end;

{ a level, a tag or a program checked in a header: the list only notes it, and the entries are chosen here, from
  the whole store. A moment after the last click, not at each }
procedure TMainWindow.ViewerFilterChanged(Sender: TObject);
begin
  FLevels := Viewer.Filter.Levels;
  FilterTimer.Enabled := False;
  FilterTimer.Enabled := True;
end;

{ the level and the tag shown again, all of them; the searches stay (Ctrl+Shift+R clears those) }
procedure TMainWindow.ClearFiltersExecute(Sender: TObject);
begin
  Viewer.ClearHeaderFilters;
  ViewerFilterChanged(Sender);
end;

{ ---- searching: the entries shown ---- }

procedure TMainWindow.TextEditChange(Sender: TObject);
begin
  { the list is filled again a moment after the last key, not at each }
  FilterTimer.Enabled := False;
  FilterTimer.Enabled := True;
end;

procedure TMainWindow.FilterTimerTimer(Sender: TObject);
begin
  FilterTimer.Enabled := False;
  FSearch := TLogQuery.Parse(TextEdit.Text);
  FFindPlace := -1;
  ShowSearchTerms;
  if not FPaused then
    FillViewer;
  ShowStatus;
end;

procedure TMainWindow.TextEditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    SearchWithinExecute(Sender);
    Key := 0;
  end
  else if Key = VK_ESCAPE then
  begin
    { the text typed first, then the searches fixed, the last one first }
    if TextEdit.Text <> '' then
      TextEdit.Text := ''
    else if FSearchSteps <> nil then
    begin
      SetLength(FSearchSteps, Length(FSearchSteps) - 1);
      SetLength(FSearchStepTexts, Length(FSearchStepTexts) - 1);
      ShowSearchSteps;
      FilterTimerTimer(Sender);
    end;
    Key := 0;
  end;
end;

{ search within the results: what is typed is fixed, and the next search looks only among what it left }
procedure TMainWindow.SearchWithinExecute(Sender: TObject);
begin
  var Typed := Trim(TextEdit.Text);
  var Query := TLogQuery.Parse(Typed);
  if not Query.IsEmpty then
  begin
    FSearchSteps := FSearchSteps + [Query];
    FSearchStepTexts := FSearchStepTexts + [Typed];
    TextEdit.Text := '';
    ShowSearchSteps;
    FilterTimerTimer(Sender);
  end;
  TextEdit.SetFocus;
end;

procedure TMainWindow.SearchResetExecute(Sender: TObject);
begin
  FSearchSteps := nil;
  FSearchStepTexts := nil;
  TextEdit.Text := '';
  ShowSearchSteps;
  FilterTimerTimer(Sender);
end;

procedure TMainWindow.ShowSearchSteps;
begin
  var Shown := '';
  for var I := 0 to High(FSearchStepTexts) do
    Shown := if Shown = '' then FSearchStepTexts[I] else Shown + SStepMark + FSearchStepTexts[I];
  if Shown <> '' then
    Shown := Tr(SSearchSteps) + Shown;
  StatusBar.Panels.Find('message').Text := Shown;
end;

{ ---- finding ---- }

{ every place a word of the searches is found is marked, in all the lines: the one typed and those fixed before it,
  not the words under NOT }
procedure TMainWindow.ShowSearchTerms;
begin
  var Terms := FSearch.Terms;
  for var Step in FSearchSteps do
    Terms := Terms + Step.Terms;
  Viewer.SearchTerms := Terms;
end;

{ the next line of those shown that has what is searched for: the search typed, or else the one fixed last }
procedure TMainWindow.Find(AForward: Boolean);
begin
  var Query := FSearch;
  var Typed := Trim(TextEdit.Text);
  if Query.IsEmpty and (FSearchSteps <> nil) then
  begin
    Query := FSearchSteps[High(FSearchSteps)];
    Typed := FSearchStepTexts[High(FSearchStepTexts)];
  end;
  if Query.IsEmpty then
  begin
    TextEdit.SetFocus;
    Exit;
  end;

  { the list tries its lines with the search, selects the one found and brings it into view }
  var Found := Viewer.FindEntry(
    function(AEntry: TLogEntry): Boolean
    begin
      Result := Query.Matches(LowerCase(AEntry.Tag + ' ' + AEntry.Text));
    end, AForward);
  if Found then
  begin
    ShowDetail;
    ShowSearchSteps;
  end
  else
    StatusBar.Panels.Find('message').Text := Format(Tr(SNotFound), [Typed]);
end;

procedure TMainWindow.FindExecute(Sender: TObject);
begin
  TextEdit.SetFocus;
  TextEdit.SelectAll;
end;

procedure TMainWindow.FindNextExecute(Sender: TObject);
begin
  Find(True);
end;

procedure TMainWindow.FindPreviousExecute(Sender: TObject);
begin
  Find(False);
end;

procedure TMainWindow.ViewerSelectionChanged(Sender: TObject);
begin
  ShowDetail;
end;

// The JSON at the end of AText, laid out over several lines: all of AText when it is JSON, or the part from
// the first brace or bracket when that part is (as in: response 12: {"status":200}). ABefore: the words before it.
function SplitJson(const AText: string; out ABefore, APretty: string): Boolean;
begin
  Result := False;
  var Start := 0;
  for var I := 1 to Length(AText) do
    if (AText[I] = '{') or (AText[I] = '[') then
    begin
      Start := I;
      Break;
    end;
  if Start = 0 then
    Exit;

  { the last letter must close it: most messages with a bracket are not JSON, and are not parsed at all }
  var Rest := TrimRight(Copy(AText, Start, MaxInt));
  var Last := Rest[Length(Rest)];
  if (Last <> '}') and (Last <> ']') then
    Exit;

  try
    var Parsed := TJsonObject.Parse(Rest);
    if Parsed = nil then
      Exit;
    try
      APretty := Parsed.ToJSON(False).Replace(#9, '  ');
    finally
      Parsed.Free;
    end;
  except
    { not JSON }
    Exit;
  end;

  ABefore := TrimRight(Copy(AText, 1, Start - 1));
  Result := True;
end;

{ bytes that are no text: a control character other than a tab or a line's end }
function IsBinaryText(const AText: string): Boolean;
begin
  for var I := 1 to Length(AText) do
    if (AText[I] < ' ') and (AText[I] <> #9) and (AText[I] <> #10) and (AText[I] <> #13) then
      Exit(True);
  Result := False;
end;

function ResourceText(const AResource: string): string;
begin
  var Stream := TResourceStream.Create(HInstance, AResource, RT_RCDATA);
  try
    var Reader := TStreamReader.Create(Stream, TEncoding.UTF8);
    try
      Result := Reader.ReadToEnd;
    finally
      Reader.Free;
    end;
  finally
    Stream.Free;
  end;
end;

{ under the head (DetailText): ABytes in the hex viewer, or ABody in the editor with ASyntax's colours, or nothing }
procedure TMainWindow.ShowDetailBody(const ABody, ASyntax: string; const ABytes: TBytes; AHeadLines: Integer);
begin
  var HasBytes := ABytes <> nil;
  var HasBody := not HasBytes and (ABody <> '');

  if HasBytes then
    DetailHex.Data := ABytes;

  if HasBody then
  begin
    if ASyntax <> FDetailSyntax then
    begin
      FDetailSyntax := ASyntax;
      DetailCode.Highlighter.JSON.Text := ResourceText(ASyntax);
      DetailCode.Highlighter.LoadFromJSON;
    end;
    DetailCode.Lines.Text := ABody;
  end;

  { the head takes the lines it has, the body the rest; with no body the head has it all }
  if HasBytes or HasBody then
  begin
    DetailText.Align := alTop;
    DetailText.Height := Min(AHeadLines, MaxHeadLines) * HeadLineHeight + HeadPadding;
  end
  else
    DetailText.Align := alClient;

  DetailHex.Visible := HasBytes;
  DetailCode.Visible := HasBody;
end;

procedure TMainWindow.ShowDetail;
begin
  if not DetailPanel.Visible then
    Exit;

  var Selected := Viewer.SelectedStart;
  FDetailShown := (Selected >= 0) and (Selected < Viewer.FilteredCount);
  var Stored := if FDetailShown then StoredAt(Selected) else -1;
  FDetailShown := FStore.Has(Stored);
  if FDetailShown then
    FDetailEntry := StoredEntry(Stored);
  ShowDetailEntry;
end;

{ FDetailEntry in the parts the window shows: the message for the head, and under it either a body with the
  syntax that colours it or bytes. The toolbar's "as it came" leaves JSON as it is, "bytes" makes bytes of the text }
procedure TMainWindow.DetailParts(out AMessage, ABody, ASyntax: string; out ABytes: TBytes);
begin
  var Entry := FDetailEntry;
  AMessage := Entry.Text;
  ABody := '';
  ASyntax := 'SYNTAX_TEXT';
  ABytes := nil;
  var Before, Pretty: string;

  if Entry.DetailType = 'binary' then
  begin
    { bytes sent with the message (TLog.LogBytes): as they are }
    try
      ABytes := TNetEncoding.Base64.DecodeStringToBytes(Entry.Detail);
    except
      ABytes := nil;
    end;
    if ABytes = nil then
      ABody := Entry.Detail;
  end
  else if Entry.Detail <> '' then
  begin
    ABody := Entry.Detail;
    var MayBeJson := (Entry.DetailType = 'json') or (Entry.DetailType = '');
    if MayBeJson and not FDetailRaw and SplitJson(ABody, Before, Pretty) then
    begin
      ABody := if Before = '' then Pretty else Before + #13#10 + Pretty;
      ASyntax := 'SYNTAX_JSON';
    end
    else if Entry.DetailType = 'json' then
      ASyntax := 'SYNTAX_JSON'
    else if Entry.DetailType = 'xml' then
      ASyntax := 'SYNTAX_XML'
    else if Entry.DetailType = 'html' then
      ASyntax := 'SYNTAX_HTML'
    else if Entry.DetailType = 'sql' then
      ASyntax := 'SYNTAX_SQL'
    else if Entry.DetailType = 'yaml' then
      ASyntax := 'SYNTAX_YAML';
  end
  else if IsBinaryText(AMessage) then
  begin
    { the message itself is bytes: the head says so, the bytes go to the hex viewer }
    ABytes := TEncoding.UTF8.GetBytes(AMessage);
    AMessage := Format(Tr(SBinaryMessage), [Length(ABytes)]);
  end
  else if not FDetailRaw and SplitJson(AMessage, Before, Pretty) then
  begin
    { the message is JSON, or ends in it: laid out and coloured below, the words before it in the head }
    AMessage := Before;
    ABody := Pretty;
    ASyntax := 'SYNTAX_JSON';
  end;

  { as bytes: the detail's, or the message's when there is no detail }
  if FDetailHex and (ABytes = nil) then
  begin
    ABytes := TEncoding.UTF8.GetBytes(if Entry.Detail <> '' then Entry.Detail else Entry.Text);
    ABody := '';
  end;
end;

function TMainWindow.DetailHead: string;
begin
  Result := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', FDetailEntry.Timestamp) + '  ' + FDetailEntry.Level.ToString;
  if FDetailEntry.Tag <> '' then
    Result := Result + '  [' + FDetailEntry.Tag + ']';
end;

{ what is under the head, as text: the body, or the bytes in hexadecimal, sixteen to a line }
function TMainWindow.DetailBodyText: string;
begin
  var Message, Body, Syntax: string;
  var Bytes: TBytes;
  DetailParts(Message, Body, Syntax, Bytes);
  if Bytes = nil then
    Exit(Body);

  var Text := TStringBuilder.Create;
  try
    for var I := 0 to High(Bytes) do
    begin
      if I > 0 then
        Text.Append(if I mod 16 = 0 then #13#10 else ' ');
      Text.Append(IntToHex(Bytes[I], 2));
    end;
    Result := Text.ToString;
  finally
    Text.Free;
  end;
end;

procedure TMainWindow.ShowDetailEntry;
begin
  DetailBar.FindByName('copy').Enabled := FDetailShown;
  DetailBar.FindByName('save').Enabled := FDetailShown;
  DetailBar.FindByName('wrap').Checked := FDetailWrap;
  DetailBar.FindByName('raw').Checked := FDetailRaw;
  DetailBar.FindByName('hex').Checked := FDetailHex;
  DetailText.WordWrap := FDetailWrap;
  DetailCode.WordWrapActive := FDetailWrap;

  if not FDetailShown then
  begin
    DetailText.Text := '';
    DetailBar.FindByName('info').Caption := '';
    ShowDetailBody('', '', nil, 0);
    Exit;
  end;

  var Message, Body, Syntax: string;
  var Bytes: TBytes;
  DetailParts(Message, Body, Syntax, Bytes);

  var Head := DetailHead;
  if Message <> '' then
    Head := Head + #13#10 + Message;
  DetailText.Text := Head;

  { what is under the head: its kind and its size }
  var Info := '';
  if Bytes <> nil then
    Info := Format(SDetailInfo, ['binary', Length(Bytes)])
  else if Body <> '' then
    Info := Format(SDetailInfo, [LowerCase(Copy(Syntax, Length('SYNTAX_') + 1)), TEncoding.UTF8.GetByteCount(Body)]);
  DetailBar.FindByName('info').Caption := Info;

  var HeadLines := 1;
  for var I := 1 to Length(Head) do
    if Head[I] = #10 then
      Inc(HeadLines);
  ShowDetailBody(Body, Syntax, Bytes, HeadLines);
end;

{ ---- the detail window's toolbar ---- }

procedure TMainWindow.DetailCopyAllClick(Sender: TObject);
begin
  if not FDetailShown then
    Exit;
  var Text := DetailHead + #13#10 + FDetailEntry.Text;
  if FDetailEntry.Detail <> '' then
    Text := Text + #13#10#13#10 + DetailBodyText;
  Clipboard.AsText := Text;
end;

procedure TMainWindow.DetailCopyMessageClick(Sender: TObject);
begin
  if FDetailShown then
    Clipboard.AsText := FDetailEntry.Text;
end;

procedure TMainWindow.DetailCopyBodyClick(Sender: TObject);
begin
  if FDetailShown then
    Clipboard.AsText := DetailBodyText;
end;

{ what is under the head to a file: bytes as bytes, text as UTF-8; with nothing there, the message }
procedure TMainWindow.DetailSaveClick(Sender: TObject);
begin
  if not FDetailShown then
    Exit;

  var Message, Body, Syntax: string;
  var Bytes: TBytes;
  DetailParts(Message, Body, Syntax, Bytes);
  var Extension := 'txt';
  if Bytes <> nil then
    Extension := 'bin'
  else if Body = '' then
    Body := FDetailEntry.Text
  else if Syntax <> 'SYNTAX_TEXT' then
    Extension := LowerCase(Copy(Syntax, Length('SYNTAX_') + 1));

  var Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Filter := Tr(DetailFilter);
    Dialog.DefaultExt := Extension;
    Dialog.FileName := FormatDateTime('yyyymmdd-hhnnss', FDetailEntry.Timestamp) + '.' + Extension;
    if Dialog.Execute then
      try
        if Bytes <> nil then
          TFile.WriteAllBytes(Dialog.FileName, Bytes)
        else
          TFile.WriteAllText(Dialog.FileName, Body, TEncoding.UTF8);
      except
        on Problem: Exception do
          MessageDlg(Tr(SSaveFailed) + #13#10 + Problem.Message, mtError, [mbOK], 0);
      end;
  finally
    Dialog.Free;
  end;
end;

procedure TMainWindow.DetailWrapClick(Sender: TObject);
begin
  FDetailWrap := not FDetailWrap;
  ShowDetailEntry;
end;

procedure TMainWindow.DetailRawClick(Sender: TObject);
begin
  FDetailRaw := not FDetailRaw;
  ShowDetailEntry;
end;

procedure TMainWindow.DetailHexClick(Sender: TObject);
begin
  FDetailHex := not FDetailHex;
  ShowDetailEntry;
end;

procedure TMainWindow.ShowStatus;
begin
  var Receive := '';
  if FReceiver.PipeActive then
    Receive := Format(Tr(SPipeOn), [FReceiver.PipeName, FReceiver.PipeClients])
  else if ActPipe.Checked then
    Receive := Format(Tr(SPipeTaken), [FPipeName]);

  if FReceiver.UdpActive then
  begin
    if Receive <> '' then
      Receive := Receive + '  ·  ';
    Receive := Receive + Format(if FUdpAny then Tr(SUdpAnyOn) else SUdpOn, [FReceiver.UdpPort]);
  end;

  var Count := Format(SCount, [Viewer.FilteredCount, FStore.Count]);
  if FPaused then
    Count := Tr(SPaused) + '  ·  ' + Count;

  { set only when changed: the timer comes here ten times a second }
  var Status := Receive + #9 + Count;
  if Status = FStatusShown then
    Exit;
  FStatusShown := Status;
  StatusBar.Panels.Find('receive').Text := Receive;
  StatusBar.Panels.Find('count').Text := Count;
end;

{ ---- the commands ---- }

procedure TMainWindow.OpenExecute(Sender: TObject);
begin
  var Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := Tr(LogFilter);
    if Dialog.Execute then
      OpenFile(Dialog.FileName);
  finally
    Dialog.Free;
  end;
end;

{ a day kept by the viewer: the files are in a folder for each program }
procedure TMainWindow.OpenKeptExecute(Sender: TObject);
begin
  for var FileName in ChooseKept(Self, TPath.Combine(TAppInfo.Paths.Data, ArchiveFolder)) do
    OpenFile(FileName);
end;

{ the program chosen leaves the list of programs, and a file is followed no more. What it sent before is shown no
  more; when it sends again it is back, with the new entries only }
procedure TMainWindow.CloseSourceExecute(Sender: TObject);
begin
  var Selected := SourceCombo.ItemIndex;
  if Selected <= 0 then
    Exit;

  var Source := FSources[Selected - 1];
  for var I := FTails.Count - 1 downto 0 do
    if FTails[I].Source = Source then
      FTails.Delete(I);
  FClosed.AddOrSetValue(Source, FStore.First + FStore.Count);
  FSources.Delete(Selected - 1);
  SourceCombo.Items.Delete(Selected);
  SourceCombo.ItemIndex := 0;
  if not FPaused then
    FillViewer;
  ShowStatus;
end;

procedure TMainWindow.BookmarkExecute(Sender: TObject);
begin
  if Sender = ActBookmarkNext then
    Viewer.GotoNextBookmark
  else if Sender = ActBookmarkPrevious then
    Viewer.GotoPrevBookmark
  else
    Viewer.ClearAllBookmarks;
  ShowDetail;
end;

{ from when on the entries are shown: a time fixed when chosen, not one that moves on }
procedure TMainWindow.FromExecute(Sender: TObject);
begin
  if Sender = ActFromNow then
    FFrom := Now
  else if Sender = ActFromFive then
    FFrom := Now - 5 / (24 * 60)
  else if Sender = ActFromHour then
    FFrom := Now - 1 / 24
  else if Sender = ActFromToday then
    FFrom := Date
  else
    FFrom := 0;

  ActFromAll.Checked := Sender = ActFromAll;
  ActFromNow.Checked := Sender = ActFromNow;
  ActFromFive.Checked := Sender = ActFromFive;
  ActFromHour.Checked := Sender = ActFromHour;
  ActFromToday.Checked := Sender = ActFromToday;
  if not FPaused then
    FillViewer;
  ShowStatus;
end;

procedure TMainWindow.SaveExecute(Sender: TObject);
begin
  var Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Filter := Tr(LogFilter);
    Dialog.DefaultExt := 'log';
    if Dialog.Execute then
      try
begin
          { the lines of a log file, each entry whole: the message and the detail from the store }
          var Writer := TStreamWriter.Create(Dialog.FileName, False, TEncoding.UTF8);
          try
            for var I := 0 to FShown.Count - 1 do
              if FStore.Has(FShown[I]) then
              begin
                { a log file's line has no place for the program: with several of them it goes before the tag }
                var Entry := StoredEntry(FShown[I]);
                if FSources.Count > 1 then
                  Entry.Tag := if Entry.Tag = '' then Entry.Source else Entry.Source + '/' + Entry.Tag;
                Writer.WriteLine(LogLine(Entry));
              end;
          finally
            Writer.Free;
          end;
        end;
      except
        on Problem: Exception do
          MessageDlg(Tr(SSaveFailed) + #13#10 + Problem.Message, mtError, [mbOK], 0);
      end;
  finally
    Dialog.Free;
  end;
end;

procedure TMainWindow.ExitExecute(Sender: TObject);
begin
  Close;
end;

procedure TMainWindow.ClearExecute(Sender: TObject);
begin
  FStore.Clear;
  FShown.Clear;
  FLost := 0;
  Viewer.VirtualReset(0);
  ShowDetail;
  ShowStatus;
end;

procedure TMainWindow.PauseExecute(Sender: TObject);
begin
  { the list stands still; what comes in is still kept, and shown when the pause ends }
  FPaused := not FPaused;
  ActPause.Checked := FPaused;
  if not FPaused then
    FillViewer;
  ShowButtons;
  ShowStatus;
end;

procedure TMainWindow.AutoScrollExecute(Sender: TObject);
begin
  Viewer.AutoScroll := not Viewer.AutoScroll;
  ActAutoScroll.Checked := Viewer.AutoScroll;
  ShowButtons;
end;

procedure TMainWindow.NewestFirstExecute(Sender: TObject);
begin
  Viewer.NewestFirst := not Viewer.NewestFirst;
  ActNewestFirst.Checked := Viewer.NewestFirst;
end;

procedure TMainWindow.DetailExecute(Sender: TObject);
begin
  var Shown := not DetailPanel.Visible;
  DetailPanel.Visible := Shown;
  DetailSplitter.Visible := Shown;
  ActDetail.Checked := Shown;
  ShowDetail;
end;

procedure TMainWindow.PipeExecute(Sender: TObject);
begin
  if FReceiver.PipeActive then
  begin
    FReceiver.StopPipe;
    ActPipe.Checked := False;
  end
  else
  begin
    ActPipe.Checked := True;
    FReceiver.StartPipe(FPipeName);
  end;
  Settings.UsePipe := ActPipe.Checked;
  SaveSettings;
  ShowStatus;
end;

procedure TMainWindow.UdpExecute(Sender: TObject);
begin
  if FReceiver.UdpActive then
  begin
    FReceiver.StopUdp;
    ActUdp.Checked := False;
  end
  else
  begin
    StartUdp;
    if not ActUdp.Checked then
      MessageDlg(Format(Tr(SUdpFailed), [FUdpPort]), mtError, [mbOK], 0);
  end;
  Settings.UseUdp := ActUdp.Checked;
  SaveSettings;
  ShowStatus;
end;

procedure TMainWindow.UdpAnyExecute(Sender: TObject);
begin
  FUdpAny := not FUdpAny;
  ActUdpAny.Checked := FUdpAny;
  if FReceiver.UdpActive then
    StartUdp;
  Settings.UdpAny := FUdpAny;
  SaveSettings;
  ShowStatus;
end;

procedure TMainWindow.AboutExecute(Sender: TObject);
begin
  MessageDlg('lumiLog ' + AppVersion + #13#10#13#10 + TPath.Combine(TAppInfo.Paths.Data, ArchiveFolder),
    mtInformation, [mbOK], 0);
end;

procedure TMainWindow.UpdateExecute(Sender: TObject);
begin
  AskForUpdate;
end;

{ the manual is made of the repository's README, in the language of the viewer }
procedure TMainWindow.HelpExecute(Sender: TObject);
const
  Korean = 'https://github.com/civilian7/lumiSamples-lumiLog/blob/main/README.md';
  English = 'https://github.com/civilian7/lumiSamples-lumiLog/blob/main/README.en.md';
begin
  var IsKorean := Tr(SAllSources) = SAllSources;
  var Address: string := if IsKorean then Korean else English;
  { docs\make-help.ps1 makes them for a release: a build from the source may be without them }
  var FileName := ExtractFilePath(ParamStr(0)) + (if IsKorean then 'help.html' else 'help.en.html');
  if FileExists(FileName) then
    Address := FileName;
  ShellExecuteW(0, 'open', PWideChar(Address), nil, nil, SW_SHOWNORMAL);
end;

procedure TMainWindow.UsageExecute(Sender: TObject);
begin
  MessageDlg(Tr(SUsage), mtInformation, [mbOK], 0);
end;

{ ---- the title bar ---- }

{ the buttons before the window's own, on a ground no wider than they are: the rest of the bar moves the window }
procedure TMainWindow.PlaceTitleTools(Sender: TObject);
const
  Gap = 6;
  IconRoom = 16 + 8;
begin
  if (FTitleTools = nil) or (FProgram = nil) then
    Exit;
  var Top := (TitleBar.Height - LanguageButton.Height) / 2;
  var Left: Single := Gap;
  { after the window's icon, over its caption }
  FProgram.SetBounds(TitleBar.ComputedStyle('caption').Padding + IconRoom, (TitleBar.Height - FProgram.Height) / 2,
    FProgram.Width, FProgram.Height);
  LanguageButton.SetBounds(Left, Top, LanguageButton.Width, LanguageButton.Height);
  ThemeButton.SetBounds(LanguageButton.Left + LanguageButton.Width + 2, Top, ThemeButton.Width, ThemeButton.Height);
  var Room := ThemeButton.Left + ThemeButton.Width + Gap;
  FTitleTools.SetBounds(TitleBar.Button(cbMinimize).Left - Room, 0, Room, TitleBar.Height);
end;

{ the title bar gives the mouse only to controls that take the focus: anywhere else it moves the window }
procedure TMainWindow.WMNCHitTest(var Message: TWMNCHitTest);

  function IsOver(AControl: TControl): Boolean;
  begin
    if (AControl = nil) or not AControl.Visible then
      Exit(False);
    var Place := AControl.ScreenToClient(Point(Message.XPos, Message.YPos));
    Result := (Place.X >= 0) and (Place.Y >= 0) and (Place.X < AControl.Width) and (Place.Y < AControl.Height);
  end;

begin
  inherited;
  if (Message.Result = HTCAPTION) and (IsOver(LanguageButton) or IsOver(ThemeButton) or IsOver(FProgram)) then
    Message.Result := HTCLIENT;
end;

{ also when the language changes }
procedure TMainWindow.ShowUpdate(Sender: TObject);
begin
  if FProgram = nil then
    Exit;
  FProgram.NewVersion := UpdateVersion;
  FProgram.Hint := if FProgram.NewVersion = '' then Tr('메뉴') else Tr('새 버전: v%s', [FProgram.NewVersion]);
end;

{ the chip's menu: what the Help menu has about the program itself }
procedure TMainWindow.ProgramClick(Sender: TObject);
begin
  if FTitleMenu = nil then
    FTitleMenu := TPopupMenu.Create(Self);
  FTitleMenu.Items.Clear;
  FTitleMenu.AddItem(ActHelp.Caption, procedure(Sender: TObject) begin HelpExecute(Sender) end);
  FTitleMenu.AddItem(ActUpdate.Caption, procedure(Sender: TObject) begin AskForUpdate end);
  FTitleMenu.AddItem('-');
  FTitleMenu.AddItem(ActAbout.Caption, procedure(Sender: TObject) begin AboutExecute(Sender) end);
  var Place := FProgram.ClientToScreen(Point(0, Round(FProgram.Height)));
  FTitleMenu.Popup(Place.X, Place.Y);
end;

function TMainWindow.LanguageChoice(const ACode: string): TMenuClickEvent;
begin
  var Code := ACode;
  Result := procedure(Sender: TObject)
    begin
      Settings.Language := Code;
      SaveSettings;
      ShowLanguage;
    end;
end;

procedure TMainWindow.LanguageClick(Sender: TObject);
begin
  if FTitleMenu = nil then
    FTitleMenu := TPopupMenu.Create(Self);
  FTitleMenu.Items.Clear;
  FTitleMenu.AddItem(Tr('Windows 설정에 따름'), LanguageChoice('')).Checked := Settings.Language = '';
  FTitleMenu.AddItem('-');
  { each in itself }
  FTitleMenu.AddItem('한국어', LanguageChoice('ko')).Checked := Settings.Language = 'ko';
  FTitleMenu.AddItem('English', LanguageChoice('en')).Checked := Settings.Language = 'en';
  var Place := LanguageButton.ClientToScreen(Point(0, Round(LanguageButton.Height)));
  FTitleMenu.Popup(Place.X, Place.Y);
end;

function TMainWindow.ThemeChoice(AScheme: Integer): TMenuClickEvent;
begin
  var Scheme := AScheme;
  Result := procedure(Sender: TObject)
    begin
      Settings.ColorScheme := Scheme;
      SaveSettings;
      Application.ColorScheme := TColorScheme(Scheme);
      ThemeButton.IconName := if Scheme = Ord(csDark) then 'theme-dark' else 'theme-light';
    end;
end;

procedure TMainWindow.ThemeClick(Sender: TObject);
begin
  if FTitleMenu = nil then
    FTitleMenu := TPopupMenu.Create(Self);
  FTitleMenu.Items.Clear;
  FTitleMenu.AddItem(Tr('Windows 설정에 따름'), ThemeChoice(Ord(csSystem))).Checked := Settings.ColorScheme = Ord(csSystem);
  FTitleMenu.AddItem('-');
  FTitleMenu.AddItem(Tr('밝게'), ThemeChoice(Ord(csLight))).Checked := Settings.ColorScheme = Ord(csLight);
  FTitleMenu.AddItem(Tr('어둡게'), ThemeChoice(Ord(csDark))).Checked := Settings.ColorScheme = Ord(csDark);
  var Place := ThemeButton.ClientToScreen(Point(0, Round(ThemeButton.Height)));
  FTitleMenu.Popup(Place.X, Place.Y);
end;

{ what programs send is kept, when the options say so }
procedure TMainWindow.OpenArchive;
begin
  FreeAndNil(FArchive);
  if Settings.KeepReceived then
    try
      FArchive := TLogArchive.Create(TPath.Combine(TAppInfo.Paths.Data, ArchiveFolder), Settings.KeepDays);
    except
      FArchive := nil;
    end;
end;

procedure TMainWindow.ShowLanguage;
begin
  UseLanguage(Settings.Language);
  FTexts.Translate;
  var Chosen := SourceCombo.ItemIndex;
  SourceCombo.Items[0] := Tr(SAllSources);
  SourceCombo.ItemIndex := Chosen;
  ShowButtons;
  ShowUpdate(nil);
  ShowSearchSteps;
  FStatusShown := '';
  ShowStatus;
end;

procedure TMainWindow.OptionsExecute(Sender: TObject);
begin
  var Kept := Settings;
  var Language := Kept.Language;
  if not EditOptions(Self) then
    Exit;

  if Kept.Language <> Language then
    ShowLanguage;

  { where the viewer listens: what the command line named stays for this run }
  var Pipe := if Kept.PipeName = '' then LogRelayPipeName else Kept.PipeName;
  if not FPipeFixed and (Pipe <> FPipeName) then
  begin
    FPipeName := Pipe;
    if ActPipe.Checked then
      StartPipe;
  end;
  var Port: Word := if (Kept.UdpPort > 0) and (Kept.UdpPort <= High(Word)) then Kept.UdpPort else LOG_RELAY_UDP_PORT;
  if not FUdpFixed then
    FUdpPort := Port;
  FUdpAny := Kept.UdpAny;
  ActUdpAny.Checked := FUdpAny;
  if ActUdp.Checked then
    StartUdp;

  CheckRegularly(Kept.CheckUpdates);
  OpenArchive;
  FStore.SetLimits(Kept.MaxStored, Int64(Kept.MaxStoredMB) * 1024 * 1024);
  ShowStatus;
end;

{ another start of the viewer: its files are opened here }
procedure TMainWindow.SecondInstance(Sender: TObject; const AArgs: TStringArray; const ADirectory: string);
begin
  for var Param in AArgs do
    if not Param.StartsWith('--') then
      OpenFile(if TPath.IsPathRooted(Param) then Param else TPath.Combine(ADirectory, Param));
end;

end.
