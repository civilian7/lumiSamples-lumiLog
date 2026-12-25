unit LogDetail;

{ An entry in the parts the detail window shows: the message for the head, and under it either a body with the
  syntax that colours it, or bytes. No window here. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Log;
{$ENDREGION}

const
  { a text longer than this is not looked at for JSON: laying it out would hold the window for too long }
  MaxPrettyLetters = 2000000;
  SyntaxText = 'SYNTAX_TEXT';
  SyntaxJson = 'SYNTAX_JSON';

type
  TDetailParts = record
    Message: string;
    Body: string;
    { a resource's name: SYNTAX_TEXT, SYNTAX_JSON, ... }
    Syntax: string;
    Bytes: TBytes;
    { the message itself is bytes: they are in Bytes, and Message is not to be shown as it is }
    MessageIsBytes: Boolean;
  end;

// The JSON at the end of AText, laid out over several lines: all of AText when it is JSON, or the part from the
// first brace or bracket when that part is (as in: response 12: {"status":200}). ABefore: the words before it.
function SplitJson(const AText: string; out ABefore, APretty: string): Boolean;

{ bytes that are no text: a control character other than a tab or a line's end }
function IsBinaryText(const AText: string): Boolean;

{ ARaw: as it came (JSON is not laid out). AHex: as bytes, the detail's, or the message's when there is no detail }
function DetailPartsOf(const AEntry: TLogEntry; ARaw, AHex: Boolean): TDetailParts;

{ in hexadecimal, sixteen to a line }
function HexText(const ABytes: TBytes): string;

implementation

{$REGION 'uses'}
uses
  System.NetEncoding,
  System.Json;
{$ENDREGION}

function SplitJson(const AText: string; out ABefore, APretty: string): Boolean;
begin
  Result := False;
  if Length(AText) > MaxPrettyLetters then
    Exit;

  var Start := 0;
  for var I := 1 to Length(AText) do
    if (AText[I] = '{') or (AText[I] = '[') then
    begin
      Start := I;
      Break;
    end;
  if Start = 0 then
    Exit;

  { the last letter must close it: most messages with a bracket are not JSON, and are not parsed at all }
  var Rest := TrimRight(Copy(AText, Start, MaxInt));
  var Last := Rest[Length(Rest)];
  if (Last <> '}') and (Last <> ']') then
    Exit;

  try
    var Parsed := TJsonObject.Parse(Rest);
    if Parsed = nil then
      Exit;
    try
      APretty := Parsed.ToJSON(False).Replace(#9, '  ');
    finally
      Parsed.Free;
    end;
  except
    { not JSON }
    Exit;
  end;

  ABefore := TrimRight(Copy(AText, 1, Start - 1));
  Result := True;
end;

function IsBinaryText(const AText: string): Boolean;
begin
  for var I := 1 to Length(AText) do
    if (AText[I] < ' ') and (AText[I] <> #9) and (AText[I] <> #10) and (AText[I] <> #13) then
      Exit(True);
  Result := False;
end;

function DetailPartsOf(const AEntry: TLogEntry; ARaw, AHex: Boolean): TDetailParts;
begin
  Result := Default(TDetailParts);
  Result.Message := AEntry.Text;
  Result.Syntax := SyntaxText;
  var Before, Pretty: string;

  if AEntry.DetailType = 'binary' then
  begin
    { bytes sent with the message (TLog.LogBytes): as they are }
    try
      Result.Bytes := TNetEncoding.Base64.DecodeStringToBytes(AEntry.Detail);
    except
      Result.Bytes := nil;
    end;
    if Result.Bytes = nil then
      Result.Body := AEntry.Detail;
  end
  else if AEntry.Detail <> '' then
  begin
    Result.Body := AEntry.Detail;
    var MayBeJson := (AEntry.DetailType = 'json') or (AEntry.DetailType = '');
    if MayBeJson and not ARaw and SplitJson(Result.Body, Before, Pretty) then
    begin
      Result.Body := if Before = '' then Pretty else Before + #13#10 + Pretty;
      Result.Syntax := SyntaxJson;
    end
    else if AEntry.DetailType = 'json' then
      Result.Syntax := SyntaxJson
    else if AEntry.DetailType = 'xml' then
      Result.Syntax := 'SYNTAX_XML'
    else if AEntry.DetailType = 'html' then
      Result.Syntax := 'SYNTAX_HTML'
    else if AEntry.DetailType = 'sql' then
      Result.Syntax := 'SYNTAX_SQL'
    else if AEntry.DetailType = 'yaml' then
      Result.Syntax := 'SYNTAX_YAML';
  end
  else if IsBinaryText(AEntry.Text) then
  begin
    { the message itself is bytes: the head says so, the bytes go to the hex viewer }
    Result.Bytes := TEncoding.UTF8.GetBytes(AEntry.Text);
    Result.MessageIsBytes := True;
  end
  else if not ARaw and SplitJson(AEntry.Text, Before, Pretty) then
  begin
    { the message is JSON, or ends in it: laid out and coloured below, the words before it in the head }
    Result.Message := Before;
    Result.Body := Pretty;
    Result.Syntax := SyntaxJson;
  end;

  if AHex and (Result.Bytes = nil) then
  begin
    Result.Bytes := TEncoding.UTF8.GetBytes(if AEntry.Detail <> '' then AEntry.Detail else AEntry.Text);
    Result.Body := '';
  end;
end;

function HexText(const ABytes: TBytes): string;
begin
  var Text := TStringBuilder.Create;
  try
    for var I := 0 to High(ABytes) do
    begin
      if I > 0 then
        Text.Append(if I mod 16 = 0 then #13#10 else ' ');
      Text.Append(IntToHex(ABytes[I], 2));
    end;
    Result := Text.ToString;
  finally
    Text.Free;
  end;
end;

end.
