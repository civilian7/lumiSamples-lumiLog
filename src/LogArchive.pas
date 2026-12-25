unit LogArchive;

{ What the viewer received from programs (the pipe, UDP), kept for later: a file a day for each program, under the
  folder given, as <program>\yyyymmdd.log. The lines are those of the programs' own log files
  (TLogFileHandler.BuildLine), so a kept day is opened as any log file is. Days older than those to keep are
  deleted when the archive is made.

  An entry goes to the day of its own time. One thread only. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Log;
{$ENDREGION}

type
  TLogArchive = class
  private type
    TDayFile = class
      Day: Integer;
      Stream: TFileStream;
      Waiting: TStringBuilder;
      destructor Destroy; override;
    end;
  private
    FFolder: string;
    FFiles: TObjectDictionary<string, TDayFile>;
    class function ProgramOf(const ASource: string): string; static;
    procedure DeleteOld(AKeepDays: Integer);
  public
    constructor Create(const AFolder: string; AKeepDays: Integer);
    destructor Destroy; override;
    { ASource: "program (pid)", with or without an address after it }
    procedure Add(const ASource: string; const AEntry: TLogEntry);
    { what waits goes to the files }
    procedure Flush;
    property Folder: string read FFolder;
  end;

{ the entry as a line of a log file: [yyyy-mm-dd hh:nn:ss.zzz] LEVEL [tag] message, the detail after " | " with its
  kind in brackets. What has several lines is laid on one }
function LogLine(const AEntry: TLogEntry): string;

implementation

{$REGION 'uses'}
uses
  System.IOUtils;
{$ENDREGION}

const
  DayFormat = 'yyyymmdd';
  LogExtension = '.log';
  UnknownProgram = 'unknown';

  LevelText: array[TLogLevel] of string = ('TRACE', 'DEBUG', 'INFO ', 'WARN ', 'ERROR', 'FATAL');

function OneLine(const AText: string): string;
begin
  Result := AText;
  if (Pos(#10, Result) > 0) or (Pos(#13, Result) > 0) then
    Result := Result.Replace(#13#10, ' ').Replace(#10, ' ').Replace(#13, ' ');
end;

function LogLine(const AEntry: TLogEntry): string;
begin
  Result := '[' + FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', AEntry.Timestamp) + '] ' + LevelText[AEntry.Level] + ' [' +
    AEntry.Tag + '] ' + OneLine(AEntry.Text);
  if AEntry.Detail <> '' then
  begin
    Result := Result + ' | ';
    if AEntry.DetailType <> '' then
      Result := Result + '[' + AEntry.DetailType + '] ';
    Result := Result + OneLine(AEntry.Detail);
  end;
end;

{ TLogArchive.TDayFile }

destructor TLogArchive.TDayFile.Destroy;
begin
  Stream.Free;
  Waiting.Free;
  inherited;
end;

{ TLogArchive }

constructor TLogArchive.Create(const AFolder: string; AKeepDays: Integer);
begin
  inherited Create;
  FFolder := AFolder;
  FFiles := TObjectDictionary<string, TDayFile>.Create([doOwnsValues]);
  ForceDirectories(FFolder);
  if AKeepDays > 0 then
    DeleteOld(AKeepDays);
end;

destructor TLogArchive.Destroy;
begin
  try
    Flush;
  except
    { a disk that is full or gone: what waited is lost }
  end;
  FFiles.Free;
  inherited;
end;

{ the program's name as a folder's: without the process id, and without what a file's name may not have }
class function TLogArchive.ProgramOf(const ASource: string): string;
begin
  Result := ASource;
  var Bracket := Pos(' (', Result);
  if Bracket > 0 then
    Result := Copy(Result, 1, Bracket - 1);

  for var I := 1 to Length(Result) do
    if CharInSet(Result[I], ['\', '/', ':', '*', '?', '"', '<', '>', '|']) or (Result[I] < ' ') then
      Result[I] := '_';
  Result := Trim(Result).TrimRight(['.']);
  if Result = '' then
    Result := UnknownProgram;
end;

procedure TLogArchive.DeleteOld(AKeepDays: Integer);
begin
  var Oldest := FormatDateTime(DayFormat, Date - AKeepDays);
  for var ProgramFolder in TDirectory.GetDirectories(FFolder) do
  begin
    for var FileName in TDirectory.GetFiles(ProgramFolder, '*' + LogExtension) do
    begin
      var Day := ChangeFileExt(ExtractFileName(FileName), '');
      { only the files named as a day: anything else there is not the archive's }
      var Number: Integer;
      if (Length(Day) = Length(DayFormat)) and TryStrToInt(Day, Number) and (Day < Oldest) then
        System.SysUtils.DeleteFile(FileName);
    end;
    { a program with no day left }
    if (TDirectory.GetFiles(ProgramFolder) = nil) and (TDirectory.GetDirectories(ProgramFolder) = nil) then
      RemoveDir(ProgramFolder);
  end;
end;

procedure TLogArchive.Add(const ASource: string; const AEntry: TLogEntry);
begin
  var Name := ProgramOf(ASource);
  var Day := Trunc(AEntry.Timestamp);

  var Kept: TDayFile;
  if not FFiles.TryGetValue(Name, Kept) then
  begin
    Kept := TDayFile.Create;
    Kept.Waiting := TStringBuilder.Create;
    FFiles.Add(Name, Kept);
  end;

  { another day: the file of that day }
  if (Kept.Stream = nil) or (Kept.Day <> Day) then
  begin
    if Kept.Stream <> nil then
    begin
      Flush;
      FreeAndNil(Kept.Stream);
    end;

    var ProgramFolder := TPath.Combine(FFolder, Name);
    ForceDirectories(ProgramFolder);
    var FileName := TPath.Combine(ProgramFolder, FormatDateTime(DayFormat, Day) + LogExtension);
    { read by others while written: the viewer itself may be following it }
    if FileExists(FileName) then
      Kept.Stream := TFileStream.Create(FileName, fmOpenReadWrite or fmShareDenyNone)
    else
    begin
      TFileStream.Create(FileName, fmCreate).Free;
      Kept.Stream := TFileStream.Create(FileName, fmOpenReadWrite or fmShareDenyNone);
    end;
    Kept.Stream.Seek(0, soEnd);
    Kept.Day := Day;
  end;

  { the line of a program's own log file (TLogFileHandler): [yyyy-mm-dd hh:nn:ss.zzz] LEVEL [tag] message, the
    detail after " | " with its kind in brackets. An entry is a line: what has several is laid on one }
  Kept.Waiting.Append(LogLine(AEntry)).Append(#13#10);
end;

procedure TLogArchive.Flush;
begin
  for var Kept in FFiles.Values do
    if (Kept.Stream <> nil) and (Kept.Waiting.Length > 0) then
    begin
      var Bytes := TEncoding.UTF8.GetBytes(Kept.Waiting.ToString);
      Kept.Waiting.Clear;
      Kept.Stream.WriteBuffer(Bytes[0], Length(Bytes));
    end;
end;

end.
