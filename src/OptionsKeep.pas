unit OptionsKeep;

{ A page of the options (OptionsForm): how much is kept. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Frame,
  Vcl.Labels,
  Vcl.CheckControls,
  Vcl.Samples.Spin,
  Vcl.SettingsForm,
  LogSettings;
{$ENDREGION}

type
  TOptionsKeep = class(TFrame, ISettingsPage, ISettingsPageDefaults)
  published
    KeepCheck: TCheckBox;
    KeepDaysLabel: TLabel;
    KeepDaysEdit: TSpinEdit;
    StoredLabel: TLabel;
    StoredEdit: TSpinEdit;
    StoredMBLabel: TLabel;
    StoredMBEdit: TSpinEdit;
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

procedure TOptionsKeep.ShowSettings(AKept: TLogSettings);
begin
  var Kept := AKept;
  KeepCheck.Checked := Kept.KeepReceived;
  KeepDaysEdit.Value := Kept.KeepDays;
  StoredEdit.Value := Kept.MaxStored;
  StoredMBEdit.Value := Kept.MaxStoredMB;
end;

procedure TOptionsKeep.LoadSettings;
begin
  TranslateForm(Self);
  ShowSettings(Settings);
end;

procedure TOptionsKeep.SaveSettings;
begin
  var Kept := Settings;
  Kept.KeepReceived := KeepCheck.Checked;
  Kept.KeepDays := Round(KeepDaysEdit.Value);
  Kept.MaxStored := Round(StoredEdit.Value);
  Kept.MaxStoredMB := Round(StoredMBEdit.Value);
end;

procedure TOptionsKeep.ResetToDefaults;
begin
  var Fresh := TLogSettings.Create;
  try
    ShowSettings(Fresh);
  finally
    Fresh.Free;
  end;
end;

end.
