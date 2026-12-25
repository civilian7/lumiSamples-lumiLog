unit LogSettings;

{ What the user chose, kept by Application.LoadSettings in %APPDATA%\lumiLog\settings.json. The window's
  place is kept by the form itself (RememberState). The filters are not kept: a viewer that opens with yesterday's
  filter hides what is looked for today. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Settings;
{$ENDREGION}

type
  [Persistent('settings', 1)]
  TLogSettings = class(TPersistent)
  published
    { the list }
    property AutoScroll: Boolean = True;
    property NewestFirst: Boolean;
    property ShowDetail: Boolean = True;
    property DetailHeight: Integer = 200;
    { the detail window's toolbar: lines wrapped, as it came (JSON is not laid out) }
    property DetailWrap: Boolean;
    property DetailRaw: Boolean;
    { how the list writes its lines: '' and 0 are the list's own (hh:nn:ss.zzz, yyyy-mm-dd, its font's size) }
    property TimeFormat: string;
    property DateFormat: string;
    property FontSize: Integer;
    { the lines numbered as they are shown, 1 the first }
    property ShowLineNumbers: Boolean;
    { a line between the rows }
    property GridLines: Boolean;
    { a message's letters in the list: a longer one is cut there, and whole in the detail window }
    property ShownLetters: Integer = 400;
    { what marks words in the messages: a line for each, a colour's number (1..6), a tab and the text (LogQuery's
      MarkPattern) }
    property Highlights: string;
    { the filters kept under names (LogPresets) }
    property Presets: string;
    { the taskbar's button flashes when an entry of a level comes in while another window is in front:
      0 never, 1 an error or worse, 2 a warning or worse; and a sound with it }
    property AlertLevel: Integer = 1;
    property AlertSound: Boolean;
    { the list's columns }
    property ShowDate: Boolean;
    property ShowTime: Boolean = True;
    property ShowLevel: Boolean = True;
    property ShowTag: Boolean = True;
    property ShowSource: Boolean = True;
    { the columns' widths as the user left them; 0: as wide as what is in them }
    property DateWidth: Integer;
    property TimeWidth: Integer;
    property LevelWidth: Integer;
    property TagWidth: Integer;
    property SourceWidth: Integer;

    { the entries kept on the disk (about: the oldest file of them goes as a whole), the megabytes they may take,
      and the entries of them the list holds at a time: the newest that the filters let through }
    property MaxStored: Integer = 2000000;
    property MaxStoredMB: Integer = 2048;
    { of 1.0, not used: the list shows all that the filters let through }
    property MaxShown: Integer = 200000;

    { what programs send is kept, a file a day for each program, and for how many days (0: for ever) }
    property KeepReceived: Boolean = True;
    property KeepDays: Integer = 30;

    { receiving }
    property UsePipe: Boolean = True;
    property UseUdp: Boolean = True;
    { other computers' too (0.0.0.0) }
    property UdpAny: Boolean;
    { of other computers only these: addresses or their beginnings ('192.168.0.'), with commas or spaces between;
      '': every one }
    property UdpAllow: string;
    { '' and 0: the library's own (LumiLogRelay, 51515) }
    property PipeName: string;
    property UdpPort: Integer;

    { '' as Windows, 'ko', 'en' }
    property Language: string;
    { 0 as Windows, 1 light, 2 dark }
    property ColorScheme: Integer;
    { a new version is looked for at the start and every hour }
    property CheckUpdates: Boolean = True;
  end;

{ never nil: made at the first call, with what was saved }
function Settings: TLogSettings;
procedure SaveSettings;

implementation

{$REGION 'uses'}
uses
  Vcl.Forms;
{$ENDREGION}

var
  GSettings: TLogSettings;

function Settings: TLogSettings;
begin
  if GSettings = nil then
  begin
    GSettings := TLogSettings.Create;
    try
      Application.LoadSettings(GSettings);
    except
      { a file that cannot be read: the defaults }
    end;
  end;
  Result := GSettings;
end;

procedure SaveSettings;
begin
  if GSettings = nil then
    Exit;
  try
    Application.SaveSettings(GSettings);
  except
    { not saved this time (the file held by another viewer): the choice lasts for this run }
  end;
end;

finalization
  GSettings.Free;

end.
