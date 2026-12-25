unit OptionsReceive;

{ A page of the options (OptionsForm): where the viewer listens. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Frame,
  Vcl.Labels,
  Vcl.Edit,
  Vcl.CheckControls,
  Vcl.Samples.Spin,
  Vcl.SettingsForm,
  LogSettings;
{$ENDREGION}

type
  TOptionsReceive = class(TFrame, ISettingsPage, ISettingsPageDefaults)
  published
    PipeCheck: TCheckBox;
    PipeLabel: TLabel;
    PipeEdit: TEdit;
    UdpCheck: TCheckBox;
    PortLabel: TLabel;
    PortEdit: TSpinEdit;
    AnyCheck: TCheckBox;
    AllowLabel: TLabel;
    AllowEdit: TEdit;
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
  System.Log.Relay,
  LogLang;
{$ENDREGION}

{$R *.form}

procedure TOptionsReceive.ShowSettings(AKept: TLogSettings);
begin
  var Kept := AKept;
  PipeCheck.Checked := Kept.UsePipe;
  PipeEdit.Text := if Kept.PipeName = '' then LogRelayPipeName else Kept.PipeName;
  UdpCheck.Checked := Kept.UseUdp;
  PortEdit.Value := if Kept.UdpPort = 0 then LOG_RELAY_UDP_PORT else Kept.UdpPort;
  AnyCheck.Checked := Kept.UdpAny;
  AllowEdit.Text := Kept.UdpAllow;
end;

procedure TOptionsReceive.LoadSettings;
begin
  TranslateForm(Self);
  ShowSettings(Settings);
end;

procedure TOptionsReceive.SaveSettings;
begin
  var Kept := Settings;
  Kept.UsePipe := PipeCheck.Checked;
  var Pipe := Trim(PipeEdit.Text);
  Kept.PipeName := if (Pipe = LogRelayPipeName) or (Pipe = '') then '' else Pipe;
  Kept.UseUdp := UdpCheck.Checked;
  var Port := Round(PortEdit.Value);
  Kept.UdpPort := if Port = LOG_RELAY_UDP_PORT then 0 else Port;
  Kept.UdpAny := AnyCheck.Checked;
  Kept.UdpAllow := Trim(AllowEdit.Text);
end;

procedure TOptionsReceive.ResetToDefaults;
begin
  var Fresh := TLogSettings.Create;
  try
    ShowSettings(Fresh);
  finally
    Fresh.Free;
  end;
end;

end.
