unit OptionsForm;

{ The options, a page for each kind: the language and the theme, the list and how its lines are written, the
  detail window, where the viewer listens, and how much it keeps (LogSettings). The window that opens it applies
  what was changed. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.Edit,
  Vcl.ComboBox,
  Vcl.CheckControls,
  Vcl.Samples.Spin,
  Vcl.Panel,
  Vcl.PageControl,
  LogSettings,
  Vcl.Buttons;
{$ENDREGION}

type
  TOptionsWindow = class(TForm)
  published
    Pages: TPageControl;
    GeneralPage: TPageTabSheet;
    LanguageLabel: TLabel;
    LanguageCombo: TComboBox;
    ThemeLabel: TLabel;
    ThemeCombo: TComboBox;
    UpdateCheck: TCheckBox;
    ListPage: TPageTabSheet;
    AutoScrollCheck: TCheckBox;
    NewestCheck: TCheckBox;
    DateCheck: TCheckBox;
    TimeCheck: TCheckBox;
    LevelCheck: TCheckBox;
    SourceCheck: TCheckBox;
    TagCheck: TCheckBox;
    NumbersCheck: TCheckBox;
    GridCheck: TCheckBox;
    FormatPage: TPageTabSheet;
    TimeFormatLabel: TLabel;
    TimeFormatCombo: TComboBox;
    DateFormatLabel: TLabel;
    DateFormatCombo: TComboBox;
    FontSizeLabel: TLabel;
    FontSizeCombo: TComboBox;
    LettersLabel: TLabel;
    LettersEdit: TSpinEdit;
    DetailCheck: TCheckBox;
    WrapCheck: TCheckBox;
    PrettyCheck: TCheckBox;
    ReceivePage: TPageTabSheet;
    PipeCheck: TCheckBox;
    PipeLabel: TLabel;
    PipeEdit: TEdit;
    UdpCheck: TCheckBox;
    PortLabel: TLabel;
    PortEdit: TSpinEdit;
    AnyCheck: TCheckBox;
    AllowLabel: TLabel;
    AllowEdit: TEdit;
    KeepPage: TPageTabSheet;
    KeepCheck: TCheckBox;
    KeepDaysLabel: TLabel;
    KeepDaysEdit: TSpinEdit;
    StoredLabel: TLabel;
    StoredEdit: TSpinEdit;
    StoredMBLabel: TLabel;
    StoredMBEdit: TSpinEdit;
    AlertLabel: TLabel;
    AlertCombo: TComboBox;
    SoundCheck: TCheckBox;
    HighlightPage: TPageTabSheet;
    HighlightEdit1: TEdit;
    HighlightCombo1: TComboBox;
    HighlightEdit2: TEdit;
    HighlightCombo2: TComboBox;
    HighlightEdit3: TEdit;
    HighlightCombo3: TComboBox;
    HighlightEdit4: TEdit;
    HighlightCombo4: TComboBox;
    HighlightEdit5: TEdit;
    HighlightCombo5: TComboBox;
    HighlightEdit6: TEdit;
    HighlightCombo6: TComboBox;
    Footer: TPanel;
    DefaultsButton: TButton;
    OkButton: TButton;
    CancelButton: TButton;
    procedure DefaultsClick(Sender: TObject);
  private
    procedure ReadSettings(AKept: TLogSettings);
    procedure WriteSettings;
  end;

{ True: the settings were changed and saved }
function EditOptions(AOwner: TComponent): Boolean;

implementation

{$REGION 'uses'}
uses
  System.UITypes,
  System.Math,
  System.Log.Relay,
  LogLang;
{$ENDREGION}

{$R *.form}

const
  Languages: array[0..2] of string = ('', 'ko', 'en');
  { in the order of the boxes' items; the first is the one used when nothing is chosen }
  TimeFormats: array[0..2] of string = ('hh:nn:ss.zzz', 'hh:nn:ss', 'hh:nn');
  DateFormats: array[0..2] of string = ('yyyy-mm-dd', 'mm-dd', 'yy.mm.dd');
  HighlightRows = 6;
  HighlightColours = 6;
  { 0: the list's own size }
  FontSizes: array[0..8] of Integer = (0, 8, 9, 10, 11, 12, 14, 16, 18);

function EditOptions(AOwner: TComponent): Boolean;
begin
  var Window := TOptionsWindow.Create(AOwner);
  try
    TranslateForm(Window);
    Window.ReadSettings(Settings);
    Result := Window.ShowModal = mrOk;
    if Result then
    begin
      Window.WriteSettings;
      SaveSettings;
    end;
  finally
    Window.Free;
  end;
end;

{ where AText is in ATexts; 0 when it is not there }
function PlaceOf(const AText: string; const ATexts: array of string): Integer;
begin
  Result := 0;
  for var I := 0 to High(ATexts) do
    if SameText(AText, ATexts[I]) then
      Exit(I);
end;

{ every box as the program has it when nothing was ever chosen; kept only with OK }
procedure TOptionsWindow.DefaultsClick(Sender: TObject);
begin
  var Fresh := TLogSettings.Create;
  try
    ReadSettings(Fresh);
  finally
    Fresh.Free;
  end;
end;

procedure TOptionsWindow.ReadSettings(AKept: TLogSettings);
begin
  var Kept := AKept;
  LanguageCombo.ItemIndex := PlaceOf(Kept.Language, Languages);
  ThemeCombo.ItemIndex := if (Kept.ColorScheme >= 0) and (Kept.ColorScheme <= 2) then Kept.ColorScheme else 0;
  UpdateCheck.Checked := Kept.CheckUpdates;
  AlertCombo.ItemIndex := if (Kept.AlertLevel >= 0) and (Kept.AlertLevel <= 2) then Kept.AlertLevel else 0;
  SoundCheck.Checked := Kept.AlertSound;

  { the marks: a line for each row, the colour's number and the text }
  var Marks := Kept.Highlights.Split([#10]);
  for var I := 1 to HighlightRows do
  begin
    var Parts: TArray<string> := nil;
    if I <= Length(Marks) then
      Parts := Marks[I - 1].Split([#9]);
    var Colour := if Length(Parts) = 2 then StrToIntDef(Parts[0], 1) else 1;
    (FindComponent('HighlightEdit' + IntToStr(I)) as TEdit).Text := if Length(Parts) = 2 then Parts[1] else '';
    (FindComponent('HighlightCombo' + IntToStr(I)) as TComboBox).ItemIndex :=
      if (Colour >= 1) and (Colour <= HighlightColours) then Colour - 1 else 0;
  end;

  AutoScrollCheck.Checked := Kept.AutoScroll;
  NewestCheck.Checked := Kept.NewestFirst;
  DateCheck.Checked := Kept.ShowDate;
  TimeCheck.Checked := Kept.ShowTime;
  LevelCheck.Checked := Kept.ShowLevel;
  SourceCheck.Checked := Kept.ShowSource;
  TagCheck.Checked := Kept.ShowTag;
  NumbersCheck.Checked := Kept.ShowLineNumbers;
  GridCheck.Checked := Kept.GridLines;

  TimeFormatCombo.ItemIndex := PlaceOf(Kept.TimeFormat, TimeFormats);
  DateFormatCombo.ItemIndex := PlaceOf(Kept.DateFormat, DateFormats);
  FontSizeCombo.ItemIndex := 0;
  for var I := 1 to High(FontSizes) do
    if FontSizes[I] = Kept.FontSize then
      FontSizeCombo.ItemIndex := I;
  LettersEdit.Value := Kept.ShownLetters;
  DetailCheck.Checked := Kept.ShowDetail;
  WrapCheck.Checked := Kept.DetailWrap;
  PrettyCheck.Checked := not Kept.DetailRaw;

  PipeCheck.Checked := Kept.UsePipe;
  PipeEdit.Text := if Kept.PipeName = '' then LogRelayPipeName else Kept.PipeName;
  UdpCheck.Checked := Kept.UseUdp;
  PortEdit.Value := if Kept.UdpPort = 0 then LOG_RELAY_UDP_PORT else Kept.UdpPort;
  AnyCheck.Checked := Kept.UdpAny;
  AllowEdit.Text := Kept.UdpAllow;

  KeepCheck.Checked := Kept.KeepReceived;
  KeepDaysEdit.Value := Kept.KeepDays;
  StoredEdit.Value := Kept.MaxStored;
  StoredMBEdit.Value := Kept.MaxStoredMB;
end;

procedure TOptionsWindow.WriteSettings;
begin
  var Kept := Settings;
  if LanguageCombo.ItemIndex >= 0 then
    Kept.Language := Languages[LanguageCombo.ItemIndex];
  if ThemeCombo.ItemIndex >= 0 then
    Kept.ColorScheme := ThemeCombo.ItemIndex;
  Kept.CheckUpdates := UpdateCheck.Checked;
  if AlertCombo.ItemIndex >= 0 then
    Kept.AlertLevel := AlertCombo.ItemIndex;
  Kept.AlertSound := SoundCheck.Checked;

  var Marks := '';
  for var I := 1 to HighlightRows do
  begin
    var Typed := Trim((FindComponent('HighlightEdit' + IntToStr(I)) as TEdit).Text);
    var Colour := (FindComponent('HighlightCombo' + IntToStr(I)) as TComboBox).ItemIndex + 1;
    if Typed <> '' then
      Marks := Marks + (if Marks = '' then '' else #10) + IntToStr(Max(Colour, 1)) + #9 + Typed;
  end;
  Kept.Highlights := Marks;

  Kept.AutoScroll := AutoScrollCheck.Checked;
  Kept.NewestFirst := NewestCheck.Checked;
  Kept.ShowDate := DateCheck.Checked;
  Kept.ShowTime := TimeCheck.Checked;
  Kept.ShowLevel := LevelCheck.Checked;
  Kept.ShowSource := SourceCheck.Checked;
  Kept.ShowTag := TagCheck.Checked;
  Kept.ShowLineNumbers := NumbersCheck.Checked;
  Kept.GridLines := GridCheck.Checked;

  { the first of each is the list's own: kept as '' and 0 }
  Kept.TimeFormat := if TimeFormatCombo.ItemIndex > 0 then TimeFormats[TimeFormatCombo.ItemIndex] else '';
  Kept.DateFormat := if DateFormatCombo.ItemIndex > 0 then DateFormats[DateFormatCombo.ItemIndex] else '';
  Kept.FontSize := if FontSizeCombo.ItemIndex > 0 then FontSizes[FontSizeCombo.ItemIndex] else 0;
  Kept.ShownLetters := Round(LettersEdit.Value);
  Kept.ShowDetail := DetailCheck.Checked;
  Kept.DetailWrap := WrapCheck.Checked;
  Kept.DetailRaw := not PrettyCheck.Checked;

  Kept.UsePipe := PipeCheck.Checked;
  var Pipe := Trim(PipeEdit.Text);
  Kept.PipeName := if (Pipe = LogRelayPipeName) or (Pipe = '') then '' else Pipe;
  Kept.UseUdp := UdpCheck.Checked;
  var Port := Round(PortEdit.Value);
  Kept.UdpPort := if Port = LOG_RELAY_UDP_PORT then 0 else Port;
  Kept.UdpAny := AnyCheck.Checked;
  Kept.UdpAllow := Trim(AllowEdit.Text);

  Kept.KeepReceived := KeepCheck.Checked;
  Kept.KeepDays := Round(KeepDaysEdit.Value);
  Kept.MaxStored := Round(StoredEdit.Value);
  Kept.MaxStoredMB := Round(StoredMBEdit.Value);
end;

end.
