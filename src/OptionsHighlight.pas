unit OptionsHighlight;

{ A page of the options (OptionsForm): the words given a colour. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Frame,
  Vcl.Edit,
  Vcl.ComboBox,
  Vcl.SettingsForm,
  LogSettings;
{$ENDREGION}

type
  TOptionsHighlight = class(TFrame, ISettingsPage, ISettingsPageDefaults)
  published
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
  System.Math,
  LogLang;
{$ENDREGION}

{$R *.form}

const
  HighlightRows = 6;
  HighlightColours = 6;

procedure TOptionsHighlight.ShowSettings(AKept: TLogSettings);
begin
  var Kept := AKept;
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
end;

procedure TOptionsHighlight.LoadSettings;
begin
  TranslateForm(Self);
  ShowSettings(Settings);
end;

procedure TOptionsHighlight.SaveSettings;
begin
  var Kept := Settings;
  var Marks := '';
  for var I := 1 to HighlightRows do
  begin
    var Typed := Trim((FindComponent('HighlightEdit' + IntToStr(I)) as TEdit).Text);
    var Colour := (FindComponent('HighlightCombo' + IntToStr(I)) as TComboBox).ItemIndex + 1;
    if Typed <> '' then
      Marks := Marks + (if Marks = '' then '' else #10) + IntToStr(Max(Colour, 1)) + #9 + Typed;
  end;
  Kept.Highlights := Marks;
end;

procedure TOptionsHighlight.ResetToDefaults;
begin
  var Fresh := TLogSettings.Create;
  try
    ShowSettings(Fresh);
  finally
    Fresh.Free;
  end;
end;

end.
