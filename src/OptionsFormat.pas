unit OptionsFormat;

{ A page of the options (OptionsForm): how the lines and the detail are written. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Frame,
  Vcl.Labels,
  Vcl.ComboBox,
  Vcl.CheckControls,
  Vcl.Samples.Spin,
  Vcl.SettingsForm,
  LogSettings;
{$ENDREGION}

type
  TOptionsFormat = class(TFrame, ISettingsPage, ISettingsPageDefaults)
  published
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
  private
    procedure ShowSettings(AKept: TLogSettings);
  public
    { ISettingsPage }
    procedure LoadSettings;
    procedure SaveSettings;
    { ISettingsPageDefaults: the boxes as the program has them when nothing was ever chosen; kept only with OK }
    procedure ResetToDefaults;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  LogLang;
{$ENDREGION}

{$R *.form}

const
  { in the order of the boxes' items; the first is the one used when nothing is chosen }
  TimeFormats: array[0..2] of string = ('hh:nn:ss.zzz', 'hh:nn:ss', 'hh:nn');
  DateFormats: array[0..2] of string = ('yyyy-mm-dd', 'mm-dd', 'yy.mm.dd');
  { 0: the list's own size }
  FontSizes: array[0..8] of Integer = (0, 8, 9, 10, 11, 12, 14, 16, 18);

{ where AText is in ATexts; 0 when it is not there }
function PlaceOf(const AText: string; const ATexts: array of string): Integer;
begin
  Result := 0;
  for var I := 0 to High(ATexts) do
    if SameText(AText, ATexts[I]) then
      Exit(I);
end;

procedure TOptionsFormat.ShowSettings(AKept: TLogSettings);
begin
  var Kept := AKept;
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
end;

procedure TOptionsFormat.LoadSettings;
begin
  TranslateForm(Self);
  ShowSettings(Settings);
end;

procedure TOptionsFormat.SaveSettings;
begin
  var Kept := Settings;
  { the first of each is the list's own: kept as '' and 0 }
  Kept.TimeFormat := if TimeFormatCombo.ItemIndex > 0 then TimeFormats[TimeFormatCombo.ItemIndex] else '';
  Kept.DateFormat := if DateFormatCombo.ItemIndex > 0 then DateFormats[DateFormatCombo.ItemIndex] else '';
  Kept.FontSize := if FontSizeCombo.ItemIndex > 0 then FontSizes[FontSizeCombo.ItemIndex] else 0;
  Kept.ShownLetters := Round(LettersEdit.Value);
  Kept.ShowDetail := DetailCheck.Checked;
  Kept.DetailWrap := WrapCheck.Checked;
  Kept.DetailRaw := not PrettyCheck.Checked;
end;

procedure TOptionsFormat.ResetToDefaults;
begin
  var Fresh := TLogSettings.Create;
  try
    ShowSettings(Fresh);
  finally
    Fresh.Free;
  end;
end;

end.
