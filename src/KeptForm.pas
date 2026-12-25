unit KeptForm;

{ The logs the viewer kept (LogArchive: a folder for each program, a file a day): a program and its days are chosen. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.ListBox,
  Vcl.Panel,
  Vcl.Buttons;
{$ENDREGION}

type
  TKeptWindow = class(TForm)
  published
    SourceLabel: TLabel;
    SourceList: TListBox;
    DayLabel: TLabel;
    DayList: TListBox;
    Footer: TPanel;
    OkButton: TButton;
    CancelButton: TButton;
    procedure SourceSelect(ASender: TObject; AIndex: Integer);
    procedure DayDblClick(ASender: TObject; AIndex: Integer);
  private
    FFolder: string;
    { of the program chosen, in the order of DayList }
    FFiles: TArray<string>;
    procedure ListSources;
    function Chosen: TArray<string>;
  end;

{ the files chosen of those kept in AFolder; none: nothing was chosen }
function ChooseKept(AOwner: TComponent; const AFolder: string): TArray<string>;

{ the day of a kept file's name (yyyymmdd.log) as shown; '' when it is not such a name }
function KeptDay(const AFileName: string): string;

implementation

{$REGION 'uses'}
uses
  System.IOUtils,
  System.UITypes,
  System.Generics.Collections,
  LogLang;
{$ENDREGION}

{$R *.form}

function KeptDay(const AFileName: string): string;
begin
  var Stem := TPath.GetFileNameWithoutExtension(AFileName);
  if Length(Stem) <> 8 then
    Exit('');
  for var Letter in Stem do
    if (Letter < '0') or (Letter > '9') then
      Exit('');
  Result := Copy(Stem, 1, 4) + '-' + Copy(Stem, 5, 2) + '-' + Copy(Stem, 7, 2);
end;

function ChooseKept(AOwner: TComponent; const AFolder: string): TArray<string>;
begin
  Result := nil;
  var Window := TKeptWindow.Create(AOwner);
  try
    TranslateForm(Window);
    Window.FFolder := AFolder;
    Window.ListSources;
    if Window.ShowModal = mrOk then
      Result := Window.Chosen;
  finally
    Window.Free;
  end;
end;

procedure TKeptWindow.ListSources;
begin
  SourceList.Clear;
  if not TDirectory.Exists(FFolder) then
    Exit;

  var Folders := TDirectory.GetDirectories(FFolder);
  TArray.Sort<string>(Folders);
  for var Folder in Folders do
    SourceList.Add(ExtractFileName(Folder));
  if SourceList.Items.Count > 0 then
  begin
    SourceList.SelectedIndex := 0;
    SourceSelect(SourceList, 0);
  end;
end;

procedure TKeptWindow.SourceSelect(ASender: TObject; AIndex: Integer);
begin
  DayList.Clear;
  FFiles := nil;
  if (AIndex < 0) or (AIndex >= SourceList.Items.Count) then
    Exit;

  var Files := TDirectory.GetFiles(TPath.Combine(FFolder, SourceList.Items[AIndex].Caption), '*.log');
  TArray.Sort<string>(Files);
  { the newest day first }
  for var I := High(Files) downto 0 do
  begin
    var Day := KeptDay(Files[I]);
    if Day = '' then
      Continue;
    var Size := TFile.GetSize(Files[I]);
    DayList.Add(Format('%s    %.1n MB', [Day, Size / (1024 * 1024)]));
    FFiles := FFiles + [Files[I]];
  end;
  if DayList.Items.Count > 0 then
    DayList.SelectedIndex := 0;
end;

procedure TKeptWindow.DayDblClick(ASender: TObject; AIndex: Integer);
begin
  ModalResult := mrOk;
end;

function TKeptWindow.Chosen: TArray<string>;
begin
  Result := nil;
  for var I := 0 to High(FFiles) do
    if DayList.Selected[I] or (I = DayList.SelectedIndex) then
      Result := Result + [FFiles[I]];
end;

end.
