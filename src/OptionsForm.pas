unit OptionsForm;

{ The options: the kinds at the left, the page of the one chosen at the right (a frame each, Options*.pas). The
  window that opens it applies what was changed. }

interface

{$REGION 'uses'}
uses
  System.Classes;
{$ENDREGION}

{ True: the settings were changed and saved }
function EditOptions(AOwner: TComponent): Boolean;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  Vcl.SettingsForm,
  LogSettings,
  LogLang,
  OptionsGeneral,
  OptionsList,
  OptionsFormat,
  OptionsHighlight,
  OptionsReceive,
  OptionsKeep;
{$ENDREGION}

function EditOptions(AOwner: TComponent): Boolean;
begin
  Result := TSettingsForm.Execute(
    procedure(AForm: TSettingsForm)
    begin
      AForm.SetTitle(Tr('옵션'));
      AForm.Width := 720;
      AForm.Height := 480;
      AForm.DefaultsButton := True;
      AForm.AddCategory(Tr('일반'), TOptionsGeneral);
      AForm.AddCategory(Tr('목록'), TOptionsList);
      AForm.AddCategory(Tr('표시'), TOptionsFormat);
      AForm.AddCategory(Tr('강조'), TOptionsHighlight);
      AForm.AddCategory(Tr('받기'), TOptionsReceive);
      AForm.AddCategory(Tr('보관'), TOptionsKeep);
    end);
  if Result then
    SaveSettings;
end;

end.
