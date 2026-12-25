unit OptionsGeneral;

{ A page of the options (OptionsForm): the language, the theme, updates and alerts. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Frame,
  Vcl.Labels,
  Vcl.ComboBox,
  Vcl.CheckControls,
  Vcl.SettingsForm,
  LogSettings;
{$ENDREGION}

type
  TOptionsGeneral = class(TFrame, ISettingsPage, ISettingsPageDefaults)
  published
    LanguageLabel: TLabel;
    LanguageCombo: TComboBox;
    ThemeLabel: TLabel;
    ThemeCombo: TComboBox;
    UpdateCheck: TCheckBox;
    AlertLabel: TLabel;
    AlertCombo: TComboBox;
    SoundCheck: TCheckBox;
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
  Languages: array[0..2] of string = ('', 'ko', 'en');

{ where AText is in ATexts; 0 when it is not there }
function PlaceOf(const AText: string; const ATexts: array of string): Integer;
begin
  Result := 0;
  for var I := 0 to High(ATexts) do
    if SameText(AText, ATexts[I]) then
      Exit(I);
end;

procedure TOptionsGeneral.ShowSettings(AKept: TLogSettings);
begin
  var Kept := AKept;
  LanguageCombo.ItemIndex := PlaceOf(Kept.Language, Languages);
  ThemeCombo.ItemIndex := if (Kept.ColorScheme >= 0) and (Kept.ColorScheme <= 2) then Kept.ColorScheme else 0;
  UpdateCheck.Checked := Kept.CheckUpdates;
  AlertCombo.ItemIndex := if (Kept.AlertLevel >= 0) and (Kept.AlertLevel <= 2) then Kept.AlertLevel else 0;
  SoundCheck.Checked := Kept.AlertSound;
end;

procedure TOptionsGeneral.LoadSettings;
begin
  TranslateForm(Self);
  ShowSettings(Settings);
end;

procedure TOptionsGeneral.SaveSettings;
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
end;

procedure TOptionsGeneral.ResetToDefaults;
begin
  var Fresh := TLogSettings.Create;
  try
    ShowSettings(Fresh);
  finally
    Fresh.Free;
  end;
end;

end.
