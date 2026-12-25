unit LogPresets;

{ The filters kept under a name: the levels, the program, the tags and programs unchecked, the search typed and
  those fixed before it. All of them are one text in the settings: a line for each, its parts with tabs between,
  the names of a list with #1 between. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Log;
{$ENDREGION}

type
  TFilterPreset = record
    Name: string;
    Levels: TLogLevels;
    Source: string;
    Search: string;
    Steps: TArray<string>;
    HiddenTags: TArray<string>;
    HiddenSources: TArray<string>;
  end;

function ReadPresets(const AText: string): TArray<TFilterPreset>;
function WritePresets(const APresets: TArray<TFilterPreset>): string;
{ a time between two entries: 12 ms, 1.234 s, 2:03.400 }
function SpanText(ASpan: TDateTime): string;

implementation

const
  PartMark = #9;
  ItemMark = #1;
  LineMark = #10;

{ nothing that parts the text }
function Clean(const AText: string): string;
begin
  Result := AText;
  for var I := 1 to Length(Result) do
    if Result[I] < ' ' then
      Result[I] := ' ';
end;

function Joined(const ANames: TArray<string>): string;
begin
  Result := '';
  for var I := 0 to High(ANames) do
    Result := if I = 0 then Clean(ANames[I]) else Result + ItemMark + Clean(ANames[I]);
end;

function Parted(const AText: string): TArray<string>;
begin
  Result := if AText = '' then nil else AText.Split([ItemMark]);
end;

function WritePresets(const APresets: TArray<TFilterPreset>): string;
begin
  Result := '';
  for var I := 0 to High(APresets) do
  begin
    var Preset := APresets[I];
    var Levels := 0;
    for var Level := Low(TLogLevel) to High(TLogLevel) do
      if Level in Preset.Levels then
        Levels := Levels or (1 shl Ord(Level));

    if I > 0 then
      Result := Result + LineMark;
    Result := Result + Clean(Preset.Name) + PartMark + IntToStr(Levels) + PartMark + Clean(Preset.Source) + PartMark +
      Clean(Preset.Search) + PartMark + Joined(Preset.Steps) + PartMark + Joined(Preset.HiddenTags) + PartMark +
      Joined(Preset.HiddenSources);
  end;
end;

function ReadPresets(const AText: string): TArray<TFilterPreset>;
begin
  Result := nil;
  if AText = '' then
    Exit;

  for var Line in AText.Split([LineMark]) do
  begin
    var Parts := Line.Split([PartMark]);
    if (Length(Parts) < 7) or (Parts[0] = '') then
      Continue;

    var Preset: TFilterPreset;
    Preset.Name := Parts[0];
    var Levels := StrToIntDef(Parts[1], -1);
    Preset.Levels := [];
    for var Level := Low(TLogLevel) to High(TLogLevel) do
      if (Levels < 0) or (Levels and (1 shl Ord(Level)) <> 0) then
        Include(Preset.Levels, Level);
    Preset.Source := Parts[2];
    Preset.Search := Parts[3];
    Preset.Steps := Parted(Parts[4]);
    Preset.HiddenTags := Parted(Parts[5]);
    Preset.HiddenSources := Parted(Parts[6]);
    Result := Result + [Preset];
  end;
end;

function SpanText(ASpan: TDateTime): string;
begin
  var Milliseconds := Round(Abs(ASpan) * 24 * 60 * 60 * 1000);
  if Milliseconds < 1000 then
    Result := IntToStr(Milliseconds) + ' ms'
  else if Milliseconds < 60000 then
    Result := Format('%d.%.3d s', [Milliseconds div 1000, Milliseconds mod 1000])
  else
    Result := Format('%d:%.2d.%.3d', [Milliseconds div 60000, Milliseconds mod 60000 div 1000, Milliseconds mod 1000]);
end;

end.
