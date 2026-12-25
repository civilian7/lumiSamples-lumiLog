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
    Footer: TPanel;
    OkButton: TButton;
    CancelButton: TButton;
  private
    procedure ReadSettings;
    procedure WriteSettings;
  end;

{ True: the settings were changed and saved }
function EditOptions(AOwner: TComponent): Boolean;

implementation

{$REGION 'uses'}
uses
  System.UITypes,
  System.Log.Relay,
  LogLang,
  LogSettings;
{$ENDREGION}

{$R *.form}

const
  Languages: array[0..2] of string = ('', 'ko', 'en');
  { in the order of the boxes' items; the first is the one used when nothing is chosen }
  TimeFormats: array[0..2] of string = ('hh:nn:ss.zzz', 'hh:nn:ss', 'hh:nn');
  DateFormats: array[0..2] of string = ('yyyy-mm-dd', 'mm-dd', 'yy.mm.dd');
  { 0: the list's own size }
  FontSizes: array[0..8] of Integer = (0, 8, 9, 10, 11, 12, 14, 16, 18);

function EditOptions(AOwner: TComponent): Boolean;
begin
  var Window := TOptionsWindow.Create(AOwner);
  try
    TranslateForm(Window);
    Window.ReadSettings;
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

procedure TOptionsWindow.ReadSettings;
begin
  var Kept := Settings;
  LanguageCombo.ItemIndex := PlaceOf(Kept.Language, Languages);
  ThemeCombo.ItemIndex := if (Kept.ColorScheme >= 0) and (Kept.ColorScheme <= 2) then Kept.ColorScheme else 0;
  UpdateCheck.Checked := Kept.CheckUpdates;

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
