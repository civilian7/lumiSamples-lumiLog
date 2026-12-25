unit OptionsList;

{ A page of the options (OptionsForm): the list: its order and its columns. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Frame,
  Vcl.CheckControls,
  Vcl.SettingsForm,
  LogSettings;
{$ENDREGION}

type
  TOptionsList = class(TFrame, ISettingsPage, ISettingsPageDefaults)
  published
    AutoScrollCheck: TCheckBox;
    NewestCheck: TCheckBox;
    DateCheck: TCheckBox;
    TimeCheck: TCheckBox;
    LevelCheck: TCheckBox;
    SourceCheck: TCheckBox;
    TagCheck: TCheckBox;
    NumbersCheck: TCheckBox;
    GridCheck: TCheckBox;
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

procedure TOptionsList.ShowSettings(AKept: TLogSettings);
begin
  var Kept := AKept;
  AutoScrollCheck.Checked := Kept.AutoScroll;
  NewestCheck.Checked := Kept.NewestFirst;
  DateCheck.Checked := Kept.ShowDate;
  TimeCheck.Checked := Kept.ShowTime;
  LevelCheck.Checked := Kept.ShowLevel;
  SourceCheck.Checked := Kept.ShowSource;
  TagCheck.Checked := Kept.ShowTag;
  NumbersCheck.Checked := Kept.ShowLineNumbers;
  GridCheck.Checked := Kept.GridLines;
end;

procedure TOptionsList.LoadSettings;
begin
  TranslateForm(Self);
  ShowSettings(Settings);
end;

procedure TOptionsList.SaveSettings;
begin
  var Kept := Settings;
  Kept.AutoScroll := AutoScrollCheck.Checked;
  Kept.NewestFirst := NewestCheck.Checked;
  Kept.ShowDate := DateCheck.Checked;
  Kept.ShowTime := TimeCheck.Checked;
  Kept.ShowLevel := LevelCheck.Checked;
  Kept.ShowSource := SourceCheck.Checked;
  Kept.ShowTag := TagCheck.Checked;
  Kept.ShowLineNumbers := NumbersCheck.Checked;
  Kept.GridLines := GridCheck.Checked;
end;

procedure TOptionsList.ResetToDefaults;
begin
  var Fresh := TLogSettings.Create;
  try
    ShowSettings(Fresh);
  finally
    Fresh.Free;
  end;
end;

end.
