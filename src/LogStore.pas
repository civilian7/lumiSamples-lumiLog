unit LogStore;

{ Where the entries received are kept: their messages and details in files on the disk, in memory only a head of
  32 bytes for each (when, the level, the tag, where its bytes are). A million entries are 32 MB of memory, whatever
  the length of what they say.

  The files (spool-N.bin in the folder given, about SegmentBytes each) are written at their end only. When there
  are more entries or more bytes than allowed, the oldest file goes as a whole, with its entries. The files are
  deleted when the store is freed; those a program that died left behind are deleted when the next one starts.

  An entry is known by its number (Add gives it): numbers are never used twice, so one kept elsewhere either still
  means its entry or nothing (Has).

  One thread only. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Log;
{$ENDREGION}

type
  TStoredHead = record
    { where its bytes start, counted over all the files there ever were: the message's, then the detail's }
    Offset: Int64;
    Timestamp: TDateTime;
    TextBytes: Integer;
    DetailBytes: Integer;
    { numbers of names: TagName, SourceName, DetailTypeName }
    Tag: Integer;
    Source: Word;
    DetailType: Byte;
    Level: TLogLevel;
  end;

  { names given numbers, each name kept once }
  TNameTable = class
  private
    FNumbers: TDictionary<string, Integer>;
    FNames: TList<string>;
    FLimit: Integer;
  public
    constructor Create(ALimit: Integer);
    destructor Destroy; override;
    { the name's number; past the limit every new name is the empty one's }
    function NumberOf(const AName: string): Integer;
    function Name(ANumber: Integer): string;
    function Names: TArray<string>;
  end;

  TLogStore = class
  private type
    TSegment = class
      Stream: TFileStream;
      FileName: string;
      { the offset of its first byte, the bytes written to it, the number of its first entry }
      Start: Int64;
      Size: Int64;
      FirstEntry: Int64;
      destructor Destroy; override;
    end;
  private
    FFolder: string;
    FSegments: TObjectList<TSegment>;
    FHeads: TList<TStoredHead>;
    FFirst: Int64;
    { the offset after the last byte, those waiting included }
    FEnd: Int64;
    { bytes not yet in the file }
    FWaiting: TBytes;
    FWaitingCount: Integer;
    { the piece of a file read last: reading entries one after another reads the file in large pieces }
    FChunk: TBytes;
    FChunkStart: Int64;
    FChunkCount: Integer;
    FFileNumber: Integer;
    FSources: TNameTable;
    FTags: TNameTable;
    FDetailTypes: TNameTable;
    FMaxEntries: Integer;
    FMaxBytes: Int64;
    FLevelCounts: array[TLogLevel] of Integer;
    procedure AddSegment;
    procedure DropOldest;
    procedure Append(const ABytes: TBytes);
    function Locate(AOffset: Int64; ACount: Integer): Integer;
    function ReadText(AOffset: Int64; ACount: Integer): string;
    function GetCount: Integer;
    function GetBytes: Int64;
  public
    constructor Create(const AFolder: string; AMaxEntries: Integer; AMaxBytes: Int64);
    { from the next Flush on }
    procedure SetLimits(AMaxEntries: Integer; AMaxBytes: Int64);
    destructor Destroy; override;
    { the entry's number }
    function Add(const ASource: string; const AEntry: TLogEntry): Int64;
    { what waits goes to the file, and what is over the limits goes }
    procedure Flush;
    procedure Clear;
    function Has(AEntry: Int64): Boolean;
    { the entries of a level there are now }
    function LevelCount(ALevel: TLogLevel): Integer;
    function Head(AEntry: Int64): TStoredHead;
    function Text(AEntry: Int64): string;
    function Detail(AEntry: Int64): string;
    function SourceName(ANumber: Integer): string;
    function TagName(ANumber: Integer): string;
    function DetailTypeName(ANumber: Integer): string;
    { every name there has been, the empty one first }
    function TagNames: TArray<string>;
    function SourceNames: TArray<string>;
    { the oldest entry's number, and how many there are: First .. First + Count - 1 }
    property First: Int64 read FFirst;
    property Count: Integer read GetCount;
    { on the disk }
    property Bytes: Int64 read GetBytes;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math;
{$ENDREGION}

const
  SegmentBytes = 32 * 1024 * 1024;
  WaitingBytes = 1024 * 1024;
  ChunkBytes = 1024 * 1024;
  SpoolMask = 'spool-*.bin';
  SpoolName = 'spool-%d.bin';

{ TNameTable }

constructor TNameTable.Create(ALimit: Integer);
begin
  inherited Create;
  FLimit := ALimit;
  FNumbers := TDictionary<string, Integer>.Create;
  FNames := TList<string>.Create;
  { 0 is the empty name }
  FNames.Add('');
  FNumbers.Add('', 0);
end;

destructor TNameTable.Destroy;
begin
  FNames.Free;
  FNumbers.Free;
  inherited;
end;

function TNameTable.NumberOf(const AName: string): Integer;
begin
  if FNumbers.TryGetValue(AName, Result) then
    Exit;
  if FNames.Count >= FLimit then
    Exit(0);

  Result := FNames.Count;
  FNames.Add(AName);
  FNumbers.Add(AName, Result);
end;

function TNameTable.Names: TArray<string>;
begin
  Result := FNames.ToArray;
end;

function TNameTable.Name(ANumber: Integer): string;
begin
  Result := if (ANumber >= 0) and (ANumber < FNames.Count) then FNames[ANumber] else '';
end;

{ TLogStore.TSegment }

destructor TLogStore.TSegment.Destroy;
begin
  Stream.Free;
  if FileName <> '' then
    System.SysUtils.DeleteFile(FileName);
  inherited;
end;

{ TLogStore }

procedure TLogStore.SetLimits(AMaxEntries: Integer; AMaxBytes: Int64);
begin
  FMaxEntries := Max(AMaxEntries, 1000);
  FMaxBytes := Max(AMaxBytes, Int64(SegmentBytes));
end;

constructor TLogStore.Create(const AFolder: string; AMaxEntries: Integer; AMaxBytes: Int64);
begin
  inherited Create;
  FFolder := AFolder;
  FMaxEntries := Max(AMaxEntries, 1000);
  FMaxBytes := Max(AMaxBytes, Int64(SegmentBytes));
  FSegments := TObjectList<TSegment>.Create(True);
  FHeads := TList<TStoredHead>.Create;
  FSources := TNameTable.Create(High(Word));
  FTags := TNameTable.Create(MaxInt);
  FDetailTypes := TNameTable.Create(High(Byte));
  SetLength(FWaiting, WaitingBytes);

  ForceDirectories(FFolder);
  { what a program that died left: one still running has its files open, and those stay }
  var Found: TSearchRec;
  if FindFirst(IncludeTrailingPathDelimiter(FFolder) + SpoolMask, faAnyFile, Found) = 0 then
    try
      repeat
        System.SysUtils.DeleteFile(IncludeTrailingPathDelimiter(FFolder) + Found.Name);
      until FindNext(Found) <> 0;
    finally
      System.SysUtils.FindClose(Found);
    end;
end;

destructor TLogStore.Destroy;
begin
  FSegments.Free;
  FHeads.Free;
  FSources.Free;
  FTags.Free;
  FDetailTypes.Free;
  inherited;
end;

procedure TLogStore.AddSegment;
begin
  var Added := TSegment.Create;
  try
    { the first name free: another viewer running has its own files open, and creating over one of those fails }
    for var Attempt := 1 to 1000 do
    begin
      Inc(FFileNumber);
      var Name := IncludeTrailingPathDelimiter(FFolder) + Format(SpoolName, [FFileNumber]);
      try
        Added.Stream := TFileStream.Create(Name, fmCreate or fmShareDenyWrite);
        Added.FileName := Name;
        Break;
      except
        on EStreamError do
          Added.Stream := nil;
      end;
    end;
    if Added.Stream = nil then
      raise EFCreateError.Create(FFolder);

    Added.Start := FEnd;
    Added.FirstEntry := FFirst + FHeads.Count;
  except
    Added.Free;
    raise;
  end;
  FSegments.Add(Added);
end;

procedure TLogStore.DropOldest;
begin
  var Gone := Integer(FSegments[1].FirstEntry - FFirst);
  for var I := 0 to Gone - 1 do
    Dec(FLevelCounts[FHeads[I].Level]);
  FHeads.DeleteRange(0, Gone);
  Inc(FFirst, Gone);
  FSegments.Delete(0);
  FChunkCount := 0;
end;

procedure TLogStore.Append(const ABytes: TBytes);
begin
  var Count := Length(ABytes);
  if Count = 0 then
    Exit;

  if FWaitingCount + Count > Length(FWaiting) then
    SetLength(FWaiting, Max(FWaitingCount + Count, Length(FWaiting) * 2));
  Move(ABytes[0], FWaiting[FWaitingCount], Count);
  Inc(FWaitingCount, Count);
  Inc(FEnd, Count);
end;

function TLogStore.Add(const ASource: string; const AEntry: TLogEntry): Int64;
begin
  { an entry is whole in one file: the next file starts between two entries }
  if (FSegments.Count = 0) or (FSegments.Last.Size + FWaitingCount >= SegmentBytes) then
  begin
    Flush;
    AddSegment;
  end;

  var TextBytes := TEncoding.UTF8.GetBytes(AEntry.Text);
  var DetailBytes: TBytes := nil;
  if AEntry.Detail <> '' then
    DetailBytes := TEncoding.UTF8.GetBytes(AEntry.Detail);

  var Added: TStoredHead;
  Added.Offset := FEnd;
  Added.Timestamp := AEntry.Timestamp;
  Added.TextBytes := Length(TextBytes);
  Added.DetailBytes := Length(DetailBytes);
  Added.Tag := FTags.NumberOf(AEntry.Tag);
  Added.Source := FSources.NumberOf(ASource);
  Added.DetailType := FDetailTypes.NumberOf(AEntry.DetailType);
  Added.Level := AEntry.Level;

  Append(TextBytes);
  Append(DetailBytes);
  FHeads.Add(Added);
  Inc(FLevelCounts[AEntry.Level]);
  Result := FFirst + FHeads.Count - 1;

  if FWaitingCount >= WaitingBytes then
    Flush;
end;

procedure TLogStore.Flush;
begin
  if FWaitingCount > 0 then
  begin
    var Last := FSegments.Last;
    Last.Stream.Position := Last.Size;
    Last.Stream.WriteBuffer(FWaiting[0], FWaitingCount);
    Inc(Last.Size, FWaitingCount);
    FWaitingCount := 0;
  end;

  while (FSegments.Count > 1) and ((FHeads.Count > FMaxEntries) or (GetBytes > FMaxBytes)) do
    DropOldest;
end;

procedure TLogStore.Clear;
begin
  { the numbers go on: one kept from before means nothing now }
  Inc(FFirst, FHeads.Count);
  FHeads.Clear;
  FSegments.Clear;
  for var Level := Low(TLogLevel) to High(TLogLevel) do
    FLevelCounts[Level] := 0;
  FWaitingCount := 0;
  FChunkCount := 0;
end;

function TLogStore.LevelCount(ALevel: TLogLevel): Integer;
begin
  Result := FLevelCounts[ALevel];
end;

function TLogStore.GetCount: Integer;
begin
  Result := FHeads.Count;
end;

function TLogStore.GetBytes: Int64;
begin
  Result := if FSegments.Count = 0 then 0 else FEnd - FSegments[0].Start;
end;

function TLogStore.Has(AEntry: Int64): Boolean;
begin
  Result := (AEntry >= FFirst) and (AEntry < FFirst + FHeads.Count);
end;

function TLogStore.Head(AEntry: Int64): TStoredHead;
begin
  Result := FHeads[Integer(AEntry - FFirst)];
end;

{ the bytes from AOffset in FChunk: where they start there }
function TLogStore.Locate(AOffset: Int64; ACount: Integer): Integer;
begin
  if (AOffset >= FChunkStart) and (AOffset + ACount <= FChunkStart + FChunkCount) then
    Exit(Integer(AOffset - FChunkStart));

  if AOffset + ACount > FEnd - FWaitingCount then
    Flush;

  var Owner: TSegment := nil;
  for var I := FSegments.Count - 1 downto 0 do
    if FSegments[I].Start <= AOffset then
    begin
      Owner := FSegments[I];
      Break;
    end;
  if Owner = nil then
    raise ERangeError.Create('TLogStore.Locate');

  { the part of the file the bytes are in, parts beginning at every ChunkBytes: the entries before these are in it
    as well as those after, so reading the lines upwards reads the file as seldom as reading them downwards }
  var Place := AOffset - Owner.Start;
  var PartStart := Place - Place mod ChunkBytes;
  var Count := Integer(Min(Max(Int64(ChunkBytes), Place - PartStart + ACount), Owner.Size - PartStart));
  if Length(FChunk) < Count then
    SetLength(FChunk, Count);
  Owner.Stream.Position := PartStart;
  Owner.Stream.ReadBuffer(FChunk[0], Count);
  FChunkStart := Owner.Start + PartStart;
  FChunkCount := Count;
  Result := Integer(Place - PartStart);
end;

function TLogStore.ReadText(AOffset: Int64; ACount: Integer): string;
begin
  if ACount = 0 then
    Exit('');
  var Place := Locate(AOffset, ACount);
  Result := TEncoding.UTF8.GetString(FChunk, Place, ACount);
end;

function TLogStore.Text(AEntry: Int64): string;
begin
  var Found := Head(AEntry);
  Result := ReadText(Found.Offset, Found.TextBytes);
end;

function TLogStore.Detail(AEntry: Int64): string;
begin
  var Found := Head(AEntry);
  Result := ReadText(Found.Offset + Found.TextBytes, Found.DetailBytes);
end;

function TLogStore.SourceName(ANumber: Integer): string;
begin
  Result := FSources.Name(ANumber);
end;

function TLogStore.TagName(ANumber: Integer): string;
begin
  Result := FTags.Name(ANumber);
end;

function TLogStore.TagNames: TArray<string>;
begin
  Result := FTags.Names;
end;

function TLogStore.SourceNames: TArray<string>;
begin
  Result := FSources.Names;
end;

function TLogStore.DetailTypeName(ANumber: Integer): string;
begin
  Result := FDetailTypes.Name(ANumber);
end;

end.
