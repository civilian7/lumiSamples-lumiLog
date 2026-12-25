unit MainForm;

{ The viewer's window: the entries of every program that sends its log here (System.Log.Relay: a named pipe, UDP)
  and of the log files opened, in one list; what is shown is chosen by program, level, tag and text.

  Everything received is kept in FStore, on the disk (LogStore): in memory a head for each entry only. Which of
  them are shown is FView's (LogView): the list (Viewer) is virtual and asks for the lines it draws, a long message
  cut to its start. The detail window reads the whole entry from FStore and shows it in parts (LogDetail). }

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
  Vcl.Svg,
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
  LogView,
  LogPresets,
  LogDetail,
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
    OpenButton: TSpeedButton;
    SaveButton: TSpeedButton;
    ClearButton: TSpeedButton;
    NewestButton: TSpeedButton;
    DetailButton: TSpeedButton;
    PresetsButton: TSpeedButton;
    ClearFiltersButton: TSpeedButton;
    OptionsButton: TSpeedButton;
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
    ActPresets: TAction;
    ActUsage: TAction;
    ActHelp: TAction;
    ActUpdate: TAction;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure PlaceTitleTools(Sender: TObject);
    procedure LanguageClick(Sender: TObject);
    procedure ThemeClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormDropFiles(Sender: TObject; const AFiles: TArray<string>; X, Y: Single);
    procedure ReceiveTimerTimer(Sender: TObject);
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
    procedure PresetsExecute(Sender: TObject);
    procedure UsageExecute(Sender: TObject);
    procedure HelpExecute(Sender: TObject);
    procedure UpdateExecute(Sender: TObject);
  private
    FReceiver: TLogReceiver;
    FTails: TObjectList<TLogFileTail>;
    FStore: TLogStore;
    { what programs sent, kept a file a day; nil when not kept }
    FArchive: TLogArchive;
    { the entries the choices let through (LogView): the list is virtual and asks for each line it draws
      (ViewerGetEntry) }
    FView: TLogView;
    { the programs and files seen }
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
    { the searches fixed (search within the results, FView.Steps), as they were typed }
    FSearchStepTexts: TArray<string>;
    { where the last find stopped, a place in the list as shown; -1: nowhere yet }
    FFindPlace: Integer;
    { a find is going on: the list is given its lines whole, the detail with them }
    FFindingWhole: Boolean;
    { a message's letters in the list (the options): a longer one is cut there }
    FShownLetters: Integer;
    { the list's font as the form has it: the size used when the options name none }
    FOwnFontSize: Integer;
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
    { how long after the entry before it in the list the entry shown came; '' the first }
    FDetailSpan: string;
    { when the last alert sounded (GetTickCount64) }
    FAlertSounded: UInt64;
    procedure Alert;
    { the menus of a press of the right button: the list and its headers, the detail window, the status bar and the
      filters' bar }
    function StartMenu: TPopupMenu;
    procedure AddCommand(AMenu: TPopupMenu; AAction: TAction);
    procedure ShowMenu(AMenu: TPopupMenu; AControl: TControl; const AMousePos: TPoint);
    procedure ViewerContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    procedure HeaderMenu(AMenu: TPopupMenu; AColumn: TLogColumn);
    procedure EntryMenu(AMenu: TPopupMenu; AOnEntry: Boolean);
    procedure DetailContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    procedure StatusContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    procedure FilterBarContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    function LevelsChoice(const ALevels: TLogLevels): TMenuClickEvent;
    function SourceChoice(const ASource: string; AHide: Boolean): TMenuClickEvent;
    procedure ShowOnlySource(const ASource: string);
    function TagChoice(const ATag: string; AHide: Boolean): TMenuClickEvent;
    function HeaderFilterChoice(AColumn: TLogColumn): TMenuClickEvent;
    procedure ApplyHighlights;
    procedure StatusPanelClick(Sender: TObject; APanelIndex: Integer);
    function PresetChoice(APlace: Integer; ARemove: Boolean): TMenuClickEvent;
    procedure KeepPreset(Sender: TObject);
    procedure ApplyPreset(const APreset: TFilterPreset);
    procedure DetailParts(out AMessage, ABody, ASyntax: string; out ABytes: TBytes);
    function DetailHead: string;
    function DetailBodyText: string;
    procedure ShowDetailEntry;
    procedure ShowDetailBody(const ABody, ASyntax: string; const ABytes: TBytes; AHeadLines: Integer);
    function StoredEntry(AEntry: Int64): TLogEntry;
    function StoredAt(ARow: Integer): Int64;
    procedure ViewerGetEntry(ASender: TObject; AIndex: Integer; var AEntry: TLogEntry);
    procedure ViewerColumnValues(ASender: TObject; AColumn: TLogColumn; var AValues: TArray<string>);
    procedure ShowSearchSteps;
    procedure ShowSearchTerms;
    procedure LevelCheck(ASender: TObject; AIndex: Integer);
    procedure ApplyLevels;
    procedure Find(AForward: Boolean);
    procedure ApplySettings;
    procedure ApplyOptions;
    procedure ApplyColumns;
    {$IFDEF LOGVIEWER_COLUMNS}
    procedure ViewerColumnResized(ASender: TObject; AColumn: TLogColumn);
    {$ENDIF}
    procedure ShowButtons;
    function CommandHint(AAction: TAction): string;
    procedure ArrangeFilterBar;
    procedure ViewerFilterChanged(Sender: TObject);
    procedure KeepSettings;
    procedure FollowNextDay;
    procedure ReadCommandLine;
    procedure AddSource(const ASource: string);
    procedure AddEntries(const AEntries: TArray<TReceivedEntry>; AKeep: Boolean);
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
  Vcl.InputDialog,
  OptionsForm,
  KeptForm;
{$ENDREGION}

{$R *.form}

const
  AppVersion = '1.3.2';
  SpoolFolder = 'spool';
  DateFormat = 'yyyy-mm-dd';
  TimeFormat = 'hh:nn:ss.zzz';
  ArchiveFolder = 'received';
  { a file's bytes read at one tick of the timer: a large file comes in over several ticks, the window alive }
  FileBytesPerTick = 4 * 1024 * 1024;
  { the timer's ticks between two looks for the next day's file }
  NextDayTicks = 20;
  { judging the entries again takes this long of a tick at most }
  FillMilliseconds = 50;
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
  SStoreFailed = '받은 로그를 임시 파일에 쓰지 못했습니다.';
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
  SSponsor = '후원';
  SSponsorHint = '이 프로그램이 도움이 되었다면 후원으로 응원해 주세요 — GitHub Sponsors 를 엽니다';
  SErrors = '오류 %d';
  SWarnings = '경고 %d';
  SSelected = '%d줄 선택  ·  간격 %s';
  SPresetKeep = '현재 필터 저장...';
  SPresetRemove = '삭제: %s';
  SPresetName = '이름';
  SPresetCaption = '필터 저장';
  SMenuCopy = '복사';
  SMenuCopyMessage = '메시지 복사';
  SMenuCopyAll = '전체 복사';
  SMenuCopyBody = '상세 복사';
  SMenuSelectAll = '모두 선택';
  SMenuSave = '저장...';
  SMenuWrap = '줄 바꿈';
  SMenuRaw = '원본';
  SMenuHex = '헥스';
  SMenuOnlyLevel = '%s만 보기';
  SMenuLevelUp = '%s 이상 보기';
  SMenuAllLevels = '모든 레벨 보기';
  SMenuOnlyErrors = '오류만 보기';
  SMenuWarningsUp = '경고 이상 보기';
  SMenuOnlySource = '출처 "%s"만 보기';
  SMenuHideSource = '출처 "%s" 숨기기';
  SMenuAllSources = '모든 출처 보기';
  SMenuOnlyTag = '태그 "%s"만 보기';
  SMenuHideTag = '태그 "%s" 숨기기';
  SMenuColumnFilter = '이 열 필터...';
  { a sound for an alert no sooner than this after the last }
  AlertSoundMilliseconds = 3000;
  { the colours of the marks, in the order of the options' boxes; read in a light theme and a dark one }
  MarkColours: array[1..6] of TColor = ($4D48E5, $0C59E8, $449E2F, $F6823B, $E05F9C, $B0A50C);
  { a regular expression searched for: as the words found are, black on yellow }
  FoundGround = TColor($66E0FF);
  FoundLetters = TColor($000000);
  SSearchSteps = '결과 내 검색: ';
  SStepMark = '  ›  ';

  { what is found: black on yellow, in a light theme and a dark one }

{ ---- the window ---- }

{ no box has the focus at the start: the keys are the commands' until one is chosen (Ctrl+F: the search) }
procedure TMainWindow.FormShow(Sender: TObject);
begin
  ActiveControl := nil;
end;

procedure TMainWindow.FormCreate(Sender: TObject);
begin
  FReceiver := TLogReceiver.Create;
  FTails := TObjectList<TLogFileTail>.Create(True);
  FStore := TLogStore.Create(TPath.Combine(TAppInfo.Paths.Cache, SpoolFolder), Settings.MaxStored,
    Int64(Settings.MaxStoredMB) * 1024 * 1024);
  FView := TLogView.Create(FStore);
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
  ActFromAll.Checked := True;
  FSources := TStringList.Create;
  FPipeName := if Settings.PipeName = '' then LogRelayPipeName else Settings.PipeName;
  FFindPlace := -1;
  FUdpPort := if (Settings.UdpPort > 0) and (Settings.UdpPort <= High(Word)) then Settings.UdpPort
    else LOG_RELAY_UDP_PORT;

  { the control listens to this program's own log by default: only what is received is shown here }
  Viewer.UnsubscribeFromLog;
  { the rules are the user's marks and the regular expressions searched for (ApplyHighlights): none of the
    control's own }
  Viewer.HighlightRules.Clear;
  { the heart of the status bar's sponsor panel: the registry has none }
  TSvgIconRegistry.Add('heart', 'M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09'
    + 'C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z');
  StatusBar.OnPanelClick := StatusPanelClick;
  Viewer.OnContextPopup := ViewerContextPopup;
  DetailPanel.OnContextPopup := DetailContextPopup;
  DetailText.OnContextPopup := DetailContextPopup;
  DetailCode.OnContextPopup := DetailContextPopup;
  DetailHex.OnContextPopup := DetailContextPopup;
  StatusBar.OnContextPopup := StatusContextPopup;
  FilterBar.OnContextPopup := FilterBarContextPopup;
  { the detail's body is only read: no caret in it }
  DetailCode.Caret.Visible := False;
  { Ctrl+Shift+S was the key in 1.3.0 }
  ActPresets.SecondaryShortCuts.Add('Ctrl+Shift+S');

  FLevelChecks := TCheckGroup.Create(Self);
  for var Level := Low(TLogLevel) to High(TLogLevel) do
    FLevelChecks.Items.Add(Level.ToString);
  FLevelChecks.CheckAll;
  FLevelChecks.OnItemCheck := LevelCheck;
  LevelEdit.DropdownControl := FLevelChecks;
  LevelEdit.DropdownHeight := LevelDropdownHeight;
  ApplyLevels;
  ArrangeFilterBar;
  { no smaller than this: the filter bar and a few lines of the list stay in sight }
  Constraints.MinWidth := 720;
  Constraints.MinHeight := 420;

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
  FView.Free;
  FStore.Free;
  FSources.Free;
  FTexts.Free;
end;

procedure TMainWindow.ApplySettings;
begin
  var Kept := Settings;
  ApplyColumns;
  { how the lines are written }
  if FOwnFontSize = 0 then
    FOwnFontSize := Viewer.Font.Size;
  Viewer.Font.Size := if (Kept.FontSize >= 6) and (Kept.FontSize <= 40) then Kept.FontSize else FOwnFontSize;
  Viewer.TimestampFormat := if Kept.TimeFormat = '' then TimeFormat else Kept.TimeFormat;
  Viewer.DateFormat := if Kept.DateFormat = '' then DateFormat else Kept.DateFormat;
  Viewer.Visibility.ShowIndicator := Kept.ShowLineNumbers;
  Viewer.Visibility.ShowGridHLines := Kept.GridLines;
  FShownLetters := if (Kept.ShownLetters >= 50) and (Kept.ShownLetters <= 10000) then Kept.ShownLetters else 400;
  FDetailWrap := Kept.DetailWrap;
  FDetailRaw := Kept.DetailRaw;
  ApplyHighlights;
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
  ShowButtons;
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
  Kept.DetailWrap := FDetailWrap;
  Kept.DetailRaw := FDetailRaw;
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
  try
    { the entries still to be judged after a choice changed, some at each tick: the list grows as they are }
    if FView.Filling and not FPaused then
    begin
      var Backwards := FView.FillingBackwards;
      var Top := Viewer.TopIndex;
      var Selected := Viewer.SelectedStart;
      FView.FillSome(FillMilliseconds);
      Viewer.VirtualCount := FView.Count;
      { older entries came in under those shown (the newest at the top): the list takes what is added for new
        entries above them and moves its lines down, so the place looked at and the line chosen are put back }
      if Backwards and Viewer.NewestFirst then
      begin
        if (Selected >= 0) and (Viewer.SelectedStart <> Selected) then
          Viewer.SelectEntry(Selected);
        Viewer.TopIndex := Top;
      end;
    end;

    { what programs send is kept for later; what is read from a file is in that file already }
    AddEntries(FReceiver.Take, True);

    for var Tail in FTails do
    begin
      var More: Boolean;
      AddEntries(Tail.Read(FileBytesPerTick, More), False);
    end;
  except
    { the store's file could not be written (a disk that is full or gone): said once, not at every tick. The
      programs sending wait meanwhile, and receiving goes on when the message is closed }
    on Problem: EStreamError do
    begin
      ReceiveTimer.Enabled := False;
      try
        MessageDlg(Tr(SStoreFailed) + #13#10 + Problem.Message, mtError, [mbOK], 0);
      finally
        ReceiveTimer.Enabled := True;
      end;
    end;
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
  var Place := if Viewer.NewestFirst then FView.Count - 1 - ARow else ARow;
  Result := if (Place >= 0) and (Place < FView.Count) then FView[Place] else -1;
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
  Result.Text := if Length(AText) > FShownLetters then Copy(AText, 1, FShownLetters) + '…' else AText;
  Result.Detail := '';
end;

procedure TMainWindow.ViewerGetEntry(ASender: TObject; AIndex: Integer; var AEntry: TLogEntry);
begin
  if (AIndex < 0) or (AIndex >= FView.Count) or not FStore.Has(FView[AIndex]) then
    Exit;

  var Entry := FView[AIndex];
  AEntry := if FFindingWhole then StoredEntry(Entry) else ShownEntry(Entry, FStore.Head(Entry), FStore.Text(Entry));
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

  var AlertFrom := if not AKeep then llFatal else if Settings.AlertLevel = 1 then llError
    else if Settings.AlertLevel = 2 then llWarning else llFatal;
  var Alerting := AKeep and (Settings.AlertLevel in [1, 2]);
  var Alerted := False;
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
      end
      else if Alerting and (Received.Entry.Level >= AlertFrom) then
        Alerted := True;

      if AKeep and (FArchive <> nil) then
        FArchive.Add(Received.Source, Received.Entry);

      var Added := FStore.Add(Received.Source, Received.Entry);
      if FPaused then
        Continue;

      FView.Add(Added, Received.Entry);
    end;
  finally
    Viewer.EndUpdate;
  end;

  if Alerted then
    Alert;

  { to the disk, and the oldest out when there are too many: those leave the list too }
  FStore.Flush;
  var Gone := FView.DropGone;
  if Gone > 0 then
  begin
    if Gone <= Viewer.VirtualCount then
      Viewer.VirtualRemoved(Gone)
    else
      Viewer.VirtualReset(FView.Count);
  end;
  if not FPaused then
    Viewer.VirtualCount := FView.Count;
  if AKeep and (FArchive <> nil) then
    try
      FArchive.Flush;
    except
      { a disk that is full or gone: shown all the same, kept no more }
      FreeAndNil(FArchive);
    end;
end;

{ an entry the options ask to be told of came in: the taskbar's button flashes until the window is brought to the
  front. Nothing when it is in front already }
procedure TMainWindow.Alert;
const
  FlashTray = 2;
  FlashUntilFront = 12;
begin
  if GetForegroundWindow = Handle then
    Exit;

  var Flash := Default(TFlashWInfo);
  Flash.cbSize := SizeOf(Flash);
  Flash.hwnd := Handle;
  Flash.dwFlags := FlashTray or FlashUntilFront;
  FlashWindowEx(Flash);
  if Settings.AlertSound and (GetTickCount64 - FAlertSounded >= AlertSoundMilliseconds) then
  begin
    FAlertSounded := GetTickCount64;
    MessageBeep(MB_ICONHAND);
  end;
end;

procedure TMainWindow.FillViewer;
begin
  { the choices as the window has them now: what is unchecked in the list's headers }
  FView.Hide(Viewer.Filter.ExcludedTags, Viewer.Filter.ExcludedSources);
  { what can be judged in a moment now, the rest at the timer's ticks (a search reads every message from the disk) }
  { the newest first when they are at the top: what is in sight comes first either way }
  FView.BeginFill(Viewer.NewestFirst);
  FView.FillSome(FillMilliseconds);

  Viewer.VirtualReset(FView.Count);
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

  if Levels <> FView.Levels then
  begin
    FView.Levels := Levels;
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
  var Sponsor := StatusBar.Panels.Find('sponsor');
  Sponsor.Text := Tr(SSponsor);
  Sponsor.Hint := Tr(SSponsorHint);

  ListenButton.IconName := if FPaused then 'play' else 'pause';
  ListenButton.Hint := if FPaused then Tr(SListenStart) else Tr(SListenPause);
  ListenButton.Down := FPaused;
  PinButton.Down := not Viewer.AutoScroll;
  PinButton.Hint := Tr(SPin);
  OpenButton.Hint := CommandHint(ActOpen);
  SaveButton.Hint := CommandHint(ActSave);
  ClearButton.Hint := CommandHint(ActClear);
  NewestButton.Hint := CommandHint(ActNewestFirst);
  NewestButton.Down := ActNewestFirst.Checked;
  DetailButton.Hint := CommandHint(ActDetail);
  DetailButton.Down := ActDetail.Checked;
  PresetsButton.Hint := CommandHint(ActPresets);
  ClearFiltersButton.Hint := CommandHint(ActClearFilters);
  OptionsButton.Hint := CommandHint(ActOptions);
end;

{ a command's name as its button's hint: the menu's text without the letter to press and the dots, and its key }
function TMainWindow.CommandHint(AAction: TAction): string;
begin
  Result := AAction.Caption;
  var Opening := Result.IndexOf('(&');
  if (Opening >= 0) and (Opening + 3 < Result.Length) and (Result.Chars[Opening + 3] = ')') then
    Result := Result.Remove(Opening, 4);
  Result := Result.Replace('&', '').Replace('...', '').Trim;
  if AAction.ShortCut <> 0 then
    Result := Result + ' (' + ShortCutToText(AAction.ShortCut) + ')';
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
  RightEdge = 8;
begin
  { the level and the tag are chosen in the list's headers: their boxes leave the bar, the rest moves up }
  Viewer.Visibility.ShowHeaderFilters := True;
  Viewer.OnFilterChanged := ViewerFilterChanged;
  LevelLabel.Visible := False;
  LevelEdit.Visible := False;
  TagLabel.Visible := False;
  TagEdit.Visible := False;

  TextLabel.Left := OptionsButton.Left + OptionsButton.Width + Gap;
  TextEdit.Left := TextLabel.Left + TextLabel.Width + LabelGap;
  { to the bar's right edge, and with it when the window is made wider or narrower }
  TextEdit.Width := Max(FilterBar.Width - TextEdit.Left - RightEdge, 120);
end;

{ a level, a tag or a program checked in a header: the list only notes it, and the entries are chosen here, from
  the whole store. A moment after the last click, not at each }
procedure TMainWindow.ViewerFilterChanged(Sender: TObject);
begin
  FView.Levels := Viewer.Filter.Levels;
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
  FView.Search := TLogQuery.Parse(TextEdit.Text);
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
    else if FView.Steps <> nil then
    begin
      FView.Steps := Copy(FView.Steps, 0, Length(FView.Steps) - 1);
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
    FView.Steps := FView.Steps + [Query];
    FSearchStepTexts := FSearchStepTexts + [Typed];
    TextEdit.Text := '';
    ShowSearchSteps;
    FilterTimerTimer(Sender);
  end;
  TextEdit.SetFocus;
end;

procedure TMainWindow.SearchResetExecute(Sender: TObject);
begin
  FView.Steps := nil;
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
  var Terms := FView.Search.Terms;
  for var Step in FView.Steps do
    Terms := Terms + Step.Terms;
  Viewer.SearchTerms := Terms;
  ApplyHighlights;
end;

{ the list's rules: the regular expressions searched for, then the marks of the options (a line's place is the
  first rule's that finds it) }
procedure TMainWindow.ApplyHighlights;
begin
  var Rules := Viewer.HighlightRules;
  Rules.BeginUpdate;
  try
    Rules.Clear;
    var Patterns := FView.Search.Patterns;
    for var Step in FView.Steps do
      Patterns := Patterns + Step.Patterns;
    for var Pattern in Patterns do
    begin
      var Rule := Rules.Add('(?i)' + Pattern, FoundLetters);
      Rule.BgColor := FoundGround;
    end;

    for var Line in Settings.Highlights.Split([#10]) do
    begin
      var Parts := Line.Split([#9]);
      if Length(Parts) <> 2 then
        Continue;
      var Colour := StrToIntDef(Parts[0], 1);
      var Pattern := MarkPattern(Parts[1]);
      if (Pattern <> '') and (Colour >= Low(MarkColours)) and (Colour <= High(MarkColours)) then
        Rules.Add(Pattern, MarkColours[Colour], True);
    end;
  finally
    Rules.EndUpdate;
  end;
  Viewer.SyntaxHighlight := Rules.Count > 0;
end;

{ the next line of those shown that has what is searched for: the search typed, or else the one fixed last }
procedure TMainWindow.Find(AForward: Boolean);
begin
  var Query := FView.Search;
  var Typed := Trim(TextEdit.Text);
  if Query.IsEmpty and (FView.Steps <> nil) then
  begin
    Query := FView.Steps[High(FView.Steps)];
    Typed := FSearchStepTexts[High(FSearchStepTexts)];
  end;
  if Query.IsEmpty then
  begin
    TextEdit.SetFocus;
    Exit;
  end;

  { the list tries its lines with the search, selects the one found and brings it into view. The lines are given
    whole meanwhile (ViewerGetEntry): the search looks where the filter does, in the detail and past a long
    message's start }
  var Found: Boolean;
  FFindingWhole := True;
  try
    Found := Viewer.FindEntry(
      function(AEntry: TLogEntry): Boolean
      begin
        Result := Query.Matches(LowerCase(AEntry.Tag + #10 + AEntry.Text + #10 + AEntry.Detail));
      end, AForward);
  finally
    FFindingWhole := False;
  end;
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

  { several lines chosen: how many, and the time from the first of them to the last }
  var First := StoredAt(Min(Viewer.SelectedStart, Viewer.SelectedEnd));
  var Last := StoredAt(Max(Viewer.SelectedStart, Viewer.SelectedEnd));
  if (Viewer.SelectedStart <> Viewer.SelectedEnd) and FStore.Has(First) and FStore.Has(Last) then
    StatusBar.Panels.Find('message').Text := Format(Tr(SSelected), [Abs(Viewer.SelectedEnd - Viewer.SelectedStart) + 1,
      SpanText(FStore.Head(Last).Timestamp - FStore.Head(First).Timestamp)])
  else
    ShowSearchSteps;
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
  FDetailSpan := '';
  if FDetailShown then
  begin
    FDetailEntry := StoredEntry(Stored);
    { the entry before it among those shown: the older neighbour, whichever way the list runs }
    var Place := if Viewer.NewestFirst then FView.Count - 1 - Selected else Selected;
    if (Place > 0) and (Place < FView.Count) and FStore.Has(FView[Place - 1]) then
      FDetailSpan := '+' + SpanText(FDetailEntry.Timestamp - FStore.Head(FView[Place - 1]).Timestamp);
  end;
  ShowDetailEntry;
end;

{ FDetailEntry in the parts the window shows: the message for the head, and under it either a body with the
  syntax that colours it or bytes. The toolbar's "as it came" leaves JSON as it is, "bytes" makes bytes of the text }
procedure TMainWindow.DetailParts(out AMessage, ABody, ASyntax: string; out ABytes: TBytes);
begin
  var Parts := DetailPartsOf(FDetailEntry, FDetailRaw, FDetailHex);
  AMessage := if Parts.MessageIsBytes then Format(Tr(SBinaryMessage), [Length(Parts.Bytes)]) else Parts.Message;
  ABody := Parts.Body;
  ASyntax := Parts.Syntax;
  ABytes := Parts.Bytes;
end;

function TMainWindow.DetailHead: string;
begin
  Result := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', FDetailEntry.Timestamp) + '  ' + FDetailEntry.Level.ToString;
  if FDetailEntry.Source <> '' then
    Result := Result + '  ' + FDetailEntry.Source;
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

  Result := HexText(Bytes);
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
  if FDetailSpan <> '' then
    Head := Head + '  ' + FDetailSpan;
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

  var Errors := Format(Tr(SErrors), [FStore.LevelCount(llError) + FStore.LevelCount(llFatal)]);
  var Warnings := Format(Tr(SWarnings), [FStore.LevelCount(llWarning)]);

  { set only when changed: the timer comes here ten times a second }
  var Status := Receive + #9 + Count + #9 + Errors + #9 + Warnings;
  if Status = FStatusShown then
    Exit;
  FStatusShown := Status;
  StatusBar.Panels.Find('errors').Text := Errors;
  StatusBar.Panels.Find('warnings').Text := Warnings;
  StatusBar.Panels.Find('receive').Text := Receive;
  StatusBar.Panels.Find('count').Text := Count;
end;

{ the errors' count or the warnings' pressed: those levels only (a warning and worse), and all again at the
  next press }
procedure TMainWindow.StatusPanelClick(Sender: TObject; APanelIndex: Integer);
const
  SponsorPage = 'https://github.com/sponsors/civilian7';
begin
  if APanelIndex = StatusBar.Panels.Find('sponsor').Index then
  begin
    ShellExecuteW(0, 'open', SponsorPage, nil, nil, SW_SHOWNORMAL);
    Exit;
  end;

  var Wanted: TLogLevels;
  if APanelIndex = StatusBar.Panels.Find('errors').Index then
    Wanted := [llError, llFatal]
  else if APanelIndex = StatusBar.Panels.Find('warnings').Index then
    Wanted := [llWarning, llError, llFatal]
  else
    Exit;

  Viewer.Filter.Levels := if Viewer.Filter.Levels = Wanted then AllLogLevels else Wanted;
end;

{ ---- the menus of the right button ---- }

function TMainWindow.StartMenu: TPopupMenu;
begin
  if FTitleMenu = nil then
    FTitleMenu := TPopupMenu.Create(Self);
  FTitleMenu.Items.Clear;
  Result := FTitleMenu;
end;

procedure TMainWindow.AddCommand(AMenu: TPopupMenu; AAction: TAction);
begin
  var Command := AAction;
  Command.Update;
  var Item := AMenu.AddItem(Command.Caption, procedure(Sender: TObject) begin Command.Execute end,
    ShortCutToText(Command.ShortCut));
  Item.Checked := Command.Checked;
  Item.Enabled := Command.Enabled;
end;

{ at the pointer; from the keyboard (no place given) inside the control }
procedure TMainWindow.ShowMenu(AMenu: TPopupMenu; AControl: TControl; const AMousePos: TPoint);
begin
  var Place: TPoint;
  if (AMousePos.X = -1) and (AMousePos.Y = -1) then
    Place := AControl.ClientToScreen(Point(8, 8))
  else
    Place := AControl.ClientToScreen(AMousePos);
  AMenu.Popup(Place.X, Place.Y);
end;

function TMainWindow.LevelsChoice(const ALevels: TLogLevels): TMenuClickEvent;
begin
  var Wanted := ALevels;
  Result := procedure(Sender: TObject)
    begin
      Viewer.Filter.Levels := Wanted;
    end;
end;

{ the other programs unchecked in the header of the list; ASource '': all of them shown again }
procedure TMainWindow.ShowOnlySource(const ASource: string);
begin
  var Names := TStringList.Create;
  try
    if ASource <> '' then
      for var Name in FSources do
        if Name <> ASource then
          Names.Add(Name);
    Viewer.Filter.ExcludedSources := Names;
  finally
    Names.Free;
  end;
  Viewer.Invalidate;
end;

function TMainWindow.SourceChoice(const ASource: string; AHide: Boolean): TMenuClickEvent;
begin
  var Source := ASource;
  var Hide := AHide;
  Result := procedure(Sender: TObject)
    begin
      if Hide then
      begin
        var Names := TStringList.Create;
        try
          Names.Assign(Viewer.Filter.ExcludedSources);
          if Names.IndexOf(Source) < 0 then
            Names.Add(Source);
          Viewer.Filter.ExcludedSources := Names;
        finally
          Names.Free;
        end;
        Viewer.Invalidate;
      end
      else
        ShowOnlySource(Source);
      FilterTimerTimer(nil);
    end;
end;

function TMainWindow.TagChoice(const ATag: string; AHide: Boolean): TMenuClickEvent;
begin
  var Tag := ATag;
  var Hide := AHide;
  Result := procedure(Sender: TObject)
    begin
      if Hide then
      begin
        var Names := TStringList.Create;
        try
          Names.Assign(Viewer.Filter.ExcludedTags);
          if Names.IndexOf(Tag) < 0 then
            Names.Add(Tag);
          Viewer.Filter.ExcludedTags := Names;
        finally
          Names.Free;
        end;
        Viewer.Invalidate;
        FilterTimerTimer(nil);
      end
      else
        TagEdit.Text := Tag;
    end;
end;

function TMainWindow.HeaderFilterChoice(AColumn: TLogColumn): TMenuClickEvent;
begin
  var Column := AColumn;
  Result := procedure(Sender: TObject)
    begin
      Viewer.ShowHeaderFilter(Column);
    end;
end;

{ the headers: the columns shown, and the filter of the one pressed }
procedure TMainWindow.HeaderMenu(AMenu: TPopupMenu; AColumn: TLogColumn);
begin
  if AColumn in [lcLevel, lcSource, lcTag] then
  begin
    AMenu.AddItem(Tr(SMenuColumnFilter), HeaderFilterChoice(AColumn));
    AMenu.AddItem('-');
  end;
  AddCommand(AMenu, ActColumnDate);
  AddCommand(AMenu, ActColumnTime);
  AddCommand(AMenu, ActColumnLevel);
  AddCommand(AMenu, ActColumnSource);
  AddCommand(AMenu, ActColumnTag);
  AMenu.AddItem('-');
  AddCommand(AMenu, ActClearFilters);
end;

{ the lines: copying, and choices made from the entry chosen (its level, where it came from, its tag). The list
  chooses the line the button was pressed on; AOnEntry False: below the last line, nothing of an entry }
procedure TMainWindow.EntryMenu(AMenu: TPopupMenu; AOnEntry: Boolean);
begin
  var Chosen := AOnEntry and (Viewer.SelectedStart >= 0) and (Viewer.SelectedStart < Viewer.FilteredCount);
  var Stored := if Chosen then StoredAt(Viewer.SelectedStart) else -1;
  Chosen := FStore.Has(Stored);

  AMenu.AddItem(Tr(SMenuCopy), procedure(Sender: TObject) begin Viewer.CopySelected end, 'Ctrl+C').Enabled := Chosen;
  if Chosen then
  begin
    var Entry := StoredEntry(Stored);
    var Text := Entry.Text;
    AMenu.AddItem(Tr(SMenuCopyMessage), procedure(Sender: TObject) begin Clipboard.AsText := Text end);
    AMenu.AddItem(Tr(SMenuSelectAll), procedure(Sender: TObject) begin Viewer.EditSelectAll end, 'Ctrl+A');
    AMenu.AddItem('-');

    var Level := Entry.Level.ToString;
    AMenu.AddItem(Format(Tr(SMenuOnlyLevel), [Level]), LevelsChoice([Entry.Level]));
    if Entry.Level < llFatal then
      AMenu.AddItem(Format(Tr(SMenuLevelUp), [Level]), LevelsChoice([Entry.Level..llFatal]));
    if Viewer.Filter.Levels <> AllLogLevels then
      AMenu.AddItem(Tr(SMenuAllLevels), LevelsChoice(AllLogLevels));
    AMenu.AddItem('-');

    if Entry.Source <> '' then
    begin
      if FSources.Count > Viewer.Filter.ExcludedSources.Count + 1 then
        AMenu.AddItem(Format(Tr(SMenuOnlySource), [Entry.Source]), SourceChoice(Entry.Source, False));
      if Viewer.Filter.ExcludedSources.Count > 0 then
        AMenu.AddItem(Tr(SMenuAllSources), SourceChoice('', False));
      AMenu.AddItem(Format(Tr(SMenuHideSource), [Entry.Source]), SourceChoice(Entry.Source, True));
    end;
    if Entry.Tag <> '' then
    begin
      AMenu.AddItem(Format(Tr(SMenuOnlyTag), [Entry.Tag]), TagChoice(Entry.Tag, False));
      AMenu.AddItem(Format(Tr(SMenuHideTag), [Entry.Tag]), TagChoice(Entry.Tag, True));
    end;
  end
  else
    AMenu.AddItem(Tr(SMenuSelectAll), procedure(Sender: TObject) begin Viewer.EditSelectAll end, 'Ctrl+A');

  AddCommand(AMenu, ActClearFilters);
  AMenu.AddItem('-');
  AddCommand(AMenu, ActSave);
  AddCommand(AMenu, ActClear);
end;

procedure TMainWindow.ViewerContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  var Menu := StartMenu;
  var Row: Integer;
  var Column: TLogColumn;
  { from the keyboard (no place): the line chosen }
  if (MousePos.X = -1) and (MousePos.Y = -1) then
    EntryMenu(Menu, True)
  else
    case Viewer.HitTest(MousePos.X, MousePos.Y, Row, Column) of
      lhHeader:
        HeaderMenu(Menu, Column);
      lhRow:
        EntryMenu(Menu, True);
      lhScrollBar:
        Exit;
    else
      EntryMenu(Menu, False);
    end;
  ShowMenu(Menu, Viewer, MousePos);
  Handled := True;
end;

procedure TMainWindow.DetailContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  var Menu := StartMenu;
  Menu.AddItem(Tr(SMenuCopyAll), procedure(Sender: TObject) begin DetailCopyAllClick(Sender) end).Enabled := FDetailShown;
  Menu.AddItem(Tr(SMenuCopyMessage), procedure(Sender: TObject) begin DetailCopyMessageClick(Sender) end).Enabled :=
    FDetailShown;
  Menu.AddItem(Tr(SMenuCopyBody), procedure(Sender: TObject) begin DetailCopyBodyClick(Sender) end).Enabled :=
    FDetailShown;
  Menu.AddItem(Tr(SMenuSave), procedure(Sender: TObject) begin DetailSaveClick(Sender) end).Enabled := FDetailShown;
  Menu.AddItem('-');
  Menu.AddItem(Tr(SMenuWrap), procedure(Sender: TObject) begin DetailWrapClick(Sender) end).Checked := FDetailWrap;
  Menu.AddItem(Tr(SMenuRaw), procedure(Sender: TObject) begin DetailRawClick(Sender) end).Checked := FDetailRaw;
  Menu.AddItem(Tr(SMenuHex), procedure(Sender: TObject) begin DetailHexClick(Sender) end).Checked := FDetailHex;
  Menu.AddItem('-');
  AddCommand(Menu, ActDetail);
  ShowMenu(Menu, TControl(Sender), MousePos);
  Handled := True;
end;

procedure TMainWindow.StatusContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  var Menu := StartMenu;
  Menu.AddItem(Tr(SMenuOnlyErrors), LevelsChoice([llError, llFatal])).Checked := Viewer.Filter.Levels = [llError, llFatal];
  Menu.AddItem(Tr(SMenuWarningsUp), LevelsChoice([llWarning, llError, llFatal])).Checked :=
    Viewer.Filter.Levels = [llWarning, llError, llFatal];
  Menu.AddItem(Tr(SMenuAllLevels), LevelsChoice(AllLogLevels)).Checked := Viewer.Filter.Levels = AllLogLevels;
  Menu.AddItem('-');
  AddCommand(Menu, ActPause);
  AddCommand(Menu, ActAutoScroll);
  AddCommand(Menu, ActNewestFirst);
  AddCommand(Menu, ActDetail);
  Menu.AddItem('-');
  AddCommand(Menu, ActOptions);
  ShowMenu(Menu, StatusBar, MousePos);
  Handled := True;
end;

procedure TMainWindow.FilterBarContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  var Menu := StartMenu;
  AddCommand(Menu, ActSearchWithin);
  AddCommand(Menu, ActSearchReset);
  AddCommand(Menu, ActClearFilters);
  Menu.AddItem('-');
  AddCommand(Menu, ActPresets);
  AddCommand(Menu, ActCloseSource);
  Menu.AddItem('-');
  AddCommand(Menu, ActPause);
  ShowMenu(Menu, TControl(Sender), MousePos);
  Handled := True;
end;

{ ---- the filters kept under names ---- }

function TMainWindow.PresetChoice(APlace: Integer; ARemove: Boolean): TMenuClickEvent;
begin
  var Place := APlace;
  var Remove := ARemove;
  Result := procedure(Sender: TObject)
    begin
      var Presets := ReadPresets(Settings.Presets);
      if Place > High(Presets) then
        Exit;
      if Remove then
      begin
        Delete(Presets, Place, 1);
        Settings.Presets := WritePresets(Presets);
        SaveSettings;
      end
      else
        ApplyPreset(Presets[Place]);
    end;
end;

procedure TMainWindow.PresetsExecute(Sender: TObject);
begin
  if FTitleMenu = nil then
    FTitleMenu := TPopupMenu.Create(Self);
  FTitleMenu.Items.Clear;
  var Presets := ReadPresets(Settings.Presets);
  for var I := 0 to High(Presets) do
    FTitleMenu.AddItem(Presets[I].Name, PresetChoice(I, False));
  if Presets <> nil then
    FTitleMenu.AddItem('-');
  FTitleMenu.AddItem(Tr(SPresetKeep), procedure(Sender: TObject) begin KeepPreset(Sender) end);
  if Presets <> nil then
    FTitleMenu.AddItem('-');
  for var I := 0 to High(Presets) do
    FTitleMenu.AddItem(Format(Tr(SPresetRemove), [Presets[I].Name]), PresetChoice(I, True));

  { at the pointer when it is in the window (the menu's item, a right click), or else under the filter bar's start:
    the key can be pressed with the pointer anywhere }
  var Place: TPoint;
  GetCursorPos(Place);
  var Window: TRect;
  GetWindowRect(Handle, Window);
  if not PtInRect(Window, Place) then
    Place := FilterBar.ClientToScreen(Point(8, FilterBar.Height));
  FTitleMenu.Popup(Place.X, Place.Y);
end;

{ the choices as they are now, under a name; one of that name already is replaced }
procedure TMainWindow.KeepPreset(Sender: TObject);
begin
  var Name := '';
  if not InputQuery(Tr(SPresetCaption), Tr(SPresetName), Name) or (Trim(Name) = '') then
    Exit;

  var Preset: TFilterPreset;
  Preset.Name := Trim(Name);
  Preset.Levels := FView.Levels;
  Preset.Source := '';
  Preset.Search := Trim(TextEdit.Text);
  Preset.Steps := Copy(FSearchStepTexts);
  Preset.HiddenTags := Viewer.Filter.ExcludedTags.ToStringArray;
  Preset.HiddenSources := Viewer.Filter.ExcludedSources.ToStringArray;

  var Presets := ReadPresets(Settings.Presets);
  var Place := Length(Presets);
  for var I := 0 to High(Presets) do
    if SameText(Presets[I].Name, Preset.Name) then
      Place := I;
  if Place = Length(Presets) then
    SetLength(Presets, Place + 1);
  Presets[Place] := Preset;
  Settings.Presets := WritePresets(Presets);
  SaveSettings;
end;

procedure TMainWindow.ApplyPreset(const APreset: TFilterPreset);
begin
  var Names := TStringList.Create;
  try
    for var Name in APreset.HiddenTags do
      Names.Add(Name);
    Viewer.Filter.ExcludedTags := Names;
    Names.Clear;
    for var Name in APreset.HiddenSources do
      Names.Add(Name);
    Viewer.Filter.ExcludedSources := Names;
  finally
    Names.Free;
  end;

  var Steps: TArray<TLogQuery> := nil;
  for var Step in APreset.Steps do
    Steps := Steps + [TLogQuery.Parse(Step)];
  FView.Steps := Steps;
  FSearchStepTexts := Copy(APreset.Steps);
  { kept by 1.3.0 or before, with the one program its box chose: the others are unchecked }
  if FSources.IndexOf(APreset.Source) >= 0 then
    ShowOnlySource(APreset.Source);
  TextEdit.Text := APreset.Search;
  { the headers show the levels; the list is filled once, below }
  Viewer.Filter.Levels := APreset.Levels;
  FView.Levels := APreset.Levels;
  Viewer.Invalidate;
  ShowSearchSteps;
  FilterTimerTimer(nil);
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

{ the program of the line chosen leaves the list of programs, and a file is followed no more. What it sent before
  is shown no more; when it sends again it is back, with the new entries only }
procedure TMainWindow.CloseSourceExecute(Sender: TObject);
begin
  if (Viewer.SelectedStart < 0) or (Viewer.SelectedStart >= Viewer.FilteredCount) then
    Exit;
  var Stored := StoredAt(Viewer.SelectedStart);
  if not FStore.Has(Stored) then
    Exit;
  var Source := StoredEntry(Stored).Source;
  var Selected := FSources.IndexOf(Source);
  if Selected < 0 then
    Exit;

  for var I := FTails.Count - 1 downto 0 do
    if FTails[I].Source = Source then
      FTails.Delete(I);
  FView.CloseSource(Source);
  FSources.Delete(Selected);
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
    FView.From := Now
  else if Sender = ActFromFive then
    FView.From := Now - 5 / (24 * 60)
  else if Sender = ActFromHour then
    FView.From := Now - 1 / 24
  else if Sender = ActFromToday then
    FView.From := Date
  else
    FView.From := 0;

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
          { all of them: those not judged yet too }
          if FView.Filling then
          begin
            FView.FillSome(MaxInt);
            Viewer.VirtualCount := FView.Count;
          end;
          var Writer := TStreamWriter.Create(Dialog.FileName, False, TEncoding.UTF8);
          try
            for var I := 0 to FView.Count - 1 do
              if FStore.Has(FView[I]) then
              begin
                { a log file's line has no place for the program: with several of them it goes before the tag }
                var Entry := StoredEntry(FView[I]);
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
  FView.Clear;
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
  ShowButtons;
end;

procedure TMainWindow.DetailExecute(Sender: TObject);
begin
  var Shown := not DetailPanel.Visible;
  DetailPanel.Visible := Shown;
  DetailSplitter.Visible := Shown;
  ActDetail.Checked := Shown;
  ShowDetail;
  ShowButtons;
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
  ShowButtons;
  ShowUpdate(nil);
  ShowSearchSteps;
  FStatusShown := '';
  ShowStatus;
end;

procedure TMainWindow.OptionsExecute(Sender: TObject);
begin
  { what the window has now goes to the settings first: the options show it, and write it back }
  KeepSettings;
  var Language := Settings.Language;
  if not EditOptions(Self) then
    Exit;

  if Settings.Language <> Language then
    ShowLanguage;
  ApplyOptions;
end;

{ the settings as the options left them, to the window: what was not changed is set to what it is already }
procedure TMainWindow.ApplyOptions;
begin
  var Kept := Settings;
  if Ord(Application.ColorScheme) <> Kept.ColorScheme then
  begin
    Application.ColorScheme := TColorScheme(Kept.ColorScheme);
    ThemeButton.IconName := if Kept.ColorScheme = Ord(csDark) then 'theme-dark' else 'theme-light';
  end;

  { where the viewer listens: what the command line named stays for this run }
  var Pipe := if Kept.PipeName = '' then LogRelayPipeName else Kept.PipeName;
  var PipeWanted := Kept.UsePipe;
  var UdpWanted := Kept.UseUdp;
  if not FPipeFixed then
    FPipeName := Pipe;
  var Port: Word := if (Kept.UdpPort > 0) and (Kept.UdpPort <= High(Word)) then Kept.UdpPort else LOG_RELAY_UDP_PORT;
  if not FUdpFixed then
    FUdpPort := Port;

  { the list and the detail window; this sets the receiving's checks to the settings too }
  ApplySettings;
  ActUdpAny.Checked := FUdpAny;
  FillViewer;

  if FReceiver.PipeActive and (not PipeWanted or (FReceiver.PipeName <> FPipeName)) then
    FReceiver.StopPipe;
  if PipeWanted and not FReceiver.PipeActive then
    StartPipe;
  if UdpWanted then
    StartUdp
  else if FReceiver.UdpActive then
    FReceiver.StopUdp;

  CheckRegularly(Kept.CheckUpdates);
  OpenArchive;
  FStore.SetLimits(Kept.MaxStored, Int64(Kept.MaxStoredMB) * 1024 * 1024);
  ShowDetail;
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
