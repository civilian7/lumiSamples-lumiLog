unit OptionsForm;

{ The options: the language, where the viewer listens, and how much it keeps (LogSettings). }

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
  Vcl.Buttons;
{$ENDREGION}

type
  TOptionsWindow = class(TForm)
  published
    LanguageLabel: TLabel;
    LanguageCombo: TComboBox;
    PipeLabel: TLabel;
    PipeEdit: TEdit;
    PortLabel: TLabel;
    PortEdit: TSpinEdit;
    AnyCheck: TCheckBox;
    AllowLabel: TLabel;
    AllowEdit: TEdit;
    KeepCheck: TCheckBox;
    KeepDaysLabel: TLabel;
    KeepDaysEdit: TSpinEdit;
    StoredLabel: TLabel;
    StoredEdit: TSpinEdit;
    StoredMBLabel: TLabel;
    StoredMBEdit: TSpinEdit;
    ShownLabel: TLabel;
    ShownEdit: TSpinEdit;
    UpdateCheck: TCheckBox;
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

procedure TOptionsWindow.ReadSettings;
begin
  var Kept := Settings;
  LanguageCombo.ItemIndex := 0;
  for var I := 1 to High(Languages) do
    if SameText(Kept.Language, Languages[I]) then
      LanguageCombo.ItemIndex := I;
  PipeEdit.Text := if Kept.PipeName = '' then LogRelayPipeName else Kept.PipeName;
  PortEdit.Value := if Kept.UdpPort = 0 then LOG_RELAY_UDP_PORT else Kept.UdpPort;
  AnyCheck.Checked := Kept.UdpAny;
  AllowEdit.Text := Kept.UdpAllow;
  KeepCheck.Checked := Kept.KeepReceived;
  KeepDaysEdit.Value := Kept.KeepDays;
  StoredEdit.Value := Kept.MaxStored;
  StoredMBEdit.Value := Kept.MaxStoredMB;
  ShownEdit.Value := Kept.MaxShown;
  UpdateCheck.Checked := Kept.CheckUpdates;
end;

procedure TOptionsWindow.WriteSettings;
begin
  var Kept := Settings;
  if LanguageCombo.ItemIndex >= 0 then
    Kept.Language := Languages[LanguageCombo.ItemIndex];
  var Pipe := Trim(PipeEdit.Text);
  Kept.PipeName := if Pipe = LogRelayPipeName then '' else Pipe;
  var Port := Round(PortEdit.Value);
  Kept.UdpPort := if Port = LOG_RELAY_UDP_PORT then 0 else Port;
  Kept.UdpAny := AnyCheck.Checked;
  Kept.UdpAllow := Trim(AllowEdit.Text);
  Kept.KeepReceived := KeepCheck.Checked;
  Kept.KeepDays := Round(KeepDaysEdit.Value);
  Kept.MaxStored := Round(StoredEdit.Value);
  Kept.MaxStoredMB := Round(StoredMBEdit.Value);
  Kept.MaxShown := Round(ShownEdit.Value);
  Kept.CheckUpdates := UpdateCheck.Checked;
end;

end.
